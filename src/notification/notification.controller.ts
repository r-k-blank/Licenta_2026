import { Controller, Get, Post, Delete, UseGuards, Req, Param, Body, Query } from '@nestjs/common';
import { AuthGuard } from '@nestjs/passport';
import { Request } from 'express';
import { NotificationService } from './notification.service';

@Controller('notifications')
@UseGuards(AuthGuard('jwt'))
export class NotificationController {
  constructor(private readonly notificationService: NotificationService) {}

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
