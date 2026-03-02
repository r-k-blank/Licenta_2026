import { Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';

export interface NtfyMessage {
  topic: string;
  title: string;
  message: string;
  priority?: number; // 1-5, default 3
  tags?: string[];
  click?: string; // URL to open on click
  actions?: NtfyAction[];
  data?: Record<string, string>;
}

export interface NtfyAction {
  action: 'view' | 'http' | 'broadcast';
  label: string;
  url?: string;
  clear?: boolean;
}

@Injectable()
export class NtfyService {
  private readonly ntfyUrl: string;

  constructor(private configService: ConfigService) {
    // URL-ul serverului ntfy (Docker local)
    this.ntfyUrl = this.configService.get('NTFY_URL') || 'http://atlas_push:80';
  }

  /**
   * Generează topic unic pentru un user
   * Topic-ul e folosit pentru a subscrie la notificări
   */
  getUserTopic(userId: string): string {
    // Folosim un prefix + userId pentru unicitate
    return `atlas_user_${userId.replace(/-/g, '')}`;
  }

  /**
   * Trimite notificare push via ntfy
   */
  async sendNotification(message: NtfyMessage): Promise<boolean> {
    try {
      // Construim mesajul cu extras encoded la final
      let messageBody = message.message;
      if (message.data && Object.keys(message.data).length > 0) {
        // Adăugăm extras ca JSON la final, delimitat cu |||
        messageBody = `${message.message}|||${JSON.stringify(message.data)}`;
      }

      const payload: Record<string, any> = {
        topic: message.topic,
        title: message.title,
        message: messageBody,
        priority: message.priority || 3,
      };

      // Adaugă tags dacă există
      if (message.tags && message.tags.length > 0) {
        payload.tags = message.tags;
      }

      // Adaugă click URL dacă există
      if (message.click) {
        payload.click = message.click;
      }

      // Adaugă actions dacă există
      if (message.actions) {
        payload.actions = message.actions;
      }

      const response = await fetch(`${this.ntfyUrl}`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
        },
        body: JSON.stringify(payload),
      });

      if (response.ok) {
        console.log(`📲 [ntfy] Sent to ${message.topic}: ${message.title}`);
        return true;
      } else {
        const errorText = await response.text();
        console.error(`❌ [ntfy] Failed: ${response.status} ${response.statusText} - ${errorText}`);
        return false;
      }
    } catch (error) {
      console.error('❌ [ntfy] Error sending notification:', error);
      return false;
    }
  }

  /**
   * Trimite notificare de like
   */
  async sendLikeNotification(userId: string, fromName: string, postId: string): Promise<boolean> {
    return this.sendNotification({
      topic: this.getUserTopic(userId),
      title: '❤️ New Like',
      message: `${fromName} liked your post`,
      priority: 3,
      tags: ['heart'],
      data: {
        type: 'like',
        postId,
      },
    });
  }

  /**
   * Trimite notificare de comentariu
   */
  async sendCommentNotification(
    userId: string,
    fromName: string,
    postId: string,
    commentPreview: string,
  ): Promise<boolean> {
    return this.sendNotification({
      topic: this.getUserTopic(userId),
      title: '💬 New Comment',
      message: `${fromName}: ${commentPreview}`,
      priority: 3,
      tags: ['speech_balloon'],
      data: {
        type: 'comment',
        postId,
      },
    });
  }

  /**
   * Trimite notificare de follow
   */
  async sendFollowNotification(
    userId: string,
    fromName: string,
    fromId: string,
    isRequest: boolean = false,
  ): Promise<boolean> {
    return this.sendNotification({
      topic: this.getUserTopic(userId),
      title: isRequest ? '👤 Follow Request' : '👤 New Follower',
      message: isRequest
        ? `${fromName} wants to follow you`
        : `${fromName} started following you`,
      priority: 3,
      tags: ['bust_in_silhouette'],
      data: {
        type: isRequest ? 'follow_request' : 'new_follower',
        fromId,
      },
    });
  }

  /**
   * Trimite notificare de mesaj nou
   */
  async sendMessageNotification(
    userId: string,
    fromName: string,
    conversationId: string,
    messagePreview: string,
  ): Promise<boolean> {
    return this.sendNotification({
      topic: this.getUserTopic(userId),
      title: `💬 ${fromName}`,
      message: messagePreview,
      priority: 4, // Mesajele au prioritate mai mare
      tags: ['envelope'],
      data: {
        type: 'new_message',
        conversationId,
      },
    });
  }

  /**
   * Trimite notificare generică
   */
  async sendGenericNotification(
    userId: string,
    title: string,
    message: string,
    data?: Record<string, string>,
  ): Promise<boolean> {
    return this.sendNotification({
      topic: this.getUserTopic(userId),
      title,
      message,
      priority: 3,
      data,
    });
  }
}
