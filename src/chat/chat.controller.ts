import {
  Controller,
  Get,
  Post,
  Delete,
  Patch,
  Body,
  Param,
  Query,
  UseGuards,
  Req,
} from '@nestjs/common';
import { AuthGuard } from '@nestjs/passport';
import { Request } from 'express';
import { ChatService } from './chat.service';
import {
  AddConversationMembersDto,
  CreateGroupConversationDto,
  CreateMessageDto,
  ForwardMessageDto,
  MuteConversationDto,
  SendMessageInConversationDto,
  UpdateMessageDto,
} from './dto/create-message.dto';

@Controller('chat')
@UseGuards(AuthGuard('jwt'))
export class ChatController {
  constructor(private readonly chatService: ChatService) {}

  // ===== GET ALL CONVERSATIONS =====
  @Get('conversations')
  getConversations(@Req() req: Request) {
    const user = req.user as any;
    return this.chatService.getConversations(user.id);
  }

  // ===== GET OR CREATE CONVERSATION WITH USER =====
  @Post('conversations/with/:userId')
  getOrCreateConversation(
    @Req() req: Request,
    @Param('userId') otherUserId: string,
  ) {
    const user = req.user as any;
    return this.chatService.getOrCreateConversation(user.id, otherUserId);
  }

  // ===== CREATE GROUP CONVERSATION =====
  @Post('groups')
  createGroupConversation(
    @Req() req: Request,
    @Body() dto: CreateGroupConversationDto,
  ) {
    const user = req.user as any;
    return this.chatService.createGroupConversation(user.id, dto);
  }

  // ===== ADD MEMBERS TO GROUP =====
  @Post('conversations/:conversationId/members')
  addMembers(
    @Req() req: Request,
    @Param('conversationId') conversationId: string,
    @Body() dto: AddConversationMembersDto,
  ) {
    const user = req.user as any;
    return this.chatService.addMembers(conversationId, user.id, dto.memberIds);
  }

  // ===== GET CONVERSATION MESSAGES =====
  @Get('conversations/:conversationId/messages')
  getMessages(
    @Req() req: Request,
    @Param('conversationId') conversationId: string,
    @Query('page') page?: string,
    @Query('limit') limit?: string,
  ) {
    const user = req.user as any;
    return this.chatService.getMessages(
      conversationId,
      user.id,
      page ? parseInt(page) : 1,
      limit ? parseInt(limit) : 50,
    );
  }

  // ===== SEARCH MESSAGES =====
  @Get('conversations/:conversationId/messages/search')
  searchMessages(
    @Req() req: Request,
    @Param('conversationId') conversationId: string,
    @Query('q') query: string,
    @Query('page') page?: string,
    @Query('limit') limit?: string,
  ) {
    const user = req.user as any;
    return this.chatService.searchMessages(
      conversationId,
      user.id,
      query,
      page ? parseInt(page) : 1,
      limit ? parseInt(limit) : 30,
    );
  }

  // ===== SEND MESSAGE (creates conversation if needed) =====
  @Post('messages')
  sendMessage(@Req() req: Request, @Body() dto: CreateMessageDto) {
    const user = req.user as any;
    return this.chatService.sendMessage(user.id, dto);
  }

  // ===== SEND MESSAGE IN EXISTING CONVERSATION =====
  @Post('conversations/:conversationId/messages')
  sendMessageInConversation(
    @Req() req: Request,
    @Param('conversationId') conversationId: string,
    @Body() dto: SendMessageInConversationDto,
  ) {
    const user = req.user as any;
    return this.chatService.sendMessageInConversation(conversationId, user.id, dto);
  }

  // ===== MARK MESSAGES AS READ =====
  @Post('conversations/:conversationId/read')
  markAsRead(
    @Req() req: Request,
    @Param('conversationId') conversationId: string,
  ) {
    const user = req.user as any;
    return this.chatService.markAsRead(conversationId, user.id);
  }

  // ===== DELETE MESSAGE =====
  @Delete('messages/:messageId')
  deleteMessage(@Req() req: Request, @Param('messageId') messageId: string) {
    const user = req.user as any;
    return this.chatService.deleteMessage(messageId, user.id);
  }

  // ===== EDIT MESSAGE =====
  @Patch('messages/:messageId')
  editMessage(
    @Req() req: Request,
    @Param('messageId') messageId: string,
    @Body() dto: UpdateMessageDto,
  ) {
    const user = req.user as any;
    return this.chatService.editMessage(messageId, user.id, dto);
  }

  // ===== FORWARD MESSAGE =====
  @Post('messages/:messageId/forward')
  forwardMessage(
    @Req() req: Request,
    @Param('messageId') messageId: string,
    @Body() dto: ForwardMessageDto,
  ) {
    const user = req.user as any;
    return this.chatService.forwardMessage(messageId, user.id, dto);
  }

  // ===== MUTE CONVERSATION =====
  @Post('conversations/:conversationId/mute')
  muteConversation(
    @Req() req: Request,
    @Param('conversationId') conversationId: string,
    @Body() dto: MuteConversationDto,
  ) {
    const user = req.user as any;
    return this.chatService.muteConversation(conversationId, user.id, dto.durationHours);
  }

  // ===== UNMUTE CONVERSATION =====
  @Delete('conversations/:conversationId/mute')
  unmuteConversation(
    @Req() req: Request,
    @Param('conversationId') conversationId: string,
  ) {
    const user = req.user as any;
    return this.chatService.unmuteConversation(conversationId, user.id);
  }

  // ===== DELETE CONVERSATION =====
  @Delete('conversations/:conversationId')
  deleteConversation(
    @Req() req: Request,
    @Param('conversationId') conversationId: string,
  ) {
    const user = req.user as any;
    return this.chatService.deleteConversation(conversationId, user.id);
  }

  // ===== GET UNREAD COUNT =====
  @Get('unread-count')
  getUnreadCount(@Req() req: Request) {
    const user = req.user as any;
    return this.chatService.getUnreadCount(user.id);
  }

  // ===== CHECK IF CAN MESSAGE USER =====
  @Get('can-message/:userId')
  canMessage(@Req() req: Request, @Param('userId') targetUserId: string) {
    const user = req.user as any;
    return this.chatService.canMessage(user.id, targetUserId);
  }
}
