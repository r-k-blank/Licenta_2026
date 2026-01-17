import { Injectable, NotFoundException, ForbiddenException } from '@nestjs/common';
import { CreatePostDto } from './dto/create-post.dto';
import { PrismaService } from '../prisma/prisma.service';
import { NotificationService } from '../notification/notification.service';

@Injectable()
export class PostService {
  constructor(
    private prisma: PrismaService,
    private notificationService: NotificationService,
  ) { }

  // ===== CREATE POST =====
  async create(userId: string, dto: CreatePostDto) {
    try {
      console.log('📝 [PostService] Creating post for user:', userId);
      console.log('📝 [PostService] DTO:', JSON.stringify(dto, null, 2));
      
      // Luăm datele userului pentru userName și userPhoto
      const user = await this.prisma.user.findUnique({
        where: { id: userId },
        select: { username: true, avatar: true, isPrivate: true }
      });

      console.log('📝 [PostService] User found:', user);

      const post = await this.prisma.post.create({
        data: {
          mainTitle: dto.mainTitle,
          type: dto.type || 'single',
          country: dto.country || 'Unknown',
          isPrivate: dto.isPrivate ?? user?.isPrivate ?? false,
          userId: userId,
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
        include: {
          items: true,
          user: {
            select: { id: true, username: true, avatar: true }
          },
          likes: { where: { userId }, select: { id: true } },
          _count: { select: { likes: true, comments: true } }
        },
      });

      console.log('✅ [PostService] Post created:', post.id);
      return this.formatPost(post, userId);
    } catch (error) {
      console.error('❌ [PostService] Error creating post:', error);
      throw error;
    }
  }

  // ===== GET COMMUNITY FEED =====
  async getCommunityFeed(userId: string) {
    // Luăm lista de useri pe care îi urmărește
    const following = await this.prisma.follow.findMany({
      where: { followerId: userId, status: 'active' },
      select: { followingId: true }
    });
    
    const followingIds = following.map(f => f.followingId);
    followingIds.push(userId); // Include și propriile postări

    const posts = await this.prisma.post.findMany({
      where: {
        OR: [
          // Postări publice
          { isPrivate: false },
          // Postări de la cei urmăriți (inclusiv private)
          { userId: { in: followingIds } }
        ]
      },
      orderBy: { createdAt: 'desc' },
      take: 50,
      include: {
        items: { orderBy: { orderIndex: 'asc' } },
        user: { select: { id: true, username: true, avatar: true } },
        likes: { where: { userId }, select: { id: true } },
        _count: { select: { likes: true, comments: true } }
      },
    });

    // Debug: log first post data
    if (posts.length > 0) {
      console.log('📊 [Feed] First post raw data:', {
        id: posts[0].id,
        commentsCount: posts[0].commentsCount,
        _count: posts[0]._count,
      });
    }

    return posts.map(post => this.formatPost(post, userId));
  }

  // ===== GET TRENDING FEED =====
  async getTrendingFeed(userId: string) {
    const posts = await this.prisma.post.findMany({
      where: { isPrivate: false },
      orderBy: [
        { likesCount: 'desc' },
        { createdAt: 'desc' }
      ],
      take: 50,
      include: {
        items: { orderBy: { orderIndex: 'asc' } },
        user: { select: { id: true, username: true, avatar: true } },
        likes: { where: { userId }, select: { id: true } },
        _count: { select: { likes: true, comments: true } }
      },
    });

    return posts.map(post => this.formatPost(post, userId));
  }

  // ===== GET USER POSTS =====
  async getUserPosts(targetUserId: string, requesterId: string) {
    // Verificăm dacă are acces
    const targetUser = await this.prisma.user.findUnique({
      where: { id: targetUserId },
      select: { isPrivate: true }
    });

    if (targetUser?.isPrivate && targetUserId !== requesterId) {
      // Verificăm dacă îl urmărește
      const isFollowing = await this.prisma.follow.findUnique({
        where: {
          followerId_followingId: {
            followerId: requesterId,
            followingId: targetUserId
          }
        }
      });
      
      if (!isFollowing || isFollowing.status !== 'active') {
        return []; // Nu are acces la postările private
      }
    }

    const posts = await this.prisma.post.findMany({
      where: { userId: targetUserId },
      orderBy: { createdAt: 'desc' },
      include: {
        items: { orderBy: { orderIndex: 'asc' } },
        user: { select: { id: true, username: true, avatar: true } },
        likes: { where: { userId: requesterId }, select: { id: true } },
        _count: { select: { likes: true, comments: true } }
      },
    });

    return posts.map(post => this.formatPost(post, requesterId));
  }

  // ===== GET SINGLE POST =====
  async findOne(postId: string, userId: string) {
    const post = await this.prisma.post.findUnique({
      where: { id: postId },
      include: {
        items: { orderBy: { orderIndex: 'asc' } },
        user: { select: { id: true, username: true, avatar: true } },
        likes: { where: { userId }, select: { id: true } },
        _count: { select: { likes: true, comments: true } }
      },
    });

    if (!post) throw new NotFoundException('Post not found');
    return this.formatPost(post, userId);
  }

  // ===== LIKE POST =====
  async likePost(postId: string, userId: string) {
    // Verificăm dacă există deja like
    const existingLike = await this.prisma.like.findUnique({
      where: { userId_postId: { userId, postId } }
    });

    if (existingLike) {
      return { liked: true, message: 'Already liked' };
    }

    // Obținem postul și userul pentru notificare
    const post = await this.prisma.post.findUnique({
      where: { id: postId },
      select: { userId: true, mainTitle: true }
    });
    const liker = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { username: true }
    });

    // Creăm like-ul și actualizăm contorul
    await this.prisma.$transaction([
      this.prisma.like.create({
        data: { userId, postId }
      }),
      this.prisma.post.update({
        where: { id: postId },
        data: { likesCount: { increment: 1 } }
      })
    ]);

    // Trimitem notificare doar dacă nu e propriul post
    if (post && post.userId !== userId) {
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
      where: { userId_postId: { userId, postId } }
    });

    if (!existingLike) {
      return { liked: false, message: 'Not liked' };
    }

    await this.prisma.$transaction([
      this.prisma.like.delete({
        where: { userId_postId: { userId, postId } }
      }),
      this.prisma.post.update({
        where: { id: postId },
        data: { likesCount: { decrement: 1 } }
      })
    ]);

    return { liked: false };
  }

  // ===== DELETE POST =====
  async remove(postId: string, userId: string) {
    const post = await this.prisma.post.findUnique({
      where: { id: postId },
      select: { userId: true }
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
      select: { userId: true }
    });

    if (!post) throw new NotFoundException('Post not found');
    if (post.userId !== userId) throw new ForbiddenException('Not your post');

    const updated = await this.prisma.post.update({
      where: { id: postId },
      data: {
        mainTitle: dto.mainTitle,
        country: dto.country,
        isPrivate: dto.isPrivate,
      },
      include: {
        items: { orderBy: { orderIndex: 'asc' } },
        user: { select: { id: true, username: true, avatar: true } },
        _count: { select: { likes: true, comments: true } }
      },
    });

    return this.formatPost(updated, userId);
  }

  // ===== HELPER: Format post for response =====
  private formatPost(post: any, currentUserId: string) {
    // Folosim câmpul commentsCount din Post (incrementat la fiecare comentariu)
    // ca backup folosim _count.comments (din relația cu Comment)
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
      likes: post._count?.likes || post.likesCount || 0,
      commentsCount: commentsCount,
      isLiked: post.likes?.length > 0,
      items: post.items?.map((item: any) => ({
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