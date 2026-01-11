import { Injectable, NotFoundException, BadRequestException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { NotificationService } from '../notification/notification.service';

@Injectable()
export class UserService {
  constructor(
    private prisma: PrismaService,
    private notificationService: NotificationService,
  ) {}

  // ===== GET USER BY ID =====
  async getUserById(userId: string) {
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      include: {
        _count: {
          select: {
            posts: true,
            followers: { where: { status: 'active' } },
            following: { where: { status: 'active' } },
          },
        },
      },
    });

    if (!user) throw new NotFoundException('User not found');

    return this.formatUserProfile(user);
  }

  // ===== GET CURRENT USER PROFILE =====
  async getMyProfile(userId: string) {
    return this.getUserById(userId);
  }

  // ===== UPDATE PROFILE =====
  async updateProfile(userId: string, data: { username?: string; bio?: string; avatar?: string; isPrivate?: boolean }) {
    // If privacy setting changed, update all posts too
    if (data.isPrivate !== undefined) {
      await this.prisma.post.updateMany({
        where: { userId },
        data: { isPrivate: data.isPrivate },
      });
    }

    const user = await this.prisma.user.update({
      where: { id: userId },
      data: {
        username: data.username,
        bio: data.bio,
        avatar: data.avatar,
        isPrivate: data.isPrivate,
      },
      include: {
        _count: {
          select: {
            posts: true,
            followers: { where: { status: 'active' } },
            following: { where: { status: 'active' } },
          },
        },
      },
    });

    return this.formatUserProfile(user);
  }

  // ===== SEARCH USERS =====
  async searchUsers(query: string, currentUserId: string, limit = 20) {
    const users = await this.prisma.user.findMany({
      where: {
        OR: [
          { username: { contains: query, mode: 'insensitive' } },
          { email: { contains: query, mode: 'insensitive' } },
        ],
        id: { not: currentUserId }, // Exclude current user
      },
      take: limit,
      include: {
        _count: {
          select: {
            posts: true,
            followers: { where: { status: 'active' } },
          },
        },
        // Check if current user follows them
        followers: {
          where: { followerId: currentUserId },
          take: 1,
        },
      },
    });

    return users.map(user => ({
      id: user.id,
      username: user.username || user.email.split('@')[0],
      email: user.email,
      avatar: user.avatar,
      bio: user.bio,
      postsCount: user._count.posts,
      followersCount: user._count.followers,
      isFollowing: user.followers.length > 0,
      followStatus: user.followers.length > 0 ? user.followers[0].status : null,
    }));
  }

  // ===== FOLLOW USER =====
  async followUser(followerId: string, targetUserId: string) {
    if (followerId === targetUserId) {
      throw new BadRequestException('Cannot follow yourself');
    }

    const targetUser = await this.prisma.user.findUnique({
      where: { id: targetUserId },
    });

    if (!targetUser) throw new NotFoundException('User not found');

    // Check if already following
    const existingFollow = await this.prisma.follow.findUnique({
      where: {
        followerId_followingId: {
          followerId,
          followingId: targetUserId,
        },
      },
    });

    if (existingFollow) {
      throw new BadRequestException('Already following this user');
    }

    // Get follower info for notification
    const follower = await this.prisma.user.findUnique({
      where: { id: followerId },
      select: { username: true, avatar: true },
    });

    // Create follow (pending for private accounts)
    const status = targetUser.isPrivate ? 'pending' : 'active';

    await this.prisma.follow.create({
      data: {
        followerId,
        followingId: targetUserId,
        status,
      },
    });

    // Create notification for target user
    const notificationType = targetUser.isPrivate ? 'follow_request' : 'new_follower';
    const message = targetUser.isPrivate 
      ? 'requested to follow you'
      : 'started following you';

    await this.notificationService.createNotification({
      type: notificationType,
      message,
      fromId: followerId,
      fromName: follower?.username || 'Someone',
      fromPhoto: follower?.avatar,
      toUserId: targetUserId,
    });

    return { success: true, status };
  }

  // ===== UNFOLLOW USER =====
  async unfollowUser(followerId: string, targetUserId: string) {
    const deleted = await this.prisma.follow.deleteMany({
      where: {
        followerId,
        followingId: targetUserId,
      },
    });

    if (deleted.count === 0) {
      throw new BadRequestException('Not following this user');
    }

    return { success: true };
  }

  // ===== GET FOLLOWERS =====
  async getFollowers(userId: string, currentUserId: string) {
    const followers = await this.prisma.follow.findMany({
      where: {
        followingId: userId,
        status: 'active',
      },
      include: {
        follower: {
          include: {
            _count: {
              select: { posts: true },
            },
            followers: {
              where: { followerId: currentUserId },
              take: 1,
            },
          },
        },
      },
    });

    return followers.map(f => ({
      id: f.follower.id,
      username: f.follower.username || f.follower.email.split('@')[0],
      avatar: f.follower.avatar,
      postsCount: f.follower._count.posts,
      isFollowing: f.follower.followers.length > 0,
    }));
  }

  // ===== GET FOLLOWING =====
  async getFollowing(userId: string, currentUserId: string) {
    const following = await this.prisma.follow.findMany({
      where: {
        followerId: userId,
        status: 'active',
      },
      include: {
        following: {
          include: {
            _count: {
              select: { posts: true },
            },
            followers: {
              where: { followerId: currentUserId },
              take: 1,
            },
          },
        },
      },
    });

    return following.map(f => ({
      id: f.following.id,
      username: f.following.username || f.following.email.split('@')[0],
      avatar: f.following.avatar,
      postsCount: f.following._count.posts,
      isFollowing: f.following.followers.length > 0 || f.following.id === currentUserId,
    }));
  }

  // ===== ACCEPT FOLLOW REQUEST =====
  async acceptFollowRequest(userId: string, requesterId: string) {
    const follow = await this.prisma.follow.findUnique({
      where: {
        followerId_followingId: {
          followerId: requesterId,
          followingId: userId,
        },
      },
    });

    if (!follow || follow.status !== 'pending') {
      throw new BadRequestException('No pending follow request');
    }

    await this.prisma.follow.update({
      where: { id: follow.id },
      data: { status: 'active' },
    });

    return { success: true };
  }

  // ===== REJECT FOLLOW REQUEST =====
  async rejectFollowRequest(userId: string, requesterId: string) {
    const deleted = await this.prisma.follow.deleteMany({
      where: {
        followerId: requesterId,
        followingId: userId,
        status: 'pending',
      },
    });

    if (deleted.count === 0) {
      throw new BadRequestException('No pending follow request');
    }

    return { success: true };
  }

  // ===== GET PENDING REQUESTS =====
  async getPendingRequests(userId: string) {
    const requests = await this.prisma.follow.findMany({
      where: {
        followingId: userId,
        status: 'pending',
      },
      include: {
        follower: {
          include: {
            _count: {
              select: { posts: true },
            },
          },
        },
      },
    });

    return requests.map(r => ({
      id: r.follower.id,
      username: r.follower.username || r.follower.email.split('@')[0],
      avatar: r.follower.avatar,
      postsCount: r.follower._count.posts,
      requestedAt: r.createdAt,
    }));
  }

  // ===== CHECK IF FOLLOWING =====
  async isFollowing(followerId: string, targetUserId: string) {
    const follow = await this.prisma.follow.findUnique({
      where: {
        followerId_followingId: {
          followerId,
          followingId: targetUserId,
        },
      },
    });

    return {
      isFollowing: follow !== null && follow.status === 'active',
      status: follow?.status || null,
    };
  }

  // ===== HELPER: Format user profile =====
  private formatUserProfile(user: any) {
    return {
      id: user.id,
      email: user.email,
      username: user.username || user.email.split('@')[0],
      avatar: user.avatar,
      bio: user.bio,
      isPrivate: user.isPrivate,
      postsCount: user._count.posts,
      followersCount: user._count.followers,
      followingCount: user._count.following,
      createdAt: user.createdAt,
    };
  }
}
