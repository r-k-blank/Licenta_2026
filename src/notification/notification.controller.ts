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

  @Get('unread-count')
  getUnreadCount(@Req() req: Request) {
    const user = req.user as any;
    return this.notificationService.getUnreadCount(user.id);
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
}
