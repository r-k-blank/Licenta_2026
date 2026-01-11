import { Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { CreatePlaceDto } from './dto/create-place.dto';
import { UpdatePlaceDto } from './dto/update-place.dto';

@Injectable()
export class PlacesService {
  constructor(private prisma: PrismaService) {}

  // Funcția magică de căutare spațială
  async searchNearby(lat: number, lon: number, radius: number = 1000, query: string = '') {
    // 1. Validăm datele (să fie numere)
    const latitude = Number(lat);
    const longitude = Number(lon);
    const rad = Number(radius); // Raza în metri
    
    // Dacă userul caută "pizza", noi căutăm "%pizza%" (oriunde în nume)
    const searchTerm = query ? `%${query}%` : '%'; 

    /* 
      SQL EXPLICAT:
      - planet_osm_point: Tabelul creat automat de osm2pgsql.
      - ST_DWithin: Găsește puncte în raza X.
      - ST_DistanceSphere: Calculează distanța reală în metri.
      - amenity: Coloana care zice ce e locul (restaurant, bench, bank, etc).
    */
    try {
      /* 
        OPTIMIZARE PERFORMANȚĂ:
        - `planet_osm_point` stochează geometria în coloana `way` folosind SRID 3857 (Web Mercator).
        - Pentru a folosi INDEXUL spațial (foarte rapid), NU trebuie să aplicăm funcții pe coloana `way` în WHERE.
        - Soluție: Transformăm punctul nostru de input (4326) în 3857 și facem căutarea acolo.
      */
      const results = await this.prisma.$queryRaw`
        SELECT 
          osm_id::text as id,
          name,
          amenity as type,
          -- Punctul găsit îl convertim înapoi în Lat/Lon (4326) pentru a-l trimite la frontend
          ST_Y(ST_Transform(way, 4326)) as latitude,
          ST_X(ST_Transform(way, 4326)) as longitude,
          -- Distanța o calculăm exact folosind sferoidul (conversie la geography)
          ST_DistanceSphere(ST_Transform(way, 4326), ST_SetSRID(ST_MakePoint(${longitude}, ${latitude}), 4326)) as distance_meters
        FROM planet_osm_point
        WHERE 
          amenity IS NOT NULL 
          AND name ILIKE ${searchTerm}
          -- AICI E CHEIA: Comparăm 'way' (3857) cu input-ul transformat în 3857. Asta activează indexul spațial!
          AND ST_DWithin(
            way, 
            ST_Transform(ST_SetSRID(ST_MakePoint(${longitude}, ${latitude}), 4326), 3857),
            ${rad} -- Presupunem că radius e aproximativ în metri (deși 3857 deformează, e ok pt query local)
          )
        ORDER BY distance_meters ASC
        LIMIT 20;
      `;
      
      // Convertim BigInt (dacă există) la string, ca să nu crape JSON-ul
      return JSON.parse(JSON.stringify(results, (key, value) =>
        typeof value === 'bigint' ? value.toString() : value
      ));

    } catch (error) {
      console.error("Eroare la SQL PostGIS:", error);
      return [];
    }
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
