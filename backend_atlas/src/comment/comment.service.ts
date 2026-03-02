import { Injectable, NotFoundException, ForbiddenException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { NotificationService } from '../notification/notification.service';
import { CreateCommentDto } from './dto/create-comment.dto';
import { UpdateCommentDto } from './dto/update-comment.dto';

@Injectable()
export class CommentService {
  constructor(
    private prisma: PrismaService,
    private notificationService: NotificationService,
  ) {}

  // ===== CREATE COMMENT =====
  async create(userId: string, dto: CreateCommentDto) {
    // Get user info
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { username: true, avatar: true },
    });

    // Get post info for notification
    const post = await this.prisma.post.findUnique({
      where: { id: dto.postId },
      select: { id: true, userId: true, mainTitle: true },
    });

    if (!post) {
      throw new NotFoundException('Post not found');
    }

    // If replying to a comment, get parent comment info
    let parentComment = null;
    if (dto.parentId) {
      parentComment = await this.prisma.comment.findUnique({
        where: { id: dto.parentId },
        select: { id: true, userId: true, user: { select: { username: true } } },
      });

      if (!parentComment) {
        throw new NotFoundException('Parent comment not found');
      }
    }

    // Create comment and update post comment count
    const [comment] = await this.prisma.$transaction([
      this.prisma.comment.create({
        data: {
          content: dto.content,
          userId,
          postId: dto.postId,
          parentId: dto.parentId,
        },
        include: {
          user: {
            select: { id: true, username: true, avatar: true },
          },
          replies: {
            include: {
              user: { select: { id: true, username: true, avatar: true } },
            },
            orderBy: { createdAt: 'asc' },
          },
          _count: { select: { likes: true, replies: true } },
        },
      }),
      this.prisma.post.update({
        where: { id: dto.postId },
        data: { commentsCount: { increment: 1 } },
      }),
    ]);

    // Helper to truncate comment text
    const truncateText = (text: string, maxLength: number = 50) => {
      if (text.length <= maxLength) return text;
      return text.substring(0, maxLength) + '...';
    };

    // Send notification to post owner (if not own post)
    if (post.userId !== userId) {
      await this.notificationService.createNotification({
        type: 'comment',
        message: `commented: "${truncateText(dto.content)}"`,
        fromId: userId,
        fromName: user?.username || 'Someone',
        fromPhoto: user?.avatar,
        toUserId: post.userId,
        postId: post.id,
        commentId: comment.id,
      });
    }

    // Send notification to parent comment author (if reply and not own comment)
    if (parentComment && parentComment.userId !== userId) {
      await this.notificationService.createNotification({
        type: 'reply',
        message: `replied: "${truncateText(dto.content)}"`,
        fromId: userId,
        fromName: user?.username || 'Someone',
        fromPhoto: user?.avatar,
        toUserId: parentComment.userId,
        postId: post.id,
        commentId: comment.id,
      });
    }

    return this.formatComment(comment, userId);
  }

  // ===== GET POST COMMENTS =====
  async getPostComments(postId: string, userId: string, page = 1, limit = 20) {
    const skip = (page - 1) * limit;

    // Get only top-level comments (no parentId)
    const [comments, total] = await Promise.all([
      this.prisma.comment.findMany({
        where: { postId, parentId: null },
        orderBy: { createdAt: 'desc' },
        skip,
        take: limit,
        include: {
          user: { select: { id: true, username: true, avatar: true } },
          likes: { where: { userId }, select: { id: true } },
          replies: {
            include: {
              user: { select: { id: true, username: true, avatar: true } },
              likes: { where: { userId }, select: { id: true } },
              _count: { select: { likes: true, replies: true } },
            },
            orderBy: { createdAt: 'asc' },
            take: 3, // Limit initial replies shown
          },
          _count: { select: { likes: true, replies: true } },
        },
      }),
      this.prisma.comment.count({ where: { postId, parentId: null } }),
    ]);

    return {
      comments: comments.map(c => this.formatComment(c, userId)),
      total,
      page,
      totalPages: Math.ceil(total / limit),
    };
  }

  // ===== GET COMMENT REPLIES =====
  async getCommentReplies(commentId: string, userId: string, page = 1, limit = 10) {
    const skip = (page - 1) * limit;

    const [replies, total] = await Promise.all([
      this.prisma.comment.findMany({
        where: { parentId: commentId },
        orderBy: { createdAt: 'asc' },
        skip,
        take: limit,
        include: {
          user: { select: { id: true, username: true, avatar: true } },
          likes: { where: { userId }, select: { id: true } },
          _count: { select: { likes: true, replies: true } },
        },
      }),
      this.prisma.comment.count({ where: { parentId: commentId } }),
    ]);

    return {
      replies: replies.map(r => this.formatComment(r, userId)),
      total,
      page,
      totalPages: Math.ceil(total / limit),
    };
  }

  // ===== UPDATE COMMENT =====
  async update(commentId: string, userId: string, dto: UpdateCommentDto) {
    const comment = await this.prisma.comment.findUnique({
      where: { id: commentId },
      select: { userId: true },
    });

    if (!comment) {
      throw new NotFoundException('Comment not found');
    }

    if (comment.userId !== userId) {
      throw new ForbiddenException('Not your comment');
    }

    const updated = await this.prisma.comment.update({
      where: { id: commentId },
      data: { content: dto.content },
      include: {
        user: { select: { id: true, username: true, avatar: true } },
        likes: { where: { userId }, select: { id: true } },
        _count: { select: { likes: true, replies: true } },
      },
    });

    return this.formatComment(updated, userId);
  }

  // ===== DELETE COMMENT =====
  async delete(commentId: string, userId: string) {
    const comment = await this.prisma.comment.findUnique({
      where: { id: commentId },
      select: { userId: true, postId: true },
    });

    if (!comment) {
      throw new NotFoundException('Comment not found');
    }

    if (comment.userId !== userId) {
      throw new ForbiddenException('Not your comment');
    }

    // Count replies to adjust comment count
    const repliesCount = await this.prisma.comment.count({
      where: { parentId: commentId },
    });

    // Delete comment and update post comment count
    await this.prisma.$transaction([
      this.prisma.comment.delete({ where: { id: commentId } }),
      this.prisma.post.update({
        where: { id: comment.postId },
        data: { commentsCount: { decrement: 1 + repliesCount } },
      }),
    ]);

    return { success: true };
  }

  // ===== LIKE COMMENT =====
  async likeComment(commentId: string, userId: string) {
    const comment = await this.prisma.comment.findUnique({
      where: { id: commentId },
      select: { id: true, userId: true, postId: true },
    });

    if (!comment) {
      throw new NotFoundException('Comment not found');
    }

    const existingLike = await this.prisma.commentLike.findUnique({
      where: { userId_commentId: { userId, commentId } },
    });

    if (existingLike) {
      return { liked: true, message: 'Already liked' };
    }

    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { username: true, avatar: true },
    });

    await this.prisma.$transaction([
      this.prisma.commentLike.create({
        data: { userId, commentId },
      }),
      this.prisma.comment.update({
        where: { id: commentId },
        data: { likesCount: { increment: 1 } },
      }),
    ]);

    // Notify comment author (if not own comment)
    if (comment.userId !== userId) {
      await this.notificationService.createNotification({
        type: 'comment_like',
        message: 'liked your comment',
        fromId: userId,
        fromName: user?.username || 'Someone',
        fromPhoto: user?.avatar,
        toUserId: comment.userId,
        postId: comment.postId,
        commentId,
      });
    }

    return { liked: true };
  }

  // ===== UNLIKE COMMENT =====
  async unlikeComment(commentId: string, userId: string) {
    const existingLike = await this.prisma.commentLike.findUnique({
      where: { userId_commentId: { userId, commentId } },
    });

    if (!existingLike) {
      return { liked: false, message: 'Not liked' };
    }

    await this.prisma.$transaction([
      this.prisma.commentLike.delete({
        where: { userId_commentId: { userId, commentId } },
      }),
      this.prisma.comment.update({
        where: { id: commentId },
        data: { likesCount: { decrement: 1 } },
      }),
    ]);

    return { liked: false };
  }

  // ===== HELPER: Format comment for response =====
  private formatComment(comment: any, currentUserId: string) {
    return {
      id: comment.id,
      content: comment.content,
      userId: comment.userId,
      userName: comment.user?.username || 'Unknown',
      userAvatar: comment.user?.avatar || '',
      postId: comment.postId,
      parentId: comment.parentId,
      likesCount: comment._count?.likes || comment.likesCount || 0,
      repliesCount: comment._count?.replies || 0,
      isLiked: comment.likes?.length > 0,
      isOwn: comment.userId === currentUserId,
      replies: comment.replies?.map((r: any) => this.formatComment(r, currentUserId)) || [],
      createdAt: comment.createdAt,
      updatedAt: comment.updatedAt,
    };
  }
}
