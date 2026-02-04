import { Body, Controller, Post, Get, Delete, Param, UseGuards, Req } from '@nestjs/common';
import { AuthGuard } from '@nestjs/passport';
import { Request } from 'express';
import { AiService } from './ai.service';
import { ChatMessageDto, GenerateItineraryDto } from './dto/chat.dto';

@Controller('ai')
export class AiController {
  constructor(private aiService: AiService) {}

  /**
   * Health check - verifică dacă AI-ul e disponibil
   */
  @Get('health')
  async checkHealth() {
    return this.aiService.checkHealth();
  }

  /**
   * Chat conversațional cu AI (fără persistență - pentru compatibilitate)
   */
  @UseGuards(AuthGuard('jwt'))
  @Post('chat')
  async chat(@Req() req: Request, @Body() dto: ChatMessageDto) {
    const user = req.user as any;
    console.log(`🤖 [AI] Chat request from user ${user.id}: ${dto.message.substring(0, 50)}...`);
    
    const response = await this.aiService.chat(
      dto.message,
      dto.conversationHistory?.map(m => ({
        role: m.role as 'user' | 'assistant',
        content: m.content,
      })) || [],
    );

    return {
      message: response,
      timestamp: new Date().toISOString(),
    };
  }

  /**
   * Generare itinerariu rapid
   */
  @UseGuards(AuthGuard('jwt'))
  @Post('generate-itinerary')
  async generateItinerary(@Req() req: Request, @Body() dto: GenerateItineraryDto) {
    const user = req.user as any;
    console.log(`🤖 [AI] Generate itinerary for user ${user.id}: ${dto.destination}, ${dto.days} days`);
    
    const itinerary = await this.aiService.generateItinerary({
      destination: dto.destination,
      days: dto.days,
      interests: dto.interests,
      budget: dto.budget,
      travelStyle: dto.travelStyle,
    });

    return {
      itinerary,
      destination: dto.destination,
      days: dto.days,
      timestamp: new Date().toISOString(),
    };
  }

  // ========== CONVERSATION ENDPOINTS ==========

  /**
   * Creează o conversație nouă
   */
  @UseGuards(AuthGuard('jwt'))
  @Post('conversations')
  async createConversation(@Req() req: Request, @Body() body: { title?: string }) {
    const user = req.user as any;
    console.log(`🤖 [AI] Creating new conversation for user ${user.id}`);
    return this.aiService.createConversation(user.id, body.title);
  }

  /**
   * Obține toate conversațiile userului
   */
  @UseGuards(AuthGuard('jwt'))
  @Get('conversations')
  async getConversations(@Req() req: Request) {
    const user = req.user as any;
    return this.aiService.getConversations(user.id);
  }

  /**
   * Obține o conversație specifică cu mesaje
   */
  @UseGuards(AuthGuard('jwt'))
  @Get('conversations/:id')
  async getConversation(@Req() req: Request, @Param('id') conversationId: string) {
    const user = req.user as any;
    return this.aiService.getConversation(conversationId, user.id);
  }

  /**
   * Trimite mesaj într-o conversație existentă
   */
  @UseGuards(AuthGuard('jwt'))
  @Post('conversations/:id/messages')
  async sendMessage(
    @Req() req: Request,
    @Param('id') conversationId: string,
    @Body() body: { message: string },
  ) {
    const user = req.user as any;
    console.log(`🤖 [AI] Message in conversation ${conversationId}: ${body.message.substring(0, 50)}...`);
    return this.aiService.sendMessageToConversation(conversationId, user.id, body.message);
  }

  /**
   * Șterge o conversație
   */
  @UseGuards(AuthGuard('jwt'))
  @Delete('conversations/:id')
  async deleteConversation(@Req() req: Request, @Param('id') conversationId: string) {
    const user = req.user as any;
    return this.aiService.deleteConversation(conversationId, user.id);
  }

  /**
   * Creează un trip din conversația AI
   */
  @UseGuards(AuthGuard('jwt'))
  @Post('conversations/:id/create-trip')
  async createTripFromConversation(
    @Req() req: Request,
    @Param('id') conversationId: string,
    @Body() body: { title: string; startDate: string; budget?: number },
  ) {
    const user = req.user as any;
    console.log(`🤖 [AI] Creating trip from conversation ${conversationId}`);
    
    return this.aiService.createTripFromConversation(conversationId, user.id, {
      title: body.title,
      startDate: new Date(body.startDate),
      budget: body.budget,
    });
  }
}
