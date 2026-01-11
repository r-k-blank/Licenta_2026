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
  getCommunityFeed(@Req() req: Request) {
    const userId = (req.user as any).id;
    return this.postService.getCommunityFeed(userId);
  }

  // ===== GET TRENDING FEED =====
  @Get('trending')
  getTrendingFeed(@Req() req: Request) {
    const userId = (req.user as any).id;
    return this.postService.getTrendingFeed(userId);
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

  // ===== DELETE POST =====
  @Delete(':id')
  remove(@Req() req: Request, @Param('id') id: string) {
    const userId = (req.user as any).id;
    return this.postService.remove(id, userId);
  }
}