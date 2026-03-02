import {
  Controller,
  Get,
  Post,
  Put,
  Delete,
  Body,
  Param,
  Query,
  UseGuards,
  Req,
} from '@nestjs/common';
import { AuthGuard } from '@nestjs/passport';
import { Request } from 'express';
import { CommentService } from './comment.service';
import { CreateCommentDto } from './dto/create-comment.dto';
import { UpdateCommentDto } from './dto/update-comment.dto';

@Controller('comments')
@UseGuards(AuthGuard('jwt'))
export class CommentController {
  constructor(private readonly commentService: CommentService) {}

  // ===== CREATE COMMENT =====
  @Post()
  create(@Req() req: Request, @Body() dto: CreateCommentDto) {
    const user = req.user as any;
    return this.commentService.create(user.id, dto);
  }

  // ===== GET POST COMMENTS =====
  @Get('post/:postId')
  getPostComments(
    @Req() req: Request,
    @Param('postId') postId: string,
    @Query('page') page?: string,
    @Query('limit') limit?: string,
  ) {
    const user = req.user as any;
    return this.commentService.getPostComments(
      postId,
      user.id,
      page ? parseInt(page) : 1,
      limit ? parseInt(limit) : 20,
    );
  }

  // ===== GET COMMENT REPLIES =====
  @Get(':commentId/replies')
  getCommentReplies(
    @Req() req: Request,
    @Param('commentId') commentId: string,
    @Query('page') page?: string,
    @Query('limit') limit?: string,
  ) {
    const user = req.user as any;
    return this.commentService.getCommentReplies(
      commentId,
      user.id,
      page ? parseInt(page) : 1,
      limit ? parseInt(limit) : 10,
    );
  }

  // ===== UPDATE COMMENT =====
  @Put(':commentId')
  update(
    @Req() req: Request,
    @Param('commentId') commentId: string,
    @Body() dto: UpdateCommentDto,
  ) {
    const user = req.user as any;
    return this.commentService.update(commentId, user.id, dto);
  }

  // ===== DELETE COMMENT =====
  @Delete(':commentId')
  delete(@Req() req: Request, @Param('commentId') commentId: string) {
    const user = req.user as any;
    return this.commentService.delete(commentId, user.id);
  }

  // ===== LIKE COMMENT =====
  @Post(':commentId/like')
  likeComment(@Req() req: Request, @Param('commentId') commentId: string) {
    const user = req.user as any;
    return this.commentService.likeComment(commentId, user.id);
  }

  // ===== UNLIKE COMMENT =====
  @Delete(':commentId/like')
  unlikeComment(@Req() req: Request, @Param('commentId') commentId: string) {
    const user = req.user as any;
    return this.commentService.unlikeComment(commentId, user.id);
  }
}
