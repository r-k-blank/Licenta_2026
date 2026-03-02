import { Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { CreatePlaceDto } from './dto/create-place.dto';
import { UpdatePlaceDto } from './dto/update-place.dto';

type PlaceSort = 'nearest' | 'popular';

const POI_CATEGORIES = [
  'food',
  'culture',
  'nature',
  'shopping',
  'stay',
  'transport',
  'health',
  'other',
] as const;

type PoiCategory = (typeof POI_CATEGORIES)[number];

type PlaceSearchOptions = {
  categories?: string[];
  sort?: PlaceSort;
  includeFacets?: boolean;
  limit?: number;
};

type BasePlaceSearchRow = {
  id: string;
  name: string;
  type: string;
  latitude: number;
  longitude: number;
  distance_meters: number;
};

type PlaceSearchRow = BasePlaceSearchRow & {
  category: PoiCategory;
  popularity_score: number;
};

type PlaceSearchResponse = {
  items: PlaceSearchRow[];
  facets: Record<PoiCategory, number>;
  total: number;
};

@Injectable()
export class PlacesService {
  constructor(private prisma: PrismaService) {}

  // Funcția de căutare spațială (puncte OSM)
  async searchNearby(
    lat: number,
    lon: number,
    radius: number = 1000,
    query: string = '',
    options: PlaceSearchOptions = {},
  ): Promise<PlaceSearchResponse> {
    const latitude = Number(lat);
    const longitude = Number(lon);
    const rad = Number(radius);
    const searchTerm = query ? `%${query}%` : '%';
    const sqlLimit = this.getSqlFetchLimit(options);

    try {
      const pointResults = await this.queryPointPlaces(
        latitude,
        longitude,
        rad,
        searchTerm,
        sqlLimit,
      );
      return this.finalizeSearchResults(pointResults, options);
    } catch (error) {
      console.error('Eroare la SQL PostGIS:', error);
      return this.emptySearchResponse();
    }
  }

  // Căutare extinsă: puncte + poligoane
  async searchNearbyExtended(
    lat: number,
    lon: number,
    radius: number = 1000,
    query: string = '',
    options: PlaceSearchOptions = {},
  ): Promise<PlaceSearchResponse> {
    const latitude = Number(lat);
    const longitude = Number(lon);
    const rad = Number(radius);
    const searchTerm = query ? `%${query}%` : '%';
    const sqlLimit = this.getSqlFetchLimit(options);

    try {
      const [pointResults, polygonResults] = await Promise.all([
        this.queryPointPlaces(latitude, longitude, rad, searchTerm, sqlLimit),
        this.queryPolygonPlaces(latitude, longitude, rad, searchTerm, sqlLimit),
      ]);

      return this.finalizeSearchResults(
        [...pointResults, ...polygonResults],
        options,
      );
    } catch (error) {
      console.error('Eroare la căutare extinsă:', error);
      return this.emptySearchResponse();
    }
  }

  private async queryPointPlaces(
    latitude: number,
    longitude: number,
    radius: number,
    searchTerm: string,
    limit: number,
  ): Promise<BasePlaceSearchRow[]> {
    const results = await this.prisma.$queryRaw`
      SELECT
        osm_id::text as id,
        name,
        COALESCE(amenity, tourism, leisure, historic, shop, 'place') as type,
        ST_Y(ST_Transform(way, 4326)) as latitude,
        ST_X(ST_Transform(way, 4326)) as longitude,
        ST_DistanceSphere(
          ST_Transform(way, 4326),
          ST_SetSRID(ST_MakePoint(${longitude}, ${latitude}), 4326)
        ) as distance_meters
      FROM planet_osm_point
      WHERE
        name IS NOT NULL
        AND name != ''
        AND (
          name ILIKE ${searchTerm}
          OR amenity ILIKE ${searchTerm}
          OR tourism ILIKE ${searchTerm}
          OR leisure ILIKE ${searchTerm}
          OR historic ILIKE ${searchTerm}
          OR shop ILIKE ${searchTerm}
        )
        AND ST_DWithin(
          way,
          ST_Transform(ST_SetSRID(ST_MakePoint(${longitude}, ${latitude}), 4326), 3857),
          ${radius}
        )
      ORDER BY distance_meters ASC
      LIMIT ${limit};
    `;

    return this.normalizeRows(results as any[]);
  }

  private async queryPolygonPlaces(
    latitude: number,
    longitude: number,
    radius: number,
    searchTerm: string,
    limit: number,
  ): Promise<BasePlaceSearchRow[]> {
    const results = await this.prisma.$queryRaw`
      SELECT
        osm_id::text as id,
        name,
        COALESCE(amenity, tourism, leisure, historic, shop, landuse, building, 'area') as type,
        ST_Y(ST_Centroid(ST_Transform(way, 4326))) as latitude,
        ST_X(ST_Centroid(ST_Transform(way, 4326))) as longitude,
        ST_DistanceSphere(
          ST_Centroid(ST_Transform(way, 4326)),
          ST_SetSRID(ST_MakePoint(${longitude}, ${latitude}), 4326)
        ) as distance_meters
      FROM planet_osm_polygon
      WHERE
        name IS NOT NULL
        AND name != ''
        AND (
          name ILIKE ${searchTerm}
          OR amenity ILIKE ${searchTerm}
          OR tourism ILIKE ${searchTerm}
          OR leisure ILIKE ${searchTerm}
          OR historic ILIKE ${searchTerm}
          OR shop ILIKE ${searchTerm}
          OR landuse ILIKE ${searchTerm}
          OR building ILIKE ${searchTerm}
        )
        AND ST_DWithin(
          way,
          ST_Transform(ST_SetSRID(ST_MakePoint(${longitude}, ${latitude}), 4326), 3857),
          ${radius}
        )
      ORDER BY distance_meters ASC
      LIMIT ${limit};
    `;

    return this.normalizeRows(results as any[]);
  }

  private normalizeRows(rows: any[]): BasePlaceSearchRow[] {
    const parsed = JSON.parse(
      JSON.stringify(rows, (_key, value) =>
        typeof value === 'bigint' ? value.toString() : value,
      ),
    ) as any[];

    return parsed
      .map((row) => ({
        id: String(row.id ?? ''),
        name: String(row.name ?? '').trim(),
        type: String(row.type ?? 'place').trim(),
        latitude: this.parseNumber(row.latitude),
        longitude: this.parseNumber(row.longitude),
        distance_meters: this.parseNumber(row.distance_meters),
      }))
      .filter((row) => row.name.length > 0);
  }

  private finalizeSearchResults(
    rawRows: BasePlaceSearchRow[],
    options: PlaceSearchOptions,
  ): PlaceSearchResponse {
    const deduped = this.dedupeRows(rawRows);
    const enriched = deduped.map((row) => {
      const category = this.mapTypeToCategory(row.type);
      return {
        ...row,
        category,
        popularity_score: this.computePopularityScore(row.type, category, row.distance_meters),
      };
    });

    const facets =
      options.includeFacets === false
        ? this.createEmptyFacets()
        : this.buildFacets(enriched);

    const filteredByCategory = this.filterByCategories(
      enriched,
      options.categories ?? [],
    );
    const sorted = this.sortRows(filteredByCategory, options.sort ?? 'nearest');
    const limit = this.normalizeResponseLimit(options.limit);

    return {
      items: sorted.slice(0, limit),
      facets,
      total: filteredByCategory.length,
    };
  }

  private dedupeRows(rows: BasePlaceSearchRow[]): BasePlaceSearchRow[] {
    const seen = new Set<string>();
    const deduped: BasePlaceSearchRow[] = [];

    for (const row of rows) {
      const key = `${row.name.toLowerCase()}|${row.latitude.toFixed(5)}|${row.longitude.toFixed(5)}`;
      if (seen.has(key)) continue;
      seen.add(key);
      deduped.push(row);
    }

    return deduped;
  }

  private filterByCategories(
    rows: PlaceSearchRow[],
    categories: string[],
  ): PlaceSearchRow[] {
    const normalized = this.normalizeCategories(categories);
    if (normalized.size == 0) return rows;
    return rows.filter((row) => normalized.has(row.category));
  }

  private sortRows(rows: PlaceSearchRow[], sort: PlaceSort): PlaceSearchRow[] {
    if (sort === 'popular') {
      return [...rows].sort((a, b) => {
        if (b.popularity_score != a.popularity_score) {
          return b.popularity_score - a.popularity_score;
        }
        return a.distance_meters - b.distance_meters;
      });
    }

    return [...rows].sort((a, b) => {
      if (a.distance_meters != b.distance_meters) {
        return a.distance_meters - b.distance_meters;
      }
      return b.popularity_score - a.popularity_score;
    });
  }

  private normalizeCategories(categories: string[]): Set<PoiCategory> {
    const validCategories = new Set<PoiCategory>(POI_CATEGORIES);
    const normalized = new Set<PoiCategory>();

    for (const category of categories) {
      const value = category.trim().toLowerCase() as PoiCategory;
      if (validCategories.has(value)) {
        normalized.add(value);
      }
    }

    return normalized;
  }

  private createEmptyFacets(): Record<PoiCategory, number> {
    return {
      food: 0,
      culture: 0,
      nature: 0,
      shopping: 0,
      stay: 0,
      transport: 0,
      health: 0,
      other: 0,
    };
  }

  private buildFacets(rows: PlaceSearchRow[]): Record<PoiCategory, number> {
    const facets = this.createEmptyFacets();
    for (const row of rows) {
      facets[row.category] = (facets[row.category] || 0) + 1;
    }
    return facets;
  }

  private mapTypeToCategory(rawType: string): PoiCategory {
    const type = (rawType || '').toLowerCase();

    if (
      type.includes('restaurant') ||
      type.includes('cafe') ||
      type.includes('bar') ||
      type.includes('pub') ||
      type.includes('fast_food') ||
      type.includes('food')
    ) {
      return 'food';
    }

    if (
      type.includes('museum') ||
      type.includes('gallery') ||
      type.includes('attraction') ||
      type.includes('historic') ||
      type.includes('monument') ||
      type.includes('castle') ||
      type.includes('memorial') ||
      type.includes('theatre')
    ) {
      return 'culture';
    }

    if (
      type.includes('park') ||
      type.includes('garden') ||
      type.includes('forest') ||
      type.includes('nature') ||
      type.includes('beach') ||
      type.includes('zoo')
    ) {
      return 'nature';
    }

    if (
      type.includes('shop') ||
      type.includes('mall') ||
      type.includes('market') ||
      type.includes('supermarket')
    ) {
      return 'shopping';
    }

    if (
      type.includes('hotel') ||
      type.includes('hostel') ||
      type.includes('guest_house') ||
      type.includes('motel') ||
      type.includes('resort') ||
      type.includes('apartments')
    ) {
      return 'stay';
    }

    if (
      type.includes('bus') ||
      type.includes('station') ||
      type.includes('airport') ||
      type.includes('parking') ||
      type.includes('taxi') ||
      type.includes('transport') ||
      type.includes('tram')
    ) {
      return 'transport';
    }

    if (
      type.includes('hospital') ||
      type.includes('pharmacy') ||
      type.includes('clinic') ||
      type.includes('doctor') ||
      type.includes('dentist')
    ) {
      return 'health';
    }

    return 'other';
  }

  private computePopularityScore(
    type: string,
    category: PoiCategory,
    distanceMeters: number,
  ): number {
    const baseByCategory: Record<PoiCategory, number> = {
      food: 82,
      culture: 90,
      nature: 78,
      shopping: 70,
      stay: 66,
      transport: 58,
      health: 62,
      other: 54,
    };

    let score = baseByCategory[category];
    const normalizedType = (type || '').toLowerCase();

    if (normalizedType.includes('museum') || normalizedType.includes('attraction')) {
      score += 6;
    }
    if (normalizedType.includes('restaurant') || normalizedType.includes('cafe')) {
      score += 4;
    }
    if (normalizedType.includes('park')) {
      score += 3;
    }

    const distancePenalty = Math.min(distanceMeters / 250, 20);
    return Number((score - distancePenalty).toFixed(2));
  }

  private parseNumber(value: unknown): number {
    if (value == null) return 0;
    if (typeof value === 'number') return value;
    if (typeof value === 'string') return Number(value) || 0;
    return Number(value) || 0;
  }

  private getSqlFetchLimit(options: PlaceSearchOptions): number {
    const hasCategoryFilter = (options.categories ?? []).length > 0;
    const isPopularSort = options.sort === 'popular';
    if (hasCategoryFilter || isPopularSort) return 160;
    return 80;
  }

  private normalizeResponseLimit(limit?: number): number {
    if (!Number.isFinite(limit) || !limit || limit <= 0) return 30;
    return Math.min(limit, 200);
  }

  private emptySearchResponse(): PlaceSearchResponse {
    return {
      items: [],
      facets: this.createEmptyFacets(),
      total: 0,
    };
  }

  /**
   * Căutare loc după nume (geocoding) - returnează coordonatele
   * Caută în toate tabelele OSM (points, polygons, lines)
   * Prioritizează rezultatele din zona Chișinău (lat ~47.0, lon ~28.8)
   */
  async searchByName(query: string, limit: number = 5): Promise<{
    name: string;
    type: string;
    latitude: number;
    longitude: number;
  }[]> {
    if (!query || query.trim().length < 2) {
      return [];
    }

    // Pregătim mai multe variante de căutare
    const searchTerms = this.generateSearchVariants(query);

    try {
      let allResults: any[] = [];

      for (const searchTerm of searchTerms) {
        if (allResults.length >= limit) break;

        // Căutăm în point-uri (POI-uri) - prioritizăm zona Chișinău
        const pointResults = await this.prisma.$queryRaw`
          SELECT
            name,
            COALESCE(amenity, tourism, shop, leisure, 'place') as type,
            ST_Y(ST_Transform(way, 4326)) as latitude,
            ST_X(ST_Transform(way, 4326)) as longitude,
            -- Prioritate pentru zona Chișinău (centru: 47.02, 28.83)
            CASE
              WHEN ST_Y(ST_Transform(way, 4326)) BETWEEN 46.9 AND 47.2
               AND ST_X(ST_Transform(way, 4326)) BETWEEN 28.7 AND 29.0
              THEN 0
              ELSE 1
            END as priority
          FROM planet_osm_point
          WHERE name ILIKE ${searchTerm}
            AND name IS NOT NULL
          ORDER BY priority, name
          LIMIT ${limit};
        `;

        // Căutăm în poligoane (clădiri, parcuri, etc.)
        const polygonResults = await this.prisma.$queryRaw`
          SELECT
            name,
            COALESCE(amenity, tourism, building, leisure, landuse, 'area') as type,
            ST_Y(ST_Centroid(ST_Transform(way, 4326))) as latitude,
            ST_X(ST_Centroid(ST_Transform(way, 4326))) as longitude,
            CASE
              WHEN ST_Y(ST_Centroid(ST_Transform(way, 4326))) BETWEEN 46.9 AND 47.2
               AND ST_X(ST_Centroid(ST_Transform(way, 4326))) BETWEEN 28.7 AND 29.0
              THEN 0
              ELSE 1
            END as priority
          FROM planet_osm_polygon
          WHERE name ILIKE ${searchTerm}
            AND name IS NOT NULL
          ORDER BY priority, name
          LIMIT ${limit};
        `;

        const parsed1 = JSON.parse(
          JSON.stringify(pointResults, (_key, value) =>
            typeof value === 'bigint' ? value.toString() : value,
          ),
        );
        const parsed2 = JSON.parse(
          JSON.stringify(polygonResults, (_key, value) =>
            typeof value === 'bigint' ? value.toString() : value,
          ),
        );

        allResults = [...allResults, ...parsed1, ...parsed2];
      }

      // Eliminăm duplicatele, sortăm și limităm
      const unique = allResults
        .filter(
          (item, index, self) =>
            index === self.findIndex((t) => t.name === item.name),
        )
        .sort((a, b) => (a.priority || 0) - (b.priority || 0))
        .slice(0, limit)
        .map(({ priority, ...rest }) => rest); // Eliminăm câmpul priority

      return unique;
    } catch (error) {
      console.error('Eroare la geocoding:', error);
      return [];
    }
  }

  /**
   * Generează variante de căutare (cu/fără diacritice, traduceri comune)
   */
  private generateSearchVariants(query: string): string[] {
    const variants: string[] = [];
    const q = query.trim();

    // Original
    variants.push(`%${q}%`);

    // Fără diacritice
    const noDiacritics = q
      .replace(/ă/g, 'a')
      .replace(/â/g, 'a')
      .replace(/î/g, 'i')
      .replace(/ș/g, 's')
      .replace(/ț/g, 't')
      .replace(/Ă/g, 'A')
      .replace(/Â/g, 'A')
      .replace(/Î/g, 'I')
      .replace(/Ș/g, 'S')
      .replace(/Ț/g, 'T');
    if (noDiacritics !== q) {
      variants.push(`%${noDiacritics}%`);
    }

    // Traduceri comune RO -> EN
    const translations: { [key: string]: string } = {
      muzeu: 'museum',
      muzeul: 'museum',
      parc: 'park',
      parcul: 'park',
      catedrala: 'cathedral',
      biserica: 'church',
      piata: 'square',
      piața: 'square',
      universitate: 'university',
      teatru: 'theatre',
      opera: 'opera',
      istorie: 'history',
      arta: 'art',
      etnografie: 'ethnography',
      natura: 'nature',
      natural: 'natural',
      central: 'central',
      national: 'national',
      național: 'national',
    };

    for (const [ro, en] of Object.entries(translations)) {
      if (q.toLowerCase().includes(ro)) {
        const translated = q.toLowerCase().replace(ro, en);
        variants.push(`%${translated}%`);
      }
    }

    // Cuvinte cheie individuale (pentru căutări mai largi)
    const words = q.split(/\s+/).filter((w) => w.length > 3);
    for (const word of words.slice(0, 2)) {
      if (!variants.includes(`%${word}%`)) {
        variants.push(`%${word}%`);
      }
    }

    return variants.slice(0, 5); // Max 5 variante
  }

  /**
   * Găsește coordonatele exacte pentru un nume de loc
   * Returnează primul rezultat sau null
   */
  async geocode(
    placeName: string,
  ): Promise<{ latitude: number; longitude: number } | null> {
    const results = await this.searchByName(placeName, 1);
    if (results.length > 0) {
      return {
        latitude: results[0].latitude,
        longitude: results[0].longitude,
      };
    }
    return null;
  }

  create(createPlaceDto: CreatePlaceDto) {
    return 'This action adds a new place';
  }

  findAll() {
    return `This action returns all places`;
  }

  findOne(id: number) {
    return `This action returns a #${id} place`;
  }

  update(id: number, updatePlaceDto: UpdatePlaceDto) {
    return `This action updates a #${id} place`;
  }

  remove(id: number) {
    return `This action removes a #${id} place`;
  }
}
