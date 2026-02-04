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
    @Query('extended') extended: string,
  ) {
    console.log(`📡 [Backend] SEARCH: lat=${lat}, lon=${lon}, r=${radius}, q=${q}, extended=${extended}`);
    const start = Date.now();
    
    // Folosim căutarea extinsă pentru rezultate mai bune
    const searchFn = extended === 'true' 
      ? this.placesService.searchNearbyExtended.bind(this.placesService)
      : this.placesService.searchNearby.bind(this.placesService);
    
    return searchFn(
      parseFloat(lat),
      parseFloat(lon),
      parseFloat(radius || '5000'),
      q || ''
    ).then(res => {
      console.log(`✅ [Backend] SENT: ${res.length} places in ${Date.now() - start}ms`);
      return res;
    });
  }

  /**
   * Căutare loc după nume (geocoding)
   * GET /places/geocode?q=Parlamentul București
   */
  @Get('geocode')
  async geocode(
    @Query('q') query: string,
    @Query('limit') limit: string,
  ) {
    console.log(`🔍 [Geocode] Searching for: ${query}`);
    const results = await this.placesService.searchByName(
      query,
      parseInt(limit || '5'),
    );
    console.log(`✅ [Geocode] Found ${results.length} results`);
    return results;
  }
}
