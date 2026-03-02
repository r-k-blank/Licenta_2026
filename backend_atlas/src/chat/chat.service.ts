import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { NotificationService } from '../notification/notification.service';
import {
  CreateGroupConversationDto,
  CreateMessageDto,
  ForwardMessageDto,
  SendMessageInConversationDto,
  UpdateMessageDto,
} from './dto/create-message.dto';

type AnyObject = Record<string, any>;

@Injectable()
export class ChatService {
  constructor(
    private prisma: PrismaService,
    private notificationService: NotificationService,
  ) {}

  async getOrCreateConversation(userId: string, otherUserId: string) {
    if (userId === otherUserId) {
      throw new BadRequestException('Cannot create conversation with yourself');
    }
    if (await this.isBlockedEitherWay(userId, otherUserId)) {
      throw new ForbiddenException('Cannot create conversation with this user');
    }

    const other = await this.prisma.user.findUnique({
      where: { id: otherUserId },
      select: { id: true },
    });
    if (!other) throw new NotFoundException('User not found');

    const [participant1Id, participant2Id] = [userId, otherUserId].sort();
    let conversation = await this.prisma.conversation.findFirst({
      where: {
        isGroup: false,
        OR: [
          { participant1Id, participant2Id },
          { participant1Id: participant2Id, participant2Id: participant1Id },
        ],
      },
      include: this.getConversationInclude(userId),
    });

    if (!conversation) {
      conversation = await this.prisma.conversation.create({
        data: {
          isGroup: false,
          participant1Id,
          participant2Id,
          members: {
            createMany: {
              data: [
                { userId: participant1Id, role: 'member' },
                { userId: participant2Id, role: 'member' },
              ],
              skipDuplicates: true,
            },
          },
        },
        include: this.getConversationInclude(userId),
      });
    } else {
      await this.ensureLegacyMembers(conversation);
    }

    return this.formatConversation(conversation, userId);
  }

  async createGroupConversation(userId: string, dto: CreateGroupConversationDto) {
    const name = dto.name?.trim();
    if (!name) throw new BadRequestException('Group name is required');

    const memberIds = Array.from(
      new Set(dto.memberIds.filter((id) => id && id !== userId)),
    );
    if (!memberIds.length) {
      throw new BadRequestException('At least one member is required');
    }

    const existing = await this.prisma.user.findMany({
      where: { id: { in: memberIds } },
      select: { id: true },
    });
    if (existing.length !== memberIds.length) {
      throw new NotFoundException('One or more users were not found');
    }

    for (const memberId of memberIds) {
      if (await this.isBlockedEitherWay(userId, memberId)) {
        throw new ForbiddenException('Cannot add blocked users');
      }
    }

    const conversation = await this.prisma.conversation.create({
      data: {
        isGroup: true,
        name,
        avatar: dto.avatar,
        createdById: userId,
        members: {
          createMany: {
            data: [
              { userId, role: 'admin' },
              ...memberIds.map((memberId) => ({ userId: memberId, role: 'member' })),
            ],
            skipDuplicates: true,
          },
        },
      },
      include: this.getConversationInclude(userId),
    });

    return this.formatConversation(conversation, userId);
  }

  async addMembers(conversationId: string, userId: string, memberIds: string[]) {
    const conversation = await this.assertConversationParticipant(
      conversationId,
      userId,
      true,
    );
    if (!conversation.isGroup) {
      throw new BadRequestException('Members can only be added to groups');
    }

    const requester = conversation.members.find((m: any) => m.userId === userId);
    if (conversation.createdById !== userId && requester?.role !== 'admin') {
      throw new ForbiddenException('Only admins can add members');
    }

    const unique = Array.from(new Set(memberIds.filter((id) => id && id !== userId)));
    if (!unique.length) throw new BadRequestException('No valid members');

    const users = await this.prisma.user.findMany({
      where: { id: { in: unique } },
      select: { id: true },
    });
    if (users.length !== unique.length) {
      throw new NotFoundException('One or more users were not found');
    }

    await this.prisma.conversationMember.createMany({
      data: unique.map((memberId) => ({
        conversationId,
        userId: memberId,
        role: 'member',
      })),
      skipDuplicates: true,
    });

    const refreshed = await this.prisma.conversation.findUnique({
      where: { id: conversationId },
      include: this.getConversationInclude(userId),
    });
    if (!refreshed) throw new NotFoundException('Conversation not found');
    return this.formatConversation(refreshed, userId);
  }

