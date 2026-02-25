import {
  WebSocketGateway,
  WebSocketServer,
  SubscribeMessage,
  OnGatewayConnection,
  OnGatewayDisconnect,
  ConnectedSocket,
  MessageBody,
} from '@nestjs/websockets';
import { Server, Socket } from 'socket.io';
import { JwtService } from '@nestjs/jwt';
import { ConfigService } from '@nestjs/config';

interface AuthenticatedSocket extends Socket {
  userId?: string;
}

@WebSocketGateway({
  cors: {
    origin: '*',
    credentials: true,
  },
  namespace: '/notifications',
})
export class NotificationGateway implements OnGatewayConnection, OnGatewayDisconnect {
  @WebSocketServer()
  server: Server;

  // Map userId -> Set of socket IDs (user can have multiple devices)
  private userSockets: Map<string, Set<string>> = new Map();

  constructor(
    private jwtService: JwtService,
    private configService: ConfigService,
  ) {}

  // ===== CONNECTION HANDLING =====
  async handleConnection(client: AuthenticatedSocket) {
    try {
      // Extract token from query or auth header
      const token = client.handshake.query.token as string ||
        client.handshake.auth?.token ||
        client.handshake.headers.authorization?.replace('Bearer ', '');

      if (!token) {
        console.log('🔌 [WS] Connection rejected - no token');
        client.disconnect();
        return;
      }

      // Verify JWT
      const payload = this.jwtService.verify(token, {
        secret: this.configService.get('JWT_SECRET'),
      });

      const userId = payload.sub;
      client.userId = userId;

      // Join user's personal room
      client.join(`user:${userId}`);

      // Track socket
      if (!this.userSockets.has(userId)) {
        this.userSockets.set(userId, new Set());
      }
      this.userSockets.get(userId)!.add(client.id);

      console.log(`🔌 [WS] Connected: ${userId} (socket: ${client.id})`);
      console.log(`📊 [WS] Online users: ${this.userSockets.size}`);

      // Notify client of successful connection
      client.emit('connected', { userId, message: 'Connected successfully' });
    } catch (error) {
      console.log('🔌 [WS] Connection rejected - invalid token:', error.message);
      client.disconnect();
    }
  }

  handleDisconnect(client: AuthenticatedSocket) {
    const userId = client.userId;
    if (userId) {
      const sockets = this.userSockets.get(userId);
      if (sockets) {
        sockets.delete(client.id);
        if (sockets.size === 0) {
          this.userSockets.delete(userId);
        }
      }
      console.log(`🔌 [WS] Disconnected: ${userId} (socket: ${client.id})`);
      console.log(`📊 [WS] Online users: ${this.userSockets.size}`);
    }
  }

  // ===== SEND NOTIFICATION TO USER =====
  sendNotificationToUser(userId: string, notification: any) {
    console.log(`📤 [WS] Sending notification to user:${userId}`);
    this.server.to(`user:${userId}`).emit('notification', notification);
  }

  // ===== SEND MESSAGE TO USER (for chat) =====
  sendMessageToUser(userId: string, message: any) {
    this.sendChatEventToUser(userId, 'new_message', message);
  }

  // ===== SEND GENERIC CHAT EVENT TO USER =====
  sendChatEventToUser(userId: string, event: string, payload: any) {
    console.log(`📤 [WS] Sending ${event} to user:${userId}`);
    this.server.to(`user:${userId}`).emit(event, payload);
  }

  // ===== SEND TYPING INDICATOR =====
  sendTypingIndicator(userId: string, data: { conversationId: string; isTyping: boolean; fromUserId: string }) {
    this.server.to(`user:${userId}`).emit('typing', data);
  }

  // ===== CHECK IF USER IS ONLINE =====
  isUserOnline(userId: string): boolean {
    return this.userSockets.has(userId) && this.userSockets.get(userId)!.size > 0;
  }

  // ===== GET ONLINE USERS =====
  getOnlineUsers(): string[] {
    return Array.from(this.userSockets.keys());
  }

  // ===== CLIENT SUBSCRIBING TO TYPING =====
  @SubscribeMessage('typing')
  handleTyping(
    @ConnectedSocket() client: AuthenticatedSocket,
    @MessageBody() data: { conversationId: string; toUserId: string; isTyping: boolean },
  ) {
    if (client.userId) {
      this.sendTypingIndicator(data.toUserId, {
        conversationId: data.conversationId,
        isTyping: data.isTyping,
        fromUserId: client.userId,
      });
    }
  }

  // ===== CLIENT MARKING NOTIFICATIONS AS READ =====
  @SubscribeMessage('mark_read')
  handleMarkRead(
    @ConnectedSocket() client: AuthenticatedSocket,
    @MessageBody() data: { notificationId?: string; all?: boolean },
  ) {
    // This is handled via REST API, but we acknowledge receipt
    client.emit('mark_read_ack', { success: true, ...data });
  }

  // ===== PING/PONG FOR KEEPALIVE =====
  @SubscribeMessage('ping')
  handlePing(@ConnectedSocket() client: AuthenticatedSocket) {
    client.emit('pong', { timestamp: Date.now() });
  }
}
