import { Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { CreatePlaceDto } from './dto/create-place.dto';
import { UpdatePlaceDto } from './dto/update-place.dto';

@Injectable()
export class PlacesService {
  constructor(private prisma: PrismaService) {}

  // Funcția magică de căutare spațială
  async searchNearby(lat: number, lon: number, radius: number = 1000, query: string = '') {
    const latitude = Number(lat);
    const longitude = Number(lon);
    const rad = Number(radius);
    
    // Dacă userul caută "pizza", noi căutăm "%pizza%" (oriunde în nume)
    const searchTerm = query ? `%${query}%` : '%'; 

    try {
      // Căutăm în mai multe coloane OSM pentru a găsi toate tipurile de locuri
      const results = await this.prisma.$queryRaw`
        SELECT 
          osm_id::text as id,
          name,
          COALESCE(amenity, tourism, leisure, historic, shop, 'place') as type,
          ST_Y(ST_Transform(way, 4326)) as latitude,
          ST_X(ST_Transform(way, 4326)) as longitude,
          ST_DistanceSphere(ST_Transform(way, 4326), ST_SetSRID(ST_MakePoint(${longitude}, ${latitude}), 4326)) as distance_meters
        FROM planet_osm_point
        WHERE 
          name IS NOT NULL
          AND name != ''
          AND (
            -- Căutare în nume
            name ILIKE ${searchTerm}
            -- SAU căutare în tipul de amenity/tourism/etc
            OR amenity ILIKE ${searchTerm}
            OR tourism ILIKE ${searchTerm}
            OR leisure ILIKE ${searchTerm}
            OR historic ILIKE ${searchTerm}
            OR shop ILIKE ${searchTerm}
          )
          AND ST_DWithin(
            way, 
            ST_Transform(ST_SetSRID(ST_MakePoint(${longitude}, ${latitude}), 4326), 3857),
            ${rad}
          )
        ORDER BY distance_meters ASC
        LIMIT 30;
      `;
      
      return JSON.parse(JSON.stringify(results, (key, value) =>
        typeof value === 'bigint' ? value.toString() : value
      ));

    } catch (error) {
      console.error("Eroare la SQL PostGIS:", error);
      return [];
    }
  }

  // Căutare extinsă care include și poligoane (clădiri, parcuri mari, etc.)
  async searchNearbyExtended(lat: number, lon: number, radius: number = 1000, query: string = '') {
    const latitude = Number(lat);
    const longitude = Number(lon);
    const rad = Number(radius);
    const searchTerm = query ? `%${query}%` : '%';

    try {
      // Căutăm în puncte
      const pointResults = await this.prisma.$queryRaw`
        SELECT 
          osm_id::text as id,
          name,
          COALESCE(amenity, tourism, leisure, historic, shop, 'place') as type,
          ST_Y(ST_Transform(way, 4326)) as latitude,
          ST_X(ST_Transform(way, 4326)) as longitude,
          ST_DistanceSphere(ST_Transform(way, 4326), ST_SetSRID(ST_MakePoint(${longitude}, ${latitude}), 4326)) as distance_meters
        FROM planet_osm_point
        WHERE 
          name IS NOT NULL AND name != ''
          AND (
            name ILIKE ${searchTerm}
            OR amenity ILIKE ${searchTerm}
            OR tourism ILIKE ${searchTerm}
            OR leisure ILIKE ${searchTerm}
            OR historic ILIKE ${searchTerm}
          )
          AND ST_DWithin(
            way, 
            ST_Transform(ST_SetSRID(ST_MakePoint(${longitude}, ${latitude}), 4326), 3857),
            ${rad}
          )
        LIMIT 20;
      `;

      // Căutăm și în poligoane (parcuri, clădiri mari, etc.)
      const polygonResults = await this.prisma.$queryRaw`
        SELECT 
          osm_id::text as id,
          name,
          COALESCE(amenity, tourism, leisure, historic, landuse, building, 'area') as type,
          ST_Y(ST_Centroid(ST_Transform(way, 4326))) as latitude,
          ST_X(ST_Centroid(ST_Transform(way, 4326))) as longitude,
          ST_DistanceSphere(
            ST_Centroid(ST_Transform(way, 4326)), 
            ST_SetSRID(ST_MakePoint(${longitude}, ${latitude}), 4326)
          ) as distance_meters
        FROM planet_osm_polygon
        WHERE 
          name IS NOT NULL AND name != ''
          AND (
            name ILIKE ${searchTerm}
            OR amenity ILIKE ${searchTerm}
            OR tourism ILIKE ${searchTerm}
            OR leisure ILIKE ${searchTerm}
            OR historic ILIKE ${searchTerm}
          )
          AND ST_DWithin(
            way, 
            ST_Transform(ST_SetSRID(ST_MakePoint(${longitude}, ${latitude}), 4326), 3857),
            ${rad}
          )
        LIMIT 20;
      `;

      const allResults = [
        ...JSON.parse(JSON.stringify(pointResults, (k, v) => typeof v === 'bigint' ? v.toString() : v)),
        ...JSON.parse(JSON.stringify(polygonResults, (k, v) => typeof v === 'bigint' ? v.toString() : v)),
      ];

      // Sortăm după distanță și eliminăm duplicate
      return allResults
        .filter((item, index, self) => 
          index === self.findIndex(t => t.name === item.name)
        )
        .sort((a, b) => a.distance_meters - b.distance_meters)
        .slice(0, 30);

    } catch (error) {
      console.error("Eroare la căutare extinsă:", error);
      return [];
    }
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

        const parsed1 = JSON.parse(JSON.stringify(pointResults, (key, value) =>
          typeof value === 'bigint' ? value.toString() : value
        ));
        const parsed2 = JSON.parse(JSON.stringify(polygonResults, (key, value) =>
          typeof value === 'bigint' ? value.toString() : value
        ));
        
        allResults = [...allResults, ...parsed1, ...parsed2];
      }

      // Eliminăm duplicatele, sortăm și limităm
      const unique = allResults
        .filter((item, index, self) =>
          index === self.findIndex((t) => t.name === item.name)
        )
        .sort((a, b) => (a.priority || 0) - (b.priority || 0))
        .slice(0, limit)
        .map(({ priority, ...rest }) => rest); // Eliminăm câmpul priority

      return unique;
    } catch (error) {
      console.error("Eroare la geocoding:", error);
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
      .replace(/ă/g, 'a').replace(/â/g, 'a').replace(/î/g, 'i')
      .replace(/ș/g, 's').replace(/ț/g, 't')
      .replace(/Ă/g, 'A').replace(/Â/g, 'A').replace(/Î/g, 'I')
      .replace(/Ș/g, 'S').replace(/Ț/g, 'T');
    if (noDiacritics !== q) {
      variants.push(`%${noDiacritics}%`);
    }
    
    // Traduceri comune RO -> EN
    const translations: { [key: string]: string } = {
      'muzeu': 'museum',
      'muzeul': 'museum',
      'parc': 'park',
      'parcul': 'park',
      'catedrala': 'cathedral',
      'biserica': 'church',
      'piata': 'square',
      'piața': 'square',
      'universitate': 'university',
      'teatru': 'theatre',
      'opera': 'opera',
      'istorie': 'history',
      'arta': 'art',
      'etnografie': 'ethnography',
      'natura': 'nature',
      'natural': 'natural',
      'central': 'central',
      'national': 'national',
      'național': 'national',
    };
    
    for (const [ro, en] of Object.entries(translations)) {
      if (q.toLowerCase().includes(ro)) {
        const translated = q.toLowerCase().replace(ro, en);
        variants.push(`%${translated}%`);
      }
    }
    
    // Cuvinte cheie individuale (pentru căutări mai largi)
    const words = q.split(/\s+/).filter(w => w.length > 3);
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
  async geocode(placeName: string): Promise<{ latitude: number; longitude: number } | null> {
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
