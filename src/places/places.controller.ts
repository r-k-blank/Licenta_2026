import { Controller, Get, Query } from '@nestjs/common';
import { PlacesService } from './places.service';

@Controller('places')
export class PlacesController {
  constructor(private readonly placesService: PlacesService) {}

  @Get('search')
  search(
    @Query('lat') lat: string,
    @Query('lon') lon: string,
    @Query('radius') radius: string,
    @Query('q') q: string,
  ) {
    console.log(`📡 [Backend] INCOMING REQUEST: lat=${lat}, lon=${lon}, r=${radius}`);
    const start = Date.now();
    
    // Apelăm service-ul cu parametrii din URL
    return this.placesService.searchNearby(
      parseFloat(lat),
      parseFloat(lon),
      parseFloat(radius || '1000'), // Default 1km
      q
    ).then(res => {
      console.log(`✅ [Backend] SENT RESPONSE: ${res.length} places in ${Date.now() - start}ms`);
      return res;
    });
  }
}
