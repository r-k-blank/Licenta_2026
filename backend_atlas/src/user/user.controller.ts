import { Controller, Get, Post, Delete, Patch, UseGuards, Req, Param, Query, Body } from '@nestjs/common';
import { AuthGuard } from '@nestjs/passport';
import { Request } from 'express';
import { UserService } from './user.service';

@Controller('users')
@UseGuards(AuthGuard('jwt'))
export class UserController {
  constructor(private readonly userService: UserService) {}

  // ===== GET CURRENT USER =====
  @Get('me')
  getMe(@Req() req: Request) {
    const user = req.user as any;
    return this.userService.getMyProfile(user.id);
  }

  // ===== GET MY FOLLOWERS =====
  @Get('followers')
  getMyFollowers(@Req() req: Request) {
    const user = req.user as any;
    return this.userService.getFollowers(user.id, user.id);
  }

  // ===== GET MY FOLLOWING =====
  @Get('following')
  getMyFollowing(@Req() req: Request) {
    const user = req.user as any;
    return this.userService.getFollowing(user.id, user.id);
  }

  // ===== UPDATE PROFILE =====
  @Patch('me')
  updateProfile(
    @Req() req: Request,
    @Body() body: { username?: string; bio?: string; avatar?: string; isPrivate?: boolean }
  ) {
    const user = req.user as any;
    return this.userService.updateProfile(user.id, body);
  }

  // ===== DELETE ACCOUNT =====
  @Delete('me')
  deleteAccount(
    @Req() req: Request,
    @Body() body: { password: string }
  ) {
    const user = req.user as any;
    return this.userService.deleteAccount(user.id, body.password);
  }

  // ===== SEARCH USERS =====
  @Get('search')
  searchUsers(
    @Req() req: Request,
    @Query('q') query: string,
    @Query('limit') limit?: string
  ) {
    const user = req.user as any;
    return this.userService.searchUsers(query || '', user.id, limit ? parseInt(limit) : 20);
  }

  // ===== GET USER BY ID =====
  @Get(':userId')
  getUserById(@Req() req: Request, @Param('userId') userId: string) {
    const currentUser = req.user as any;
    return this.userService.getUserById(userId, currentUser.id);
  }

  // ===== GET FOLLOWERS =====
  @Get(':userId/followers')
  getFollowers(@Req() req: Request, @Param('userId') userId: string) {
    const currentUser = req.user as any;
    return this.userService.getFollowers(userId, currentUser.id);
  }

  // ===== GET FOLLOWING =====
  @Get(':userId/following')
  getFollowing(@Req() req: Request, @Param('userId') userId: string) {
    const currentUser = req.user as any;
    return this.userService.getFollowing(userId, currentUser.id);
  }

  // ===== FOLLOW USER =====
  @Post(':userId/follow')
  followUser(@Req() req: Request, @Param('userId') targetUserId: string) {
    const currentUser = req.user as any;
    return this.userService.followUser(currentUser.id, targetUserId);
  }

  // ===== UNFOLLOW USER =====
  @Delete(':userId/follow')
  unfollowUser(@Req() req: Request, @Param('userId') targetUserId: string) {
    const currentUser = req.user as any;
    return this.userService.unfollowUser(currentUser.id, targetUserId);
  }

  // ===== BLOCK USER =====
  @Post(':userId/block')
  blockUser(@Req() req: Request, @Param('userId') targetUserId: string) {
    const currentUser = req.user as any;
    return this.userService.blockUser(currentUser.id, targetUserId);
  }

  // ===== UNBLOCK USER =====
  @Delete(':userId/block')
  unblockUser(@Req() req: Request, @Param('userId') targetUserId: string) {
    const currentUser = req.user as any;
    return this.userService.unblockUser(currentUser.id, targetUserId);
  }

  // ===== GET BLOCKED USERS =====
  @Get('me/blocked')
  getBlockedUsers(@Req() req: Request) {
    const currentUser = req.user as any;
    return this.userService.getBlockedUsers(currentUser.id);
  }

  // ===== CHECK IF FOLLOWING =====
  @Get(':userId/is-following')
  isFollowing(@Req() req: Request, @Param('userId') targetUserId: string) {
    const currentUser = req.user as any;
    return this.userService.isFollowing(currentUser.id, targetUserId);
  }

  // ===== PENDING FOLLOW REQUESTS =====
  @Get('me/requests')
  getPendingRequests(@Req() req: Request) {
    const user = req.user as any;
    return this.userService.getPendingRequests(user.id);
  }

  // ===== ACCEPT FOLLOW REQUEST =====
  @Post('me/requests/:requesterId/accept')
  acceptRequest(@Req() req: Request, @Param('requesterId') requesterId: string) {
    const user = req.user as any;
    return this.userService.acceptFollowRequest(user.id, requesterId);
  }

  // ===== REJECT FOLLOW REQUEST =====
  @Delete('me/requests/:requesterId')
  rejectRequest(@Req() req: Request, @Param('requesterId') requesterId: string) {
    const user = req.user as any;
    return this.userService.rejectFollowRequest(user.id, requesterId);
  }
}