  async getConversations(userId: string) {
    const conversations = await this.prisma.conversation.findMany({
      where: {
        OR: [
          { members: { some: { userId } } },
          { participant1Id: userId },
          { participant2Id: userId },
        ],
      },
      include: {
        ...this.getConversationInclude(userId),
        messages: {
          orderBy: { createdAt: 'desc' },
          take: 1,
          include: {
            sender: { select: { id: true, username: true, avatar: true } },
          },
        },
      },
      orderBy: { lastMessageAt: 'desc' },
    });

    return Promise.all(
      conversations.map(async (conversation) => {
        await this.ensureLegacyMembers(conversation);
        const member = conversation.members.find((m: any) => m.userId === userId);
        const unreadWhere: AnyObject = {
          conversationId: conversation.id,
          senderId: { not: userId },
        };
        if (member?.lastSeenAt) unreadWhere.createdAt = { gt: member.lastSeenAt };
        else if (!conversation.isGroup) unreadWhere.isRead = false;

        const unreadCount = await this.prisma.message.count({ where: unreadWhere });
        const lastMessage = conversation.messages[0]
          ? this.formatMessage(conversation.messages[0], userId, conversation)
          : null;

        return {
          ...this.formatConversation(conversation, userId),
          unreadCount,
          lastMessage,
        };
      }),
    );
  }

  async getMessages(conversationId: string, userId: string, page = 1, limit = 50) {
    const conversation = await this.assertConversationParticipant(
      conversationId,
      userId,
      true,
    );
    const safePage = Math.max(1, page);
    const safeLimit = Math.max(1, Math.min(limit, 100));
    const skip = (safePage - 1) * safeLimit;

    const [messages, total] = await Promise.all([
      this.prisma.message.findMany({
        where: { conversationId },
        orderBy: { createdAt: 'desc' },
        skip,
        take: safeLimit,
        include: {
          sender: { select: { id: true, username: true, avatar: true } },
          forwardedFromMessage: {
            include: {
              sender: { select: { id: true, username: true, avatar: true } },
            },
          },
        },
      }),
      this.prisma.message.count({ where: { conversationId } }),
    ]);

    await this.markConversationReadInternal(conversation, userId);

    return {
      messages: messages
        .map((m) => this.formatMessage(m, userId, conversation))
        .reverse(),
      total,
      page: safePage,
      totalPages: Math.ceil(total / safeLimit),
    };
  }

  async searchMessages(
    conversationId: string,
    userId: string,
    query: string,
    page = 1,
    limit = 30,
  ) {
    const q = query?.trim();
    if (!q) return { messages: [], total: 0, page: 1, totalPages: 1 };
    const conversation = await this.assertConversationParticipant(
      conversationId,
      userId,
      true,
    );
    const safePage = Math.max(1, page);
    const safeLimit = Math.max(1, Math.min(limit, 100));
    const skip = (safePage - 1) * safeLimit;

    const where = {
      conversationId,
      content: { contains: q, mode: 'insensitive' as const },
    };

    const [messages, total] = await Promise.all([
      this.prisma.message.findMany({
        where,
        orderBy: { createdAt: 'desc' },
        skip,
        take: safeLimit,
        include: {
          sender: { select: { id: true, username: true, avatar: true } },
          forwardedFromMessage: {
            include: {
              sender: { select: { id: true, username: true, avatar: true } },
            },
          },
        },
      }),
      this.prisma.message.count({ where }),
    ]);

    return {
      messages: messages.map((m) => this.formatMessage(m, userId, conversation)),
      total,
      page: safePage,
      totalPages: Math.ceil(total / safeLimit),
    };
  }

  async sendMessage(userId: string, dto: CreateMessageDto) {
    const conversation = await this.getOrCreateConversation(userId, dto.receiverId);
    return this.sendMessageInConversation(conversation.id, userId, {
      content: dto.content,
      type: dto.type,
      imageUrl: dto.imageUrl,
      latitude: dto.latitude,
      longitude: dto.longitude,
      locationName: dto.locationName,
      audioUrl: dto.audioUrl,
      durationMs: dto.durationMs,
    });
  }

