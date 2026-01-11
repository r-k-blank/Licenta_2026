import { Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';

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

  // ===== CREATE NOTIFICATION =====
  async createNotification(data: {
    type: string;
    message: string;
    fromId: string;
    fromName: string;
    fromPhoto?: string;
    toUserId: string;
  }) {
    return this.prisma.notification.create({ data });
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

  // ===== GET UNREAD COUNT =====
  async getUnreadCount(userId: string) {
    const count = await this.prisma.notification.count({
      where: { toUserId: userId, isRead: false },
    });
    return { count };
  }
}
