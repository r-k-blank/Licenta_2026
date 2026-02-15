import { Injectable, NotFoundException, ForbiddenException, BadRequestException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { NotificationService } from '../notification/notification.service';
import { CreateMessageDto, SendMessageInConversationDto } from './dto/create-message.dto';

@Injectable()
export class ChatService {
  constructor(
    private prisma: PrismaService,
    private notificationService: NotificationService,
  ) {}

  // ===== GET OR CREATE CONVERSATION =====
  async getOrCreateConversation(userId: string, otherUserId: string) {
    if (userId === otherUserId) {
      throw new BadRequestException('Cannot create conversation with yourself');
    }

    // Check if other user exists
    const otherUser = await this.prisma.user.findUnique({
      where: { id: otherUserId },
      select: { id: true, username: true, avatar: true },
    });

    if (!otherUser) {
      throw new NotFoundException('User not found');
    }

    // Sort IDs to ensure consistent lookup
    const [participant1Id, participant2Id] = [userId, otherUserId].sort();

    // Try to find existing conversation
    let conversation = await this.prisma.conversation.findFirst({
      where: {
        OR: [
          { participant1Id: userId, participant2Id: otherUserId },
          { participant1Id: otherUserId, participant2Id: userId },
        ],
      },
      include: {
        participant1: { select: { id: true, username: true, avatar: true } },
        participant2: { select: { id: true, username: true, avatar: true } },
      },
    });

    // Create if not exists
    if (!conversation) {
      conversation = await this.prisma.conversation.create({
        data: {
          participant1Id,
          participant2Id,
        },
        include: {
          participant1: { select: { id: true, username: true, avatar: true } },
          participant2: { select: { id: true, username: true, avatar: true } },
        },
      });
    }

    return this.formatConversation(conversation, userId);
  }

  // ===== GET USER CONVERSATIONS =====
  async getConversations(userId: string) {
    const conversations = await this.prisma.conversation.findMany({
      where: {
        OR: [
          { participant1Id: userId },
          { participant2Id: userId },
        ],
      },
      include: {
        participant1: { select: { id: true, username: true, avatar: true } },
        participant2: { select: { id: true, username: true, avatar: true } },
        messages: {
          orderBy: { createdAt: 'desc' },
          take: 1,
          select: {
            content: true,
            type: true,
            createdAt: true,
            senderId: true,
            isRead: true,
          },
        },
      },
      orderBy: { lastMessageAt: 'desc' },
    });

    // Get unread counts for each conversation
    const formattedConversations = await Promise.all(
      conversations.map(async (conv) => {
        const unreadCount = await this.prisma.message.count({
          where: {
            conversationId: conv.id,
            senderId: { not: userId },
            isRead: false,
          },
        });

        return {
          ...this.formatConversation(conv, userId),
          lastMessage: conv.messages[0] || null,
          unreadCount,
        };
      })
    );

    return formattedConversations;
  }

  // ===== GET CONVERSATION MESSAGES =====
  async getMessages(conversationId: string, userId: string, page = 1, limit = 50) {
    // Verify user is participant
    const conversation = await this.prisma.conversation.findUnique({
      where: { id: conversationId },
      select: { participant1Id: true, participant2Id: true },
    });

    if (!conversation) {
      throw new NotFoundException('Conversation not found');
    }

    if (conversation.participant1Id !== userId && conversation.participant2Id !== userId) {
      throw new ForbiddenException('Not a participant in this conversation');
    }

    const skip = (page - 1) * limit;

    const [messages, total] = await Promise.all([
      this.prisma.message.findMany({
        where: { conversationId },
        orderBy: { createdAt: 'desc' },
        skip,
        take: limit,
        include: {
          sender: { select: { id: true, username: true, avatar: true } },
        },
      }),
      this.prisma.message.count({ where: { conversationId } }),
    ]);

    // Mark messages as read
    await this.prisma.message.updateMany({
      where: {
        conversationId,
        senderId: { not: userId },
        isRead: false,
      },
      data: {
        isRead: true,
        readAt: new Date(),
      },
    });

    return {
      messages: messages.map(m => this.formatMessage(m, userId)).reverse(), // Return in chronological order
      total,
      page,
      totalPages: Math.ceil(total / limit),
    };
  }

  // ===== SEND MESSAGE =====
  async sendMessage(userId: string, dto: CreateMessageDto) {
    // Get or create conversation
    const conversation = await this.getOrCreateConversation(userId, dto.receiverId);

    return this.sendMessageInConversation(conversation.id, userId, {
      content: dto.content,
      type: dto.type,
      imageUrl: dto.imageUrl,
      latitude: dto.latitude,
      longitude: dto.longitude,
      locationName: dto.locationName,
    });
  }

  // ===== SEND MESSAGE IN EXISTING CONVERSATION =====
  async sendMessageInConversation(
    conversationId: string,
    userId: string,
    dto: SendMessageInConversationDto,
  ) {
    // Verify user is participant
    const conversation = await this.prisma.conversation.findUnique({
      where: { id: conversationId },
      include: {
        participant1: { select: { id: true, username: true, avatar: true } },
        participant2: { select: { id: true, username: true, avatar: true } },
      },
    });

    if (!conversation) {
      throw new NotFoundException('Conversation not found');
    }

    if (conversation.participant1Id !== userId && conversation.participant2Id !== userId) {
      throw new ForbiddenException('Not a participant in this conversation');
    }

    // Get sender info
    const sender = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { username: true, avatar: true },
    });

    // Determine receiver
    const receiverId = conversation.participant1Id === userId
      ? conversation.participant2Id
      : conversation.participant1Id;

    // Create message and update conversation
    const messagePreview = dto.type === 'image' 
      ? '📷 Image'
      : dto.type === 'location'
        ? `📍 ${dto.locationName || 'Location'}`
        : dto.content.substring(0, 50);

    const [message] = await this.prisma.$transaction([
      this.prisma.message.create({
        data: {
          content: dto.content,
          type: dto.type || 'text',
          senderId: userId,
          conversationId,
          imageUrl: dto.imageUrl,
          latitude: dto.latitude,
          longitude: dto.longitude,
          locationName: dto.locationName,
        },
        include: {
          sender: { select: { id: true, username: true, avatar: true } },
        },
      }),
      this.prisma.conversation.update({
        where: { id: conversationId },
        data: {
          lastMessageAt: new Date(),
          lastMessagePreview: messagePreview,
        },
      }),
    ]);

    const formattedMessage = this.formatMessage(message, userId);

    // Send real-time message via WebSocket
    // Format message for receiver (isOwn should be false for them)
    const messageForReceiver = this.formatMessage(message, receiverId);
    console.log(`📤 [Chat] Sending real-time message to ${receiverId} in conversation ${conversationId}`);
    this.notificationService.sendChatMessage(receiverId, {
      ...messageForReceiver,
      conversationId,
    });

    // Send notification to receiver (stored in DB + WebSocket)
    await this.notificationService.createNotification({
      type: 'new_message',
      message: messagePreview,
      fromId: userId,
      fromName: sender?.username || 'Someone',
      fromPhoto: sender?.avatar,
      toUserId: receiverId,
      conversationId,
    });

    return formattedMessage;
  }

  // ===== MARK MESSAGES AS READ =====
  async markAsRead(conversationId: string, userId: string) {
    // Verify user is participant
    const conversation = await this.prisma.conversation.findUnique({
      where: { id: conversationId },
      select: { participant1Id: true, participant2Id: true },
    });

    if (!conversation) {
      throw new NotFoundException('Conversation not found');
    }

    if (conversation.participant1Id !== userId && conversation.participant2Id !== userId) {
      throw new ForbiddenException('Not a participant in this conversation');
    }

    const result = await this.prisma.message.updateMany({
      where: {
        conversationId,
        senderId: { not: userId },
        isRead: false,
      },
      data: {
        isRead: true,
        readAt: new Date(),
      },
    });

    return { markedAsRead: result.count };
  }

  // ===== DELETE MESSAGE =====
  async deleteMessage(messageId: string, userId: string) {
    const message = await this.prisma.message.findUnique({
      where: { id: messageId },
      select: { senderId: true },
    });

    if (!message) {
      throw new NotFoundException('Message not found');
    }

    if (message.senderId !== userId) {
      throw new ForbiddenException('Not your message');
    }

    await this.prisma.message.delete({ where: { id: messageId } });
    return { success: true };
  }

  // ===== DELETE CONVERSATION =====
  async deleteConversation(conversationId: string, userId: string) {
    const conversation = await this.prisma.conversation.findUnique({
      where: { id: conversationId },
      select: { participant1Id: true, participant2Id: true },
    });

    if (!conversation) {
      throw new NotFoundException('Conversation not found');
    }

    if (conversation.participant1Id !== userId && conversation.participant2Id !== userId) {
      throw new ForbiddenException('Not a participant in this conversation');
    }

    await this.prisma.conversation.delete({ where: { id: conversationId } });
    return { success: true };
  }

  // ===== GET UNREAD COUNT =====
  async getUnreadCount(userId: string) {
    const count = await this.prisma.message.count({
      where: {
        conversation: {
          OR: [
            { participant1Id: userId },
            { participant2Id: userId },
          ],
        },
        senderId: { not: userId },
        isRead: false,
      },
    });

    return { count };
  }

  // ===== CHECK IF CAN MESSAGE =====
  async canMessage(userId: string, targetUserId: string) {
    // Check if target user exists
    const targetUser = await this.prisma.user.findUnique({
      where: { id: targetUserId },
      select: { isPrivate: true },
    });

    if (!targetUser) {
      return { canMessage: false, reason: 'User not found' };
    }

    // If user is private, check if they follow each other
    if (targetUser.isPrivate) {
      const mutualFollow = await this.prisma.follow.findFirst({
        where: {
          OR: [
            { followerId: userId, followingId: targetUserId, status: 'active' },
            { followerId: targetUserId, followingId: userId, status: 'active' },
          ],
        },
      });

      if (!mutualFollow) {
        return { canMessage: false, reason: 'Must be following to message this user' };
      }
    }

    return { canMessage: true };
  }

  // ===== HELPER: Format conversation =====
  private formatConversation(conversation: any, currentUserId: string) {
    const otherUser = conversation.participant1Id === currentUserId
      ? conversation.participant2
      : conversation.participant1;

    return {
      id: conversation.id,
      otherUser: {
        id: otherUser.id,
        username: otherUser.username,
        avatar: otherUser.avatar,
      },
      lastMessageAt: conversation.lastMessageAt,
      lastMessagePreview: conversation.lastMessagePreview,
      createdAt: conversation.createdAt,
    };
  }

  // ===== HELPER: Format message =====
  private formatMessage(message: any, currentUserId: string) {
    return {
      id: message.id,
      content: message.content,
      type: message.type,
      senderId: message.senderId,
      senderName: message.sender?.username || 'Unknown',
      senderAvatar: message.sender?.avatar || '',
      isOwn: message.senderId === currentUserId,
      isRead: message.isRead,
      readAt: message.readAt,
      imageUrl: message.imageUrl,
      latitude: message.latitude,
      longitude: message.longitude,
      locationName: message.locationName,
      createdAt: message.createdAt,
    };
  }
}
