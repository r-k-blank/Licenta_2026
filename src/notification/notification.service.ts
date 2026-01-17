import { Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';

// Notification types enum for better type safety
export enum NotificationType {
  FOLLOW_REQUEST = 'follow_request',
  NEW_FOLLOWER = 'new_follower',
  FOLLOW_ACCEPTED = 'follow_accepted',
  LIKE = 'like',
  COMMENT = 'comment',
  REPLY = 'reply',
  COMMENT_LIKE = 'comment_like',
  NEW_MESSAGE = 'new_message',
  MENTION = 'mention',
}

export interface CreateNotificationData {
  type: string;
  message: string;
  fromId: string;
  fromName: string;
  fromPhoto?: string;
  toUserId: string;
  postId?: string;
  commentId?: string;
  conversationId?: string;
}

@Injectable()
export class NotificationService {
  constructor(private prisma: PrismaService) {}

  // ===== GET NOTIFICATIONS =====
  async getNotifications(userId: string, limit = 50) {
    return this.prisma.notification.findMany({
      where: { toUserId: userId },
      orderBy: { createdAt: 'desc' },
      take: limit,
    });
  }

  // ===== GET NOTIFICATIONS BY TYPE =====
  async getNotificationsByType(userId: string, type: string, limit = 50) {
    return this.prisma.notification.findMany({
      where: { toUserId: userId, type },
      orderBy: { createdAt: 'desc' },
      take: limit,
    });
  }

  // ===== CREATE NOTIFICATION =====
  async createNotification(data: CreateNotificationData) {
    console.log('🔔 [Notification] Creating notification:', {
      type: data.type,
      from: data.fromName,
      to: data.toUserId,
      message: data.message,
    });

    // Don't create duplicate notifications for same action in short time
    const recentDuplicate = await this.prisma.notification.findFirst({
      where: {
        type: data.type,
        fromId: data.fromId,
        toUserId: data.toUserId,
        postId: data.postId,
        commentId: data.commentId,
        conversationId: data.conversationId,
        createdAt: {
          gte: new Date(Date.now() - 60000), // Within last minute
        },
      },
    });

    if (recentDuplicate) {
      console.log('⚠️ [Notification] Duplicate found, skipping');
      return recentDuplicate;
    }

    const notification = await this.prisma.notification.create({
      data: {
        type: data.type,
        message: data.message,
        fromId: data.fromId,
        fromName: data.fromName,
        fromPhoto: data.fromPhoto,
        toUserId: data.toUserId,
        postId: data.postId,
        commentId: data.commentId,
        conversationId: data.conversationId,
      },
    });

    console.log('✅ [Notification] Created:', notification.id);

    // Trigger push notification (async, don't await)
    this.sendPushNotification(data.toUserId, notification).catch(err => 
      console.error('Push notification error:', err)
    );

    return notification;
  }

  // ===== SEND PUSH NOTIFICATION =====
  private async sendPushNotification(userId: string, notification: any) {
    // Get user's device tokens
    const tokens = await this.prisma.deviceToken.findMany({
      where: { userId, isActive: true },
      select: { token: true, platform: true },
    });

    if (tokens.length === 0) return;

    // Here you would integrate with FCM or another push service
    // This is a placeholder for the actual implementation
    const pushPayload = {
      title: this.getNotificationTitle(notification.type),
      body: `${notification.fromName} ${notification.message}`,
      data: {
        type: notification.type,
        notificationId: notification.id,
        fromId: notification.fromId,
        postId: notification.postId,
        commentId: notification.commentId,
        conversationId: notification.conversationId,
      },
    };

    console.log('📱 [Push] Would send to', tokens.length, 'devices:', pushPayload);

    // TODO: Implement actual FCM integration
    // Example with Firebase Admin SDK:
    // await admin.messaging().sendMulticast({
    //   tokens: tokens.map(t => t.token),
    //   notification: { title: pushPayload.title, body: pushPayload.body },
    //   data: pushPayload.data,
    // });
  }

  // ===== GET NOTIFICATION TITLE =====
  private getNotificationTitle(type: string): string {
    switch (type) {
      case NotificationType.FOLLOW_REQUEST:
        return 'New Follow Request';
      case NotificationType.NEW_FOLLOWER:
        return 'New Follower';
      case NotificationType.FOLLOW_ACCEPTED:
        return 'Follow Request Accepted';
      case NotificationType.LIKE:
        return 'New Like';
      case NotificationType.COMMENT:
        return 'New Comment';
      case NotificationType.REPLY:
        return 'New Reply';
      case NotificationType.COMMENT_LIKE:
        return 'Comment Liked';
      case NotificationType.NEW_MESSAGE:
        return 'New Message';
      case NotificationType.MENTION:
        return 'You were mentioned';
      default:
        return 'Notification';
    }
  }

  // ===== MARK AS READ =====
  async markAsRead(notificationId: string, userId: string) {
    return this.prisma.notification.updateMany({
      where: { id: notificationId, toUserId: userId },
      data: { isRead: true },
    });
  }

  // ===== MARK ALL AS READ =====
  async markAllAsRead(userId: string) {
    return this.prisma.notification.updateMany({
      where: { toUserId: userId, isRead: false },
      data: { isRead: true },
    });
  }

  // ===== MARK TYPE AS READ =====
  async markTypeAsRead(userId: string, type: string) {
    return this.prisma.notification.updateMany({
      where: { toUserId: userId, type, isRead: false },
      data: { isRead: true },
    });
  }

  // ===== UPDATE STATUS (for follow requests) =====
  async updateStatus(notificationId: string, userId: string, status: string) {
    return this.prisma.notification.updateMany({
      where: { id: notificationId, toUserId: userId },
      data: { status },
    });
  }

  // ===== DELETE NOTIFICATION =====
  async deleteNotification(notificationId: string, userId: string) {
    await this.prisma.notification.deleteMany({
      where: { id: notificationId, toUserId: userId },
    });
    return { success: true };
  }

  // ===== DELETE NOTIFICATIONS BY TYPE =====
  async deleteNotificationsByType(userId: string, type: string) {
    await this.prisma.notification.deleteMany({
      where: { toUserId: userId, type },
    });
    return { success: true };
  }

  // ===== GET UNREAD COUNT =====
  async getUnreadCount(userId: string) {
    const count = await this.prisma.notification.count({
      where: { toUserId: userId, isRead: false },
    });
    return { count };
  }

  // ===== GET UNREAD COUNT BY TYPE =====
  async getUnreadCountByType(userId: string) {
    const counts = await this.prisma.notification.groupBy({
      by: ['type'],
      where: { toUserId: userId, isRead: false },
      _count: { type: true },
    });

    return counts.reduce((acc, curr) => {
      acc[curr.type] = curr._count.type;
      return acc;
    }, {} as Record<string, number>);
  }

  // ===== REGISTER DEVICE TOKEN =====
  async registerDeviceToken(userId: string, token: string, platform: string) {
    // Deactivate token if it exists for another user
    await this.prisma.deviceToken.updateMany({
      where: { token, userId: { not: userId } },
      data: { isActive: false },
    });

    // Upsert token for current user
    return this.prisma.deviceToken.upsert({
      where: { token },
      create: { token, platform, userId, isActive: true },
      update: { isActive: true, platform },
    });
  }

  // ===== UNREGISTER DEVICE TOKEN =====
  async unregisterDeviceToken(token: string) {
    await this.prisma.deviceToken.updateMany({
      where: { token },
      data: { isActive: false },
    });
    return { success: true };
  }
}
