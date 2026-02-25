import { Controller, Get, Post, Body, Patch, Delete, Param, UseGuards, Req, Query } from '@nestjs/common';
import { PostService } from './post.service';
import { CreatePostDto } from './dto/create-post.dto';
import { AuthGuard } from '@nestjs/passport';
import { Request } from 'express';

@UseGuards(AuthGuard('jwt'))
@Controller('posts')
export class PostController {
  constructor(private readonly postService: PostService) {}

  // ===== CREATE POST =====
  @Post()
  create(@Req() req: Request, @Body() createPostDto: CreatePostDto) {
    const userId = (req.user as any).id;
    return this.postService.create(userId, createPostDto);
  }

  // ===== GET COMMUNITY FEED =====
  @Get('feed')
  getCommunityFeed(
    @Req() req: Request,
    @Query('cursor') cursor?: string,
    @Query('limit') limit?: string,
  ) {
    const userId = (req.user as any).id;
    return this.postService.getCommunityFeed(
      userId,
      cursor,
      limit ? parseInt(limit, 10) : undefined,
    );
  }

  // ===== GET TRENDING FEED =====
  @Get('trending')
  getTrendingFeed(
    @Req() req: Request,
    @Query('cursor') cursor?: string,
    @Query('limit') limit?: string,
  ) {
    const userId = (req.user as any).id;
    return this.postService.getTrendingFeed(
      userId,
      cursor,
      limit ? parseInt(limit, 10) : undefined,
    );
  }

  // ===== GET SAVED POSTS =====
  @Get('saved')
  getSavedPosts(@Req() req: Request) {
    const userId = (req.user as any).id;
    return this.postService.getSavedPosts(userId);
  }

  // ===== GET POSTS BY HASHTAG =====
  @Get('hashtag/:tag')
  getPostsByHashtag(
    @Req() req: Request,
    @Param('tag') tag: string,
    @Query('cursor') cursor?: string,
    @Query('limit') limit?: string,
  ) {
    const userId = (req.user as any).id;
    return this.postService.getPostsByHashtag(
      userId,
      tag,
      cursor,
      limit ? parseInt(limit, 10) : undefined,
    );
  }

  // ===== GET USER POSTS =====
  @Get('user/:userId')
  getUserPosts(@Req() req: Request, @Param('userId') targetUserId: string) {
    const requesterId = (req.user as any).id;
    return this.postService.getUserPosts(targetUserId, requesterId);
  }

  // ===== GET MY POSTS =====
  @Get('me')
  getMyPosts(@Req() req: Request) {
    const userId = (req.user as any).id;
    return this.postService.getUserPosts(userId, userId);
  }

  // ===== GET SINGLE POST =====
  @Get(':id')
  findOne(@Req() req: Request, @Param('id') id: string) {
    const userId = (req.user as any).id;
    return this.postService.findOne(id, userId);
  }

  // ===== LIKE POST =====
  @Post(':id/like')
  likePost(@Req() req: Request, @Param('id') postId: string) {
    const userId = (req.user as any).id;
    return this.postService.likePost(postId, userId);
  }

  // ===== UNLIKE POST =====
  @Delete(':id/like')
  unlikePost(@Req() req: Request, @Param('id') postId: string) {
    const userId = (req.user as any).id;
    return this.postService.unlikePost(postId, userId);
  }

  // ===== UPDATE POST =====
  @Patch(':id')
  update(@Req() req: Request, @Param('id') id: string, @Body() updatePostDto: Partial<CreatePostDto>) {
    const userId = (req.user as any).id;
    return this.postService.update(id, userId, updatePostDto);
  }

  // ===== SAVE POST =====
  @Post(':id/save')
  savePost(@Req() req: Request, @Param('id') postId: string) {
    const userId = (req.user as any).id;
    return this.postService.savePost(postId, userId);
  }

  // ===== UNSAVE POST =====
  @Delete(':id/save')
  unsavePost(@Req() req: Request, @Param('id') postId: string) {
    const userId = (req.user as any).id;
    return this.postService.unsavePost(postId, userId);
  }

  // ===== REPORT POST =====
  @Post(':id/report')
  reportPost(
    @Req() req: Request,
    @Param('id') postId: string,
    @Body() body: { reason: string; details?: string },
  ) {
    const userId = (req.user as any).id;
    return this.postService.reportPost(postId, userId, body);
  }

  // ===== DELETE POST =====
  @Delete(':id')
  remove(@Req() req: Request, @Param('id') id: string) {
    const userId = (req.user as any).id;
    return this.postService.remove(id, userId);
  }
}
