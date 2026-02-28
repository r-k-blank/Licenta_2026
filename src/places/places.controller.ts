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
    @Query('categories') categories: string,
    @Query('sort') sort: string,
    @Query('includeFacets') includeFacets: string,
  ) {
    const categoryList = (categories || '')
      .split(',')
      .map((c) => c.trim().toLowerCase())
      .filter((c) => c.length > 0);
    const sortMode = sort === 'popular' ? 'popular' : 'nearest';
    const withFacets = includeFacets !== 'false';

    console.log(
      `📡 [Backend] SEARCH: lat=${lat}, lon=${lon}, r=${radius}, q=${q}, extended=${extended}, categories=${categoryList.join('|') || 'all'}, sort=${sortMode}, facets=${withFacets}`,
    );
    const start = Date.now();

    // Folosim căutarea extinsă pentru rezultate mai bune
    const searchFn = extended === 'true'
      ? this.placesService.searchNearbyExtended.bind(this.placesService)
      : this.placesService.searchNearby.bind(this.placesService);

    return searchFn(
      parseFloat(lat),
      parseFloat(lon),
      parseFloat(radius || '5000'),
      q || '',
      {
        categories: categoryList,
        sort: sortMode,
        includeFacets: withFacets,
      },
    ).then(res => {
      console.log(`✅ [Backend] SENT: ${res.items.length} visible (${res.total} total) in ${Date.now() - start}ms`);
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
