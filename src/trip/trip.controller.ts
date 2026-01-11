import { Controller, Get, Post, Patch, Delete, UseGuards, Req, Param, Body } from '@nestjs/common';
import { AuthGuard } from '@nestjs/passport';
import { Request } from 'express';
import { TripService } from './trip.service';

@Controller('trips')
@UseGuards(AuthGuard('jwt'))
export class TripController {
  constructor(private readonly tripService: TripService) {}

  // ===== TRIPS =====

  @Get()
  getTrips(@Req() req: Request) {
    const user = req.user as any;
    return this.tripService.getTrips(user.id);
  }

  @Get(':tripId')
  getTrip(@Req() req: Request, @Param('tripId') tripId: string) {
    const user = req.user as any;
    return this.tripService.getTrip(tripId, user.id);
  }

  @Post()
  createTrip(
    @Req() req: Request,
    @Body() body: { title: string; startDate: string; budget?: number; imageUrl?: string }
  ) {
    const user = req.user as any;
    return this.tripService.createTrip(user.id, {
      title: body.title,
      startDate: new Date(body.startDate),
      budget: body.budget,
      imageUrl: body.imageUrl,
    });
  }

  @Patch(':tripId')
  updateTrip(
    @Req() req: Request,
    @Param('tripId') tripId: string,
    @Body() body: { title?: string; startDate?: string; budget?: number; imageUrl?: string }
  ) {
    const user = req.user as any;
    return this.tripService.updateTrip(tripId, user.id, {
      title: body.title,
      startDate: body.startDate ? new Date(body.startDate) : undefined,
      budget: body.budget,
      imageUrl: body.imageUrl,
    });
  }

  @Delete(':tripId')
  deleteTrip(@Req() req: Request, @Param('tripId') tripId: string) {
    const user = req.user as any;
    return this.tripService.deleteTrip(tripId, user.id);
  }

  // ===== ACTIVITIES =====

  @Get(':tripId/activities')
  getActivities(@Req() req: Request, @Param('tripId') tripId: string) {
    const user = req.user as any;
    return this.tripService.getActivities(tripId, user.id);
  }

  @Post(':tripId/activities')
  addActivity(
    @Req() req: Request,
    @Param('tripId') tripId: string,
    @Body() body: {
      title: string;
      description?: string;
      time: string;
      type?: string;
      latitude?: number;
      longitude?: number;
      imageUrl?: string;
    }
  ) {
    const user = req.user as any;
    return this.tripService.addActivity(tripId, user.id, {
      title: body.title,
      description: body.description,
      time: new Date(body.time),
      type: body.type,
      latitude: body.latitude,
      longitude: body.longitude,
      imageUrl: body.imageUrl,
    });
  }

  @Patch('activities/:activityId')
  updateActivity(
    @Req() req: Request,
    @Param('activityId') activityId: string,
    @Body() body: {
      title?: string;
      description?: string;
      time?: string;
      latitude?: number;
      longitude?: number;
      imageUrl?: string;
    }
  ) {
    const user = req.user as any;
    return this.tripService.updateActivity(activityId, user.id, {
      title: body.title,
      description: body.description,
      time: body.time ? new Date(body.time) : undefined,
      latitude: body.latitude,
      longitude: body.longitude,
      imageUrl: body.imageUrl,
    });
  }

  @Delete('activities/:activityId')
  deleteActivity(@Req() req: Request, @Param('activityId') activityId: string) {
    const user = req.user as any;
    return this.tripService.deleteActivity(activityId, user.id);
  }

  // ===== WISHLIST =====

  @Get('wishlist/items')
  getWishlist(@Req() req: Request) {
    const user = req.user as any;
    return this.tripService.getWishlist(user.id);
  }

  @Post('wishlist/items')
  addToWishlist(
    @Req() req: Request,
    @Body() body: {
      title: string;
      description?: string;
      latitude?: number;
      longitude?: number;
      imageUrl?: string;
    }
  ) {
    const user = req.user as any;
    return this.tripService.addToWishlist(user.id, body);
  }

  @Delete('wishlist/items/:title')
  removeFromWishlist(@Req() req: Request, @Param('title') title: string) {
    const user = req.user as any;
    return this.tripService.removeFromWishlist(user.id, decodeURIComponent(title));
  }

  @Get('wishlist/check/:title')
  isInWishlist(@Req() req: Request, @Param('title') title: string) {
    const user = req.user as any;
    return this.tripService.isInWishlist(user.id, decodeURIComponent(title));
  }
}