  async sendMessageInConversation(
    conversationId: string,
    userId: string,
    dto: SendMessageInConversationDto & { forwardedFromMessageId?: string },
  ) {
    const conversation = await this.assertConversationParticipant(
      conversationId,
      userId,
      true,
    );
    const type = this.resolveType(dto);
    this.validateMessagePayload(type, dto);

    const sender = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { id: true, username: true, avatar: true },
    });
    if (!sender) throw new NotFoundException('Sender not found');

    const recipients = this.getConversationUserIds(conversation).filter(
      (id) => id !== userId,
    );
    if (!conversation.isGroup && recipients.length === 1) {
      if (await this.isBlockedEitherWay(userId, recipients[0])) {
        throw new ForbiddenException('Cannot message this user');
      }
    }

    const content = this.resolveContent(type, dto);
    const preview = this.buildMessagePreview(
      type,
      content,
      dto.locationName,
      !!dto.forwardedFromMessageId,
    );

    const [message] = await this.prisma.$transaction([
      this.prisma.message.create({
        data: {
          content,
          type,
          senderId: userId,
          conversationId,
          imageUrl: dto.imageUrl,
          latitude: dto.latitude,
          longitude: dto.longitude,
          locationName: dto.locationName,
          audioUrl: dto.audioUrl,
          durationMs: dto.durationMs,
          forwardedFromMessageId: dto.forwardedFromMessageId,
        },
        include: {
          sender: { select: { id: true, username: true, avatar: true } },
          forwardedFromMessage: {
            include: {
              sender: { select: { id: true, username: true, avatar: true } },
            },
          },
        },
      }),
      this.prisma.conversation.update({
        where: { id: conversationId },
        data: { lastMessageAt: new Date(), lastMessagePreview: preview },
      }),
    ]);

    for (const recipientId of recipients) {
      this.notificationService.sendChatEvent(recipientId, 'new_message', {
        ...this.formatMessage(message, recipientId, conversation),
        conversationId,
      });
      const muted = await this.isConversationMutedForUser(conversationId, recipientId);
      if (!muted) {
        await this.notificationService.createNotification({
          type: 'new_message',
          message: conversation.isGroup ? `${sender.username}: ${preview}` : preview,
          fromId: userId,
          fromName: sender.username || 'Someone',
          fromPhoto: sender.avatar,
          toUserId: recipientId,
          conversationId,
        });
      }
    }

    return this.formatMessage(message, userId, conversation);
  }

  async markAsRead(conversationId: string, userId: string) {
    const conversation = await this.assertConversationParticipant(
      conversationId,
      userId,
      true,
    );
    const markedAsRead = await this.markConversationReadInternal(conversation, userId);
    return { markedAsRead };
  }

  async deleteMessage(messageId: string, userId: string) {
    const message = await this.prisma.message.findUnique({
      where: { id: messageId },
      include: { conversation: { include: this.getConversationInclude() } },
    });
    if (!message) throw new NotFoundException('Message not found');
    if (message.senderId !== userId) throw new ForbiddenException('Not your message');

    await this.prisma.message.delete({ where: { id: messageId } });
    await this.updateConversationLastMessage(message.conversationId);

    for (const recipientId of this.getConversationUserIds(message.conversation).filter(
      (id) => id !== userId,
    )) {
      this.notificationService.sendChatEvent(recipientId, 'message_deleted', {
        conversationId: message.conversationId,
        messageId,
      });
    }
    return { success: true };
  }

  async editMessage(messageId: string, userId: string, dto: UpdateMessageDto) {
    const content = dto.content?.trim();
    if (!content) throw new BadRequestException('Message content cannot be empty');

    const current = await this.prisma.message.findUnique({
      where: { id: messageId },
      include: { conversation: { include: this.getConversationInclude(userId) } },
    });
    if (!current) throw new NotFoundException('Message not found');
    if (current.senderId !== userId) throw new ForbiddenException('Not your message');
    if (current.type !== 'text') {
      throw new BadRequestException('Only text messages can be edited');
    }

    const message = await this.prisma.message.update({
      where: { id: messageId },
      data: { content, editedAt: new Date() },
      include: {
        sender: { select: { id: true, username: true, avatar: true } },
        forwardedFromMessage: {
          include: {
            sender: { select: { id: true, username: true, avatar: true } },
          },
        },
      },
    });

    await this.updateConversationLastMessage(current.conversationId);
    for (const recipientId of this.getConversationUserIds(current.conversation).filter(
      (id) => id !== userId,
    )) {
      this.notificationService.sendChatEvent(recipientId, 'message_updated', {
        conversationId: current.conversationId,
        message: this.formatMessage(message, recipientId, current.conversation),
      });
    }

    return this.formatMessage(message, userId, current.conversation);
  }

  async forwardMessage(messageId: string, userId: string, dto: ForwardMessageDto) {
    if (!dto.targetConversationId && !dto.receiverId) {
      throw new BadRequestException(
        'receiverId or targetConversationId is required',
      );
    }

    const source = await this.prisma.message.findUnique({ where: { id: messageId } });
    if (!source) throw new NotFoundException('Source message not found');
    await this.assertConversationParticipant(source.conversationId, userId, false);

    let targetConversationId = dto.targetConversationId;
    if (!targetConversationId && dto.receiverId) {
      const conv = await this.getOrCreateConversation(userId, dto.receiverId);
      targetConversationId = conv.id;
    }
    if (!targetConversationId) {
      throw new BadRequestException('Could not resolve target conversation');
    }

    return this.sendMessageInConversation(targetConversationId, userId, {
      content: source.content,
      type: source.type,
      imageUrl: source.imageUrl,
      latitude: source.latitude,
      longitude: source.longitude,
      locationName: source.locationName,
      audioUrl: source.audioUrl,
      durationMs: source.durationMs,
      forwardedFromMessageId: source.id,
    });
  }

  async muteConversation(conversationId: string, userId: string, durationHours?: number) {
    await this.assertConversationParticipant(conversationId, userId, false);
    const mutedUntil =
      durationHours && durationHours > 0
        ? new Date(Date.now() + durationHours * 3600000)
        : null;

    await this.prisma.conversationMute.upsert({
      where: { conversationId_userId: { conversationId, userId } },
      create: { conversationId, userId, mutedUntil },
      update: { mutedUntil },
    });
    return { success: true, mutedUntil };
  }

  async unmuteConversation(conversationId: string, userId: string) {
    await this.assertConversationParticipant(conversationId, userId, false);
    await this.prisma.conversationMute.deleteMany({
      where: { conversationId, userId },
    });
    return { success: true };
  }

  async deleteConversation(conversationId: string, userId: string) {
    const conversation = await this.assertConversationParticipant(
      conversationId,
      userId,
      true,
    );

    if (conversation.isGroup) {
      await this.prisma.conversationMember.deleteMany({
        where: { conversationId, userId },
      });
      const membersLeft = await this.prisma.conversationMember.count({
        where: { conversationId },
      });
      if (membersLeft === 0) {
        await this.prisma.conversation.delete({ where: { id: conversationId } });
      }
      return { success: true, leftGroup: true };
    }

    await this.prisma.conversation.delete({ where: { id: conversationId } });
    return { success: true };
  }

  async getUnreadCount(userId: string) {
    const memberships = await this.prisma.conversationMember.findMany({
      where: { userId },
      select: { conversationId: true, lastSeenAt: true },
    });

    if (!memberships.length) {
      const legacy = await this.prisma.message.count({
        where: {
          conversation: {
            OR: [{ participant1Id: userId }, { participant2Id: userId }],
          },
          senderId: { not: userId },
          isRead: false,
        },
      });
      return { count: legacy };
    }

    let count = 0;
    for (const item of memberships) {
      const where: AnyObject = {
        conversationId: item.conversationId,
        senderId: { not: userId },
      };
      if (item.lastSeenAt) where.createdAt = { gt: item.lastSeenAt };
      count += await this.prisma.message.count({ where });
    }
    return { count };
  }

  async canMessage(userId: string, targetUserId: string) {
    if (await this.isBlockedEitherWay(userId, targetUserId)) {
      return { canMessage: false, reason: 'Messaging unavailable' };
    }

    const targetUser = await this.prisma.user.findUnique({
      where: { id: targetUserId },
      select: { isPrivate: true },
    });
    if (!targetUser) return { canMessage: false, reason: 'User not found' };

    if (targetUser.isPrivate) {
      const follow = await this.prisma.follow.findFirst({
        where: {
          OR: [
            { followerId: userId, followingId: targetUserId, status: 'active' },
            { followerId: targetUserId, followingId: userId, status: 'active' },
          ],
        },
      });
      if (!follow) {
        return {
          canMessage: false,
          reason: 'Must be following to message this user',
        };
      }
    }

    return { canMessage: true };
  }

  private async markConversationReadInternal(conversation: any, userId: string) {
    const now = new Date();
    let markedAsRead = 0;
    if (!conversation.isGroup) {
      const result = await this.prisma.message.updateMany({
        where: {
          conversationId: conversation.id,
          senderId: { not: userId },
          isRead: false,
        },
        data: { isRead: true, readAt: now },
      });
      markedAsRead = result.count;
    }

    await this.prisma.conversationMember.upsert({
      where: { conversationId_userId: { conversationId: conversation.id, userId } },
      create: {
        conversationId: conversation.id,
        userId,
        role: 'member',
        lastSeenAt: now,
      },
      update: { lastSeenAt: now },
    });

    for (const recipientId of this.getConversationUserIds(conversation).filter(
      (id) => id !== userId,
    )) {
      this.notificationService.sendChatEvent(recipientId, 'message_read', {
        conversationId: conversation.id,
        readerId: userId,
        readAt: now,
      });
    }

    return markedAsRead;
  }

  private async assertConversationParticipant(
    conversationId: string,
    userId: string,
    includeMembers: boolean,
  ) {
    const conversation = await this.prisma.conversation.findUnique({
      where: { id: conversationId },
      include: includeMembers
        ? this.getConversationInclude(userId)
        : this.getConversationInclude(),
    });
    if (!conversation) throw new NotFoundException('Conversation not found');

    const isMember = conversation.members.some((m: any) => m.userId === userId);
    const isLegacy =
      conversation.participant1Id === userId || conversation.participant2Id === userId;
    if (!isMember && !isLegacy) {
      throw new ForbiddenException('Not a participant in this conversation');
    }
    if (isLegacy && !isMember) {
      await this.prisma.conversationMember.upsert({
        where: { conversationId_userId: { conversationId, userId } },
        create: { conversationId, userId, role: 'member' },
        update: {},
      });
    }

    await this.ensureLegacyMembers(conversation);
    return conversation;
  }

  private async ensureLegacyMembers(conversation: any) {
    const ids = [conversation.participant1Id, conversation.participant2Id].filter(
      Boolean,
    );
    if (!ids.length) return;
    await this.prisma.conversationMember.createMany({
      data: ids.map((id: string) => ({
        conversationId: conversation.id,
        userId: id,
        role: 'member',
      })),
      skipDuplicates: true,
    });
  }

  private async updateConversationLastMessage(conversationId: string) {
    const latest = await this.prisma.message.findFirst({
      where: { conversationId },
      orderBy: { createdAt: 'desc' },
    });
    await this.prisma.conversation.update({
      where: { id: conversationId },
      data: {
        lastMessageAt: latest?.createdAt || new Date(),
        lastMessagePreview: latest
          ? this.buildMessagePreview(
              latest.type,
              latest.content,
              latest.locationName,
              !!latest.forwardedFromMessageId,
            )
          : null,
      },
    });
  }

  private async isConversationMutedForUser(conversationId: string, userId: string) {
    const mute = await this.prisma.conversationMute.findFirst({
      where: {
        conversationId,
        userId,
        OR: [{ mutedUntil: null }, { mutedUntil: { gt: new Date() } }],
      },
      select: { id: true },
    });
    return !!mute;
  }

  private resolveType(dto: SendMessageInConversationDto) {
    if (dto.type) return dto.type;
    if (dto.audioUrl) return 'voice';
    if (dto.imageUrl) return 'image';
    if (dto.latitude !== undefined && dto.longitude !== undefined) return 'location';
    return 'text';
  }

  private validateMessagePayload(type: string, dto: SendMessageInConversationDto) {
    const content = dto.content?.trim();
    if (type === 'text' && !content) {
      throw new BadRequestException('Text content is required');
    }
    if (type === 'image' && !dto.imageUrl) {
      throw new BadRequestException('imageUrl is required for image');
    }
    if (
      type === 'location' &&
      (dto.latitude === undefined || dto.longitude === undefined)
    ) {
      throw new BadRequestException('latitude and longitude are required');
    }
    if (type === 'voice' && !dto.audioUrl) {
      throw new BadRequestException('audioUrl is required for voice');
    }
  }

  private resolveContent(type: string, dto: SendMessageInConversationDto) {
    const content = dto.content?.trim();
    if (type === 'text') return content || '';
    if (type === 'image') return content || 'Image';
    if (type === 'location') return content || dto.locationName || 'Location';
    if (type === 'voice') return content || 'Voice message';
    return content || '';
  }

  private buildMessagePreview(
    type: string,
    content: string,
    locationName?: string,
    forwarded = false,
  ) {
    let preview = content.substring(0, 60);
    if (type === 'image') preview = '📷 Image';
    if (type === 'location') preview = `📍 ${locationName || 'Location'}`;
    if (type === 'voice') preview = '🎤 Voice message';
    return forwarded ? `↪ ${preview}` : preview;
  }

  private getConversationUserIds(conversation: any): string[] {
    const ids = new Set<string>();
    for (const member of conversation.members || []) {
      if (member.userId) ids.add(member.userId);
    }
    if (conversation.participant1Id) ids.add(conversation.participant1Id);
    if (conversation.participant2Id) ids.add(conversation.participant2Id);
    return Array.from(ids);
  }

  private getConversationInclude(currentUserId?: string) {
    return {
      participant1: { select: { id: true, username: true, avatar: true } },
      participant2: { select: { id: true, username: true, avatar: true } },
      members: {
        include: {
          user: { select: { id: true, username: true, avatar: true } },
        },
      },
      mutedBy: currentUserId
        ? {
            where: { userId: currentUserId },
            select: { id: true, userId: true, mutedUntil: true },
          }
        : {
            select: { id: true, userId: true, mutedUntil: true },
          },
    };
  }

  private formatConversation(conversation: any, currentUserId: string) {
    const members = (conversation.members || []).map((member: any) => ({
      id: member.userId,
      username: member.user?.username || 'Unknown',
      avatar: member.user?.avatar || null,
      role: member.role,
      lastSeenAt: member.lastSeenAt,
    }));

    const other =
      members.find((member: any) => member.id !== currentUserId) ||
      (conversation.participant1Id === currentUserId
        ? conversation.participant2
        : conversation.participant1) || { id: '', username: 'Unknown', avatar: null };

    const name =
      conversation.name ||
      members
        .filter((member: any) => member.id !== currentUserId)
        .map((member: any) => member.username)
        .join(', ') ||
      'Group';

    const mute = (conversation.mutedBy || []).find(
      (entry: any) => entry.userId === currentUserId,
    );
    const isMuted =
      !!mute && (!mute.mutedUntil || new Date(mute.mutedUntil) > new Date());

    return {
      id: conversation.id,
      isGroup: !!conversation.isGroup,
      name: conversation.isGroup ? name : null,
      avatar: conversation.isGroup ? conversation.avatar : other.avatar,
      memberCount: members.length,
      members,
      isMuted,
      mutedUntil: mute?.mutedUntil || null,
      otherUser: {
        id: other.id || '',
        username: other.username || 'Unknown',
        avatar: other.avatar || null,
      },
      lastMessageAt: conversation.lastMessageAt,
      lastMessagePreview: conversation.lastMessagePreview,
      createdAt: conversation.createdAt,
    };
  }

  private formatMessage(message: any, currentUserId: string, conversation?: any) {
    const seenBy = conversation
      ? (conversation.members || [])
          .filter(
            (member: any) =>
              member.userId !== message.senderId &&
              !!member.lastSeenAt &&
              new Date(member.lastSeenAt).getTime() >=
                new Date(message.createdAt).getTime(),
          )
          .map((member: any) => ({
            userId: member.userId,
            username: member.user?.username || 'Unknown',
            avatar: member.user?.avatar || null,
            seenAt: member.lastSeenAt,
          }))
      : [];

    const isOwn = message.senderId === currentUserId;

    return {
      id: message.id,
      content: message.content,
      type: message.type,
      senderId: message.senderId,
      senderName: message.sender?.username || 'Unknown',
      senderAvatar: message.sender?.avatar || '',
      isOwn,
      isRead: isOwn ? seenBy.length > 0 || !!message.isRead : !!message.isRead,
      readAt: message.readAt,
      editedAt: message.editedAt,
      imageUrl: message.imageUrl,
      audioUrl: message.audioUrl,
      durationMs: message.durationMs,
      latitude: message.latitude,
      longitude: message.longitude,
      locationName: message.locationName,
      forwardedFromMessageId: message.forwardedFromMessageId || null,
      forwardedFrom: message.forwardedFromMessage
        ? {
            id: message.forwardedFromMessage.id,
            senderId: message.forwardedFromMessage.senderId,
            senderName: message.forwardedFromMessage.sender?.username || 'Unknown',
            type: message.forwardedFromMessage.type,
            content: message.forwardedFromMessage.content,
          }
        : null,
      seenBy,
      createdAt: message.createdAt,
      updatedAt: message.updatedAt,
    };
  }

  private async isBlockedEitherWay(userId: string, otherUserId: string) {
    const block = await this.prisma.block.findFirst({
      where: {
        OR: [
          { blockerId: userId, blockedId: otherUserId },
          { blockerId: otherUserId, blockedId: userId },
        ],
      },
      select: { id: true },
    });
    return !!block;
  }
}
