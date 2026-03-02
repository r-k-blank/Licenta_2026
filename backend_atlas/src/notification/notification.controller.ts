import { Controller, Get, Post, Delete, UseGuards, Req, Param, Body, Query } from '@nestjs/common';
import { AuthGuard } from '@nestjs/passport';
import { Request } from 'express';
import { NotificationService } from './notification.service';

@Controller('notifications')
@UseGuards(AuthGuard('jwt'))
export class NotificationController {
  constructor(private readonly notificationService: NotificationService) {}

  // ===== TEST ENDPOINT - Trimite notificare de test către tine =====
  @Post('test')
  async sendTestNotification(@Req() req: Request) {
    const user = req.user as any;
    
    // Trimite o notificare de test către tine însuți
    const notification = await this.notificationService.createNotification({
      type: 'like',
      message: 'liked your post (TEST)',
      fromId: user.id,
      fromName: 'Test User',
      fromPhoto: null,
      toUserId: user.id, // Către tine
      postId: 'test-post-id',
    });

    return {
      success: true,
      message: 'Test notification sent via WebSocket',
      notification,
    };
  }

  // ===== GET NTFY TOPIC - Pentru subscripție push notifications =====
  @Get('push-topic')
  getPushTopic(@Req() req: Request) {
    const user = req.user as any;
    const topic = this.notificationService.getUserNtfyTopic(user.id);
    const ntfyUrl = process.env.NTFY_PUBLIC_URL || 'http://192.168.1.7:8090';
    return {
      topic,
      ntfyUrl,
      subscribeUrl: `${ntfyUrl}/${topic}/json`,
    };
  }

  @Get()
  getNotifications(@Req() req: Request, @Query('limit') limit?: string) {
    const user = req.user as any;
    return this.notificationService.getNotifications(user.id, limit ? parseInt(limit) : 50);
  }

  @Get('type/:type')
  getNotificationsByType(
    @Req() req: Request,
    @Param('type') type: string,
    @Query('limit') limit?: string,
  ) {
    const user = req.user as any;
    return this.notificationService.getNotificationsByType(user.id, type, limit ? parseInt(limit) : 50);
  }

  @Get('unread-count')
  getUnreadCount(@Req() req: Request) {
    const user = req.user as any;
    return this.notificationService.getUnreadCount(user.id);
  }

  @Get('unread-count-by-type')
  getUnreadCountByType(@Req() req: Request) {
    const user = req.user as any;
    return this.notificationService.getUnreadCountByType(user.id);
  }

  @Post(':id/read')
  markAsRead(@Req() req: Request, @Param('id') id: string) {
    const user = req.user as any;
    return this.notificationService.markAsRead(id, user.id);
  }

  @Post('read-all')
  markAllAsRead(@Req() req: Request) {
    const user = req.user as any;
    return this.notificationService.markAllAsRead(user.id);
  }

  @Post('read-type/:type')
  markTypeAsRead(@Req() req: Request, @Param('type') type: string) {
    const user = req.user as any;
    return this.notificationService.markTypeAsRead(user.id, type);
  }

  @Post(':id/status')
  updateStatus(
    @Req() req: Request,
    @Param('id') id: string,
    @Body() body: { status: string }
  ) {
    const user = req.user as any;
    return this.notificationService.updateStatus(id, user.id, body.status);
  }

  @Delete(':id')
  deleteNotification(@Req() req: Request, @Param('id') id: string) {
    const user = req.user as any;
    return this.notificationService.deleteNotification(id, user.id);
  }

  @Delete('type/:type')
  deleteNotificationsByType(@Req() req: Request, @Param('type') type: string) {
    const user = req.user as any;
    return this.notificationService.deleteNotificationsByType(user.id, type);
  }

  // ===== DEVICE TOKEN MANAGEMENT =====
  @Post('device-token')
  registerDeviceToken(
    @Req() req: Request,
    @Body() body: { token: string; platform: string },
  ) {
    const user = req.user as any;
    return this.notificationService.registerDeviceToken(user.id, body.token, body.platform);
  }

  @Delete('device-token')
  unregisterDeviceToken(@Body() body: { token: string }) {
    return this.notificationService.unregisterDeviceToken(body.token);
  }
}
