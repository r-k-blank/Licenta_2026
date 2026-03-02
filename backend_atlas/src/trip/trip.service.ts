import { Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';

@Injectable()
export class TripService {
  constructor(private prisma: PrismaService) {}

  // ===== GET ALL TRIPS =====
  async getTrips(userId: string) {
    return this.prisma.trip.findMany({
      where: { userId },
      include: {
        _count: { select: { activities: true } },
      },
      orderBy: { startDate: 'asc' },
    });
  }

  // ===== GET SINGLE TRIP =====
  async getTrip(tripId: string, userId: string) {
    const trip = await this.prisma.trip.findFirst({
      where: { id: tripId, userId },
      include: {
        activities: { orderBy: { time: 'asc' } },
      },
    });

    if (!trip) throw new NotFoundException('Trip not found');
    return trip;
  }

  // ===== CREATE TRIP =====
  async createTrip(userId: string, data: { title: string; startDate: Date; budget?: number; imageUrl?: string }) {
    const randomImage = data.imageUrl || `https://picsum.photos/seed/${Date.now()}/500/300`;
    
    return this.prisma.trip.create({
      data: {
        title: data.title,
        startDate: data.startDate,
        budget: data.budget || 0,
        imageUrl: randomImage,
        userId,
      },
    });
  }

  // ===== UPDATE TRIP =====
  async updateTrip(tripId: string, userId: string, data: { title?: string; startDate?: Date; budget?: number; imageUrl?: string }) {
    const trip = await this.prisma.trip.findFirst({
      where: { id: tripId, userId },
    });

    if (!trip) throw new NotFoundException('Trip not found');

    return this.prisma.trip.update({
      where: { id: tripId },
      data,
    });
  }

  // ===== DELETE TRIP =====
  async deleteTrip(tripId: string, userId: string) {
    const trip = await this.prisma.trip.findFirst({
      where: { id: tripId, userId },
    });

    if (!trip) throw new NotFoundException('Trip not found');

    await this.prisma.trip.delete({ where: { id: tripId } });
    return { success: true };
  }

  // ===== GET ACTIVITIES =====
  async getActivities(tripId: string, userId: string) {
    // Verify trip belongs to user
    const trip = await this.prisma.trip.findFirst({
      where: { id: tripId, userId },
    });

    if (!trip) throw new NotFoundException('Trip not found');

    return this.prisma.activity.findMany({
      where: { tripId },
      orderBy: { time: 'asc' },
    });
  }

  // ===== ADD ACTIVITY =====
  async addActivity(tripId: string, userId: string, data: {
    title: string;
    description?: string;
    time: Date;
    type?: string;
    latitude?: number;
    longitude?: number;
    imageUrl?: string;
  }) {
    // Verify trip belongs to user
    const trip = await this.prisma.trip.findFirst({
      where: { id: tripId, userId },
    });

    if (!trip) throw new NotFoundException('Trip not found');

    return this.prisma.activity.create({
      data: {
        title: data.title,
        description: data.description,
        time: data.time,
        type: data.type || 'other',
        latitude: data.latitude || 0,
        longitude: data.longitude || 0,
        imageUrl: data.imageUrl,
        tripId,
      },
    });
  }

  // ===== UPDATE ACTIVITY =====
  async updateActivity(activityId: string, userId: string, data: {
    title?: string;
    description?: string;
    time?: Date;
    latitude?: number;
    longitude?: number;
    imageUrl?: string;
  }) {
    const activity = await this.prisma.activity.findFirst({
      where: { id: activityId },
      include: { trip: true },
    });

    if (!activity || activity.trip.userId !== userId) {
      throw new NotFoundException('Activity not found');
    }

    return this.prisma.activity.update({
      where: { id: activityId },
      data,
    });
  }

  // ===== DELETE ACTIVITY =====
  async deleteActivity(activityId: string, userId: string) {
    const activity = await this.prisma.activity.findFirst({
      where: { id: activityId },
      include: { trip: true },
    });

    if (!activity || activity.trip.userId !== userId) {
      throw new NotFoundException('Activity not found');
    }

    await this.prisma.activity.delete({ where: { id: activityId } });
    return { success: true };
  }

  // ===== WISHLIST =====
  async getWishlist(userId: string) {
    return this.prisma.wishlistItem.findMany({
      where: { userId },
      orderBy: { createdAt: 'desc' },
    });
  }

  async addToWishlist(userId: string, data: {
    title: string;
    description?: string;
    type?: string;
    latitude?: number;
    longitude?: number;
    imageUrl?: string;
  }) {
    return this.prisma.wishlistItem.upsert({
      where: {
        userId_title: { userId, title: data.title },
      },
      create: {
        title: data.title,
        description: data.description,
        type: data.type || 'other',
        latitude: data.latitude || 0,
        longitude: data.longitude || 0,
        imageUrl: data.imageUrl,
        userId,
      },
      update: {}, // Nu actualizăm nimic dacă există deja
    });
  }

  async removeFromWishlist(userId: string, title: string) {
    await this.prisma.wishlistItem.deleteMany({
      where: { userId, title },
    });
    return { success: true };
  }

  async isInWishlist(userId: string, title: string) {
    const item = await this.prisma.wishlistItem.findUnique({
      where: {
        userId_title: { userId, title },
      },
    });
    return { inWishlist: item !== null };
  }
}
