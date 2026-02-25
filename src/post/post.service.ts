import {
  Injectable,
  NotFoundException,
  ForbiddenException,
  BadRequestException,
} from '@nestjs/common';
import { CreatePostDto } from './dto/create-post.dto';
import { PrismaService } from '../prisma/prisma.service';
import { NotificationService } from '../notification/notification.service';

@Injectable()
export class PostService {
  constructor(
    private prisma: PrismaService,
    private notificationService: NotificationService,
  ) {}

  // ===== CREATE POST =====
  async create(userId: string, dto: CreatePostDto) {
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { isPrivate: true },
    });

    const hashtags = this.extractHashtags(dto);

    const post = await this.prisma.post.create({
      data: {
        mainTitle: dto.mainTitle,
        type: dto.type || 'single',
        country: dto.country || 'Unknown',
        isPrivate: dto.isPrivate ?? user?.isPrivate ?? false,
        hashtags,
        userId,
        items: {
          create: dto.items.map((item, index) => ({
            imageUrl: item.imageUrl,
            locationName: item.locationName,
            description: item.description,
            latitude: item.latitude,
            longitude: item.longitude,
            orderIndex: item.orderIndex ?? index,
          })),
        },
      },
      include: this.postInclude(userId),
    });

    return this.formatPost(post);
  }

  // ===== GET COMMUNITY FEED =====
  async getCommunityFeed(userId: string, cursor?: string, limit = 20) {
    const safeLimit = this.normalizeLimit(limit);
    const blockedIds = await this.getBlockedUserIds(userId);

    const following = await this.prisma.follow.findMany({
      where: { followerId: userId, status: 'active' },
      select: { followingId: true },
    });

    const followingIds = following.map((f) => f.followingId);
    followingIds.push(userId);

    const posts = await this.prisma.post.findMany({
      where: {
        userId: { notIn: blockedIds },
        OR: [{ isPrivate: false }, { userId: { in: followingIds } }],
      },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      ...(cursor ? { cursor: { id: cursor }, skip: 1 } : {}),
      take: safeLimit + 1,
      include: this.postInclude(userId),
    });

    return this.paginatedResponse(posts, safeLimit);
  }

  // ===== GET TRENDING FEED =====
  async getTrendingFeed(userId: string, cursor?: string, limit = 20) {
    const safeLimit = this.normalizeLimit(limit);
    const blockedIds = await this.getBlockedUserIds(userId);

    const posts = await this.prisma.post.findMany({
      where: {
        isPrivate: false,
        userId: { notIn: blockedIds },
      },
      orderBy: [{ likesCount: 'desc' }, { createdAt: 'desc' }, { id: 'desc' }],
      ...(cursor ? { cursor: { id: cursor }, skip: 1 } : {}),
      take: safeLimit + 1,
      include: this.postInclude(userId),
    });

    return this.paginatedResponse(posts, safeLimit);
  }

  // ===== GET POSTS BY HASHTAG =====
  async getPostsByHashtag(
    userId: string,
    tag: string,
    cursor?: string,
    limit = 20,
  ) {
    const safeLimit = this.normalizeLimit(limit);
    const blockedIds = await this.getBlockedUserIds(userId);
    const normalizedTag = this.normalizeHashtag(tag);

    const posts = await this.prisma.post.findMany({
      where: {
        isPrivate: false,
        userId: { notIn: blockedIds },
        hashtags: { has: normalizedTag },
      },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      ...(cursor ? { cursor: { id: cursor }, skip: 1 } : {}),
      take: safeLimit + 1,
      include: this.postInclude(userId),
    });

    return this.paginatedResponse(posts, safeLimit);
  }

  // ===== GET SAVED POSTS =====
  async getSavedPosts(userId: string) {
    const blockedIds = await this.getBlockedUserIds(userId);
    const following = await this.prisma.follow.findMany({
      where: { followerId: userId, status: 'active' },
      select: { followingId: true },
    });
    const visibleUserIds = new Set<string>([
      userId,
      ...following.map((f) => f.followingId),
    ]);

    const saved = await this.prisma.savedPost.findMany({
      where: { userId },
      orderBy: { createdAt: 'desc' },
      include: {
        post: {
          include: this.postInclude(userId),
        },
      },
    });

    return saved
      .filter((entry) => !!entry.post)
      .filter((entry) => !blockedIds.includes(entry.post.userId))
      .filter(
        (entry) =>
          entry.post.userId === userId ||
          !entry.post.isPrivate ||
          visibleUserIds.has(entry.post.userId),
      )
      .map((entry) => this.formatPost(entry.post));
  }

  // ===== GET USER POSTS =====
  async getUserPosts(targetUserId: string, requesterId: string) {
    const blocked = await this.isBlockedEitherWay(requesterId, targetUserId);
    if (blocked) return [];

    const targetUser = await this.prisma.user.findUnique({
      where: { id: targetUserId },
      select: { isPrivate: true },
    });

    if (targetUser?.isPrivate && targetUserId !== requesterId) {
      const isFollowing = await this.prisma.follow.findUnique({
        where: {
          followerId_followingId: {
            followerId: requesterId,
            followingId: targetUserId,
          },
        },
      });

      if (!isFollowing || isFollowing.status !== 'active') {
        return [];
      }
    }

    const posts = await this.prisma.post.findMany({
      where: { userId: targetUserId },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      include: this.postInclude(requesterId),
    });

    return posts.map((post) => this.formatPost(post));
  }

  // ===== GET SINGLE POST =====
  async findOne(postId: string, userId: string) {
    const post = await this.prisma.post.findUnique({
      where: { id: postId },
      include: this.postInclude(userId),
    });

    if (!post) throw new NotFoundException('Post not found');

    const blocked = await this.isBlockedEitherWay(userId, post.userId);
    if (blocked) throw new ForbiddenException('Post unavailable');

    return this.formatPost(post);
  }

  // ===== LIKE POST =====
  async likePost(postId: string, userId: string) {
    const post = await this.prisma.post.findUnique({
      where: { id: postId },
      select: { userId: true, mainTitle: true },
    });
    if (!post) throw new NotFoundException('Post not found');

    const blocked = await this.isBlockedEitherWay(userId, post.userId);
    if (blocked) throw new ForbiddenException('Cannot interact with this post');

    const existingLike = await this.prisma.like.findUnique({
      where: { userId_postId: { userId, postId } },
    });

    if (existingLike) {
      return { liked: true, message: 'Already liked' };
    }

    const liker = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { username: true },
    });

    await this.prisma.$transaction([
      this.prisma.like.create({ data: { userId, postId } }),
      this.prisma.post.update({
        where: { id: postId },
        data: { likesCount: { increment: 1 } },
      }),
    ]);

    if (post.userId !== userId) {
      const postTitle = post.mainTitle || 'your post';
      await this.notificationService.createNotification({
        type: 'like',
        message: `${liker?.username || 'Someone'} liked "${postTitle}"`,
        fromId: userId,
        fromName: liker?.username || 'Unknown',
        toUserId: post.userId,
      });
    }

    return { liked: true };
  }

  // ===== UNLIKE POST =====
  async unlikePost(postId: string, userId: string) {
    const existingLike = await this.prisma.like.findUnique({
      where: { userId_postId: { userId, postId } },
    });

    if (!existingLike) {
      return { liked: false, message: 'Not liked' };
    }

    await this.prisma.$transaction([
      this.prisma.like.delete({
        where: { userId_postId: { userId, postId } },
      }),
      this.prisma.post.update({
        where: { id: postId },
        data: { likesCount: { decrement: 1 } },
      }),
    ]);

    return { liked: false };
  }

  // ===== SAVE POST =====
  async savePost(postId: string, userId: string) {
    const post = await this.prisma.post.findUnique({
      where: { id: postId },
      select: { id: true, userId: true },
    });
    if (!post) throw new NotFoundException('Post not found');

    const blocked = await this.isBlockedEitherWay(userId, post.userId);
    if (blocked) throw new ForbiddenException('Cannot interact with this post');

    await this.prisma.savedPost.upsert({
      where: { userId_postId: { userId, postId } },
      update: {},
      create: { userId, postId },
    });

    return { saved: true };
  }

  // ===== UNSAVE POST =====
  async unsavePost(postId: string, userId: string) {
    await this.prisma.savedPost.deleteMany({
      where: { userId, postId },
    });

    return { saved: false };
  }

  // ===== REPORT POST =====
  async reportPost(
    postId: string,
    reporterId: string,
    payload: { reason: string; details?: string },
  ) {
    const post = await this.prisma.post.findUnique({
      where: { id: postId },
      select: { id: true, userId: true },
    });
    if (!post) throw new NotFoundException('Post not found');
    if (!payload.reason?.trim()) {
      throw new BadRequestException('Report reason is required');
    }

    await this.prisma.report.create({
      data: {
        postId,
        reporterId,
        reason: payload.reason.trim(),
        details: payload.details?.trim() || null,
      },
    });

    return { reported: true };
  }

  // ===== DELETE POST =====
  async remove(postId: string, userId: string) {
    const post = await this.prisma.post.findUnique({
      where: { id: postId },
      select: { userId: true },
    });

    if (!post) throw new NotFoundException('Post not found');
    if (post.userId !== userId) throw new ForbiddenException('Not your post');

    await this.prisma.post.delete({ where: { id: postId } });
    return { deleted: true };
  }

  // ===== UPDATE POST =====
  async update(postId: string, userId: string, dto: Partial<CreatePostDto>) {
    const post = await this.prisma.post.findUnique({
      where: { id: postId },
      select: { userId: true },
    });

    if (!post) throw new NotFoundException('Post not found');
    if (post.userId !== userId) throw new ForbiddenException('Not your post');

    const hashtags = this.extractHashtags(dto);
    const shouldUpdateHashtags =
      dto.mainTitle !== undefined ||
      dto.items !== undefined ||
      dto.hashtags !== undefined;

    if (dto.items) {
      await this.prisma.postItem.deleteMany({ where: { postId } });
    }

    const updated = await this.prisma.post.update({
      where: { id: postId },
      data: {
        mainTitle: dto.mainTitle,
        country: dto.country,
        isPrivate: dto.isPrivate,
        ...(shouldUpdateHashtags ? { hashtags } : {}),
        ...(dto.items
          ? {
              items: {
                create: dto.items.map((item, index) => ({
                  imageUrl: item.imageUrl,
                  locationName: item.locationName,
                  description: item.description,
                  latitude: item.latitude,
                  longitude: item.longitude,
                  orderIndex: item.orderIndex ?? index,
                })),
              },
            }
          : {}),
      },
      include: this.postInclude(userId),
    });

    return this.formatPost(updated);
  }

  private postInclude(currentUserId: string) {
    return {
      items: { orderBy: { orderIndex: 'asc' as const } },
      user: { select: { id: true, username: true, avatar: true } },
      likes: { where: { userId: currentUserId }, select: { id: true } },
      savedBy: { where: { userId: currentUserId }, select: { id: true } },
      _count: { select: { likes: true, comments: true } },
    };
  }

  private normalizeLimit(limit: number) {
    if (!Number.isFinite(limit) || limit <= 0) return 20;
    return Math.min(limit, 50);
  }

  private async getBlockedUserIds(userId: string) {
    const blocks = await this.prisma.block.findMany({
      where: {
        OR: [{ blockerId: userId }, { blockedId: userId }],
      },
      select: { blockerId: true, blockedId: true },
    });

    const ids = new Set<string>();
    for (const block of blocks) {
      if (block.blockerId !== userId) ids.add(block.blockerId);
      if (block.blockedId !== userId) ids.add(block.blockedId);
    }

    return Array.from(ids);
  }

  private async isBlockedEitherWay(userId: string, otherUserId: string) {
    const block = await this.prisma.block.findFirst({
      where: {
        OR: [
          { blockerId: userId, blockedId: otherUserId },
          { blockerId: otherUserId, blockedId: userId },
        ],
      },
      select: { id: true },
    });
    return !!block;
  }

  private paginatedResponse(posts: any[], limit: number) {
    const hasMore = posts.length > limit;
    const items = hasMore ? posts.slice(0, limit) : posts;
    const nextCursor = hasMore ? items[items.length - 1].id : null;

    return {
      items: items.map((post) => this.formatPost(post)),
      nextCursor,
      hasMore,
    };
  }

  private normalizeHashtag(tag: string) {
    return tag.replace(/^#/, '').trim().toLowerCase();
  }

  private extractHashtags(dto: Partial<CreatePostDto>) {
    const source = [
      dto.mainTitle || '',
      ...(dto.items || []).map((item) => item.description || ''),
    ].join(' ');

    const matches = source.match(/#[a-zA-Z0-9_]+/g) || [];
    const normalizedFromText = matches.map((tag) => this.normalizeHashtag(tag));
    const normalizedFromDto = (dto.hashtags || []).map((tag) =>
      this.normalizeHashtag(tag),
    );

    return Array.from(new Set([...normalizedFromText, ...normalizedFromDto]));
  }

  // ===== HELPER: Format post for response =====
  private formatPost(post: any) {
    const commentsCount = post.commentsCount ?? post._count?.comments ?? 0;

    return {
      id: post.id,
      userId: post.userId,
      userName: post.user?.username || 'Unknown',
      userPhoto: post.user?.avatar || '',
      mainTitle: post.mainTitle,
      type: post.type,
      country: post.country,
      isPrivate: post.isPrivate,
      hashtags: post.hashtags || [],
      likes: post._count?.likes || post.likesCount || 0,
      commentsCount,
      isLiked: post.likes?.length > 0,
      isSaved: post.savedBy?.length > 0,
      items:
        post.items?.map((item: any) => ({
          id: item.id,
          imageUrl: item.imageUrl,
          locationName: item.locationName,
          description: item.description,
          latitude: item.latitude,
          longitude: item.longitude,
        })) || [],
      timestamp: post.createdAt,
      createdAt: post.createdAt,
    };
  }
}
