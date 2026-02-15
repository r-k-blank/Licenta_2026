import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import '../constants/tile_server_config.dart';

/// Service for managing offline data: map tiles, routes, and sync queue
class OfflineService {
  static OfflineService? _instance;
  static OfflineService get instance {
    _instance ??= OfflineService._();
    return _instance!;
  }
  
  OfflineService._();
  
  Database? _database;
  
  /// Initialize the offline database
  Future<void> initialize() async {
    if (_database != null) return;
    
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'atlas_offline.db');
    
    _database = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        // Sync queue for pending API calls
        await db.execute('''
          CREATE TABLE sync_queue (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            endpoint TEXT NOT NULL,
            method TEXT NOT NULL,
            body TEXT,
            created_at TEXT NOT NULL,
            retry_count INTEGER DEFAULT 0
          )
        ''');
        
        // Cached routes
        await db.execute('''
          CREATE TABLE cached_routes (
            id TEXT PRIMARY KEY,
            trip_id TEXT NOT NULL,
            from_lat REAL NOT NULL,
            from_lng REAL NOT NULL,
            to_lat REAL NOT NULL,
            to_lng REAL NOT NULL,
            points TEXT NOT NULL,
            distance REAL NOT NULL,
            duration REAL NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
        
        // Downloaded trips metadata
        await db.execute('''
          CREATE TABLE downloaded_trips (
            trip_id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            activities TEXT NOT NULL,
            bounds TEXT NOT NULL,
            downloaded_at TEXT NOT NULL,
            tiles_count INTEGER DEFAULT 0
          )
        ''');
      },
    );
  }
  
  // ==================== SYNC QUEUE ====================
  
  /// Add an API call to the sync queue (for when offline)
  Future<void> queueApiCall({
    required String endpoint,
    required String method,
    Map<String, dynamic>? body,
  }) async {
    await initialize();
    await _database!.insert('sync_queue', {
      'endpoint': endpoint,
      'method': method,
      'body': body != null ? jsonEncode(body) : null,
      'created_at': DateTime.now().toIso8601String(),
    });
    if (kDebugMode) print('📥 Queued offline: $method $endpoint');
  }
  
  /// Get all pending sync items
  Future<List<Map<String, dynamic>>> getPendingSync() async {
    await initialize();
    return await _database!.query('sync_queue', orderBy: 'created_at ASC');
  }
  
  /// Remove a sync item after successful sync
  Future<void> removeSyncItem(int id) async {
    await initialize();
    await _database!.delete('sync_queue', where: 'id = ?', whereArgs: [id]);
  }
  
  /// Process all pending sync items
  Future<int> processSyncQueue(Future<bool> Function(String endpoint, String method, Map<String, dynamic>? body) apiCall) async {
    final pending = await getPendingSync();
    int synced = 0;
    
    for (final item in pending) {
      try {
        final body = item['body'] != null ? jsonDecode(item['body']) : null;
        final success = await apiCall(item['endpoint'], item['method'], body);
        
        if (success) {
          await removeSyncItem(item['id']);
          synced++;
        } else {
          // Increment retry count
          await _database!.update(
            'sync_queue',
            {'retry_count': (item['retry_count'] ?? 0) + 1},
            where: 'id = ?',
            whereArgs: [item['id']],
          );
        }
      } catch (e) {
        if (kDebugMode) print('Sync failed for ${item['endpoint']}: $e');
      }
    }
    
    return synced;
  }
  
  // ==================== ROUTE CACHING ====================
  
  /// Cache a route for offline use
  Future<void> cacheRoute({
    required String tripId,
    required LatLng from,
    required LatLng to,
    required List<LatLng> points,
    required double distance,
    required double duration,
  }) async {
    await initialize();
    
    final id = '${from.latitude},${from.longitude}-${to.latitude},${to.longitude}';
    final pointsJson = jsonEncode(points.map((p) => {'lat': p.latitude, 'lng': p.longitude}).toList());
    
    await _database!.insert(
      'cached_routes',
      {
        'id': id,
        'trip_id': tripId,
        'from_lat': from.latitude,
        'from_lng': from.longitude,
        'to_lat': to.latitude,
        'to_lng': to.longitude,
        'points': pointsJson,
        'distance': distance,
        'duration': duration,
        'created_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
  
  /// Get a cached route
  Future<CachedRoute?> getCachedRoute(LatLng from, LatLng to) async {
    await initialize();
    
    // Find route within ~50m tolerance
    final routes = await _database!.query(
      'cached_routes',
      where: 'ABS(from_lat - ?) < 0.0005 AND ABS(from_lng - ?) < 0.0005 AND ABS(to_lat - ?) < 0.0005 AND ABS(to_lng - ?) < 0.0005',
      whereArgs: [from.latitude, from.longitude, to.latitude, to.longitude],
    );
    
    if (routes.isEmpty) return null;
    
    final route = routes.first;
    final pointsList = jsonDecode(route['points'] as String) as List;
    final points = pointsList.map((p) => LatLng(p['lat'], p['lng'])).toList();
    
    return CachedRoute(
      points: points,
      distance: route['distance'] as double,
      duration: route['duration'] as double,
    );
  }
  
  /// Get any cached route that ends at the destination (for offline routing from user position)
  Future<CachedRoute?> getCachedRouteToDestination(LatLng to) async {
    await initialize();
    
    // Find any route that ends at this destination (~100m tolerance)
    final routes = await _database!.query(
      'cached_routes',
      where: 'ABS(to_lat - ?) < 0.001 AND ABS(to_lng - ?) < 0.001',
      whereArgs: [to.latitude, to.longitude],
    );
    
    if (routes.isEmpty) return null;
    
    final route = routes.first;
    final pointsList = jsonDecode(route['points'] as String) as List;
    final points = pointsList.map((p) => LatLng(p['lat'], p['lng'])).toList();
    
    if (kDebugMode) {
      print('📍 Found cached route to destination with ${points.length} points');
    }
    
    return CachedRoute(
      points: points,
      distance: route['distance'] as double,
      duration: route['duration'] as double,
    );
  }
  
  /// Pre-calculate and cache all routes for a trip
  Future<int> precacheRoutesForTrip(String tripId, List<LatLng> locations) async {
    int cached = 0;
    
    if (kDebugMode) {
      print('🛣️ Pre-caching routes for ${locations.length} locations');
    }
    
    for (int i = 0; i < locations.length - 1; i++) {
      final from = locations[i];
      final to = locations[i + 1];
      
      // Check if already cached
      final existing = await getCachedRoute(from, to);
      if (existing != null) {
        if (kDebugMode) print('🛣️ Route $i already cached');
        continue;
      }
      
      // Fetch from OSRM
      try {
        final route = await _fetchRouteFromOSRM(from, to);
        if (route != null) {
          await cacheRoute(
            tripId: tripId,
            from: from,
            to: to,
            points: route.points,
            distance: route.distance,
            duration: route.duration,
          );
          cached++;
          if (kDebugMode) {
            print('🛣️ Cached route $i: ${route.points.length} points, ${route.distance.round()}m');
          }
        }
      } catch (e) {
        if (kDebugMode) print('❌ Failed to cache route $i: $e');
      }
    }
    
    if (kDebugMode) print('🛣️ Total routes cached: $cached');
    return cached;
  }
  
  Future<CachedRoute?> _fetchRouteFromOSRM(LatLng from, LatLng to) async {
    final url = 'http://router.project-osrm.org/route/v1/foot/'
        '${from.longitude},${from.latitude};${to.longitude},${to.latitude}'
        '?overview=full&geometries=geojson';
    
    try {
      final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['routes'] != null && data['routes'].isNotEmpty) {
          final route = data['routes'][0];
          final geometry = route['geometry']['coordinates'] as List;
          final points = geometry.map((c) => LatLng(c[1].toDouble(), c[0].toDouble())).toList();
          
          return CachedRoute(
            points: points,
            distance: (route['distance'] as num).toDouble(),
            duration: (route['duration'] as num).toDouble(),
          );
        }
      }
    } catch (e) {
      if (kDebugMode) print('OSRM error: $e');
    }
    return null;
  }
  
  // ==================== MAP TILES ====================
  
  /// Get the tile cache directory
  Future<Directory> getTileCacheDir() async {
    final appDir = await getApplicationDocumentsDirectory();
    final tileDir = Directory('${appDir.path}/map_tiles');
    if (!await tileDir.exists()) {
      await tileDir.create(recursive: true);
    }
    return tileDir;
  }
  
  /// Download tiles for a bounding box at specified zoom levels
  Future<DownloadProgress> downloadTilesForArea({
    required String tripId,
    required LatLng northEast,
    required LatLng southWest,
    required List<int> zoomLevels,
    Function(int downloaded, int total)? onProgress,
  }) async {
    final tileDir = await getTileCacheDir();
    final tripTileDir = Directory('${tileDir.path}/$tripId');
    if (!await tripTileDir.exists()) {
      await tripTileDir.create(recursive: true);
    }
    
    int totalTiles = 0;
    int downloadedTiles = 0;
    int failedTiles = 0;
    
    // Calculate all tiles needed
    final tilesToDownload = <TileCoord>[];
    for (final zoom in zoomLevels) {
      final minTile = _latLngToTile(southWest, zoom);
      final maxTile = _latLngToTile(northEast, zoom);
      
      for (int x = minTile.x; x <= maxTile.x; x++) {
        for (int y = minTile.y; y <= maxTile.y; y++) {
          tilesToDownload.add(TileCoord(x, y, zoom));
        }
      }
    }
    
    totalTiles = tilesToDownload.length;
    if (kDebugMode) print('📥 Downloading $totalTiles tiles for trip $tripId');
    
    // Download tiles
    for (final tile in tilesToDownload) {
      final tilePath = '${tripTileDir.path}/${tile.z}_${tile.x}_${tile.y}.png';
      final tileFile = File(tilePath);
      
      if (await tileFile.exists()) {
        downloadedTiles++;
        onProgress?.call(downloadedTiles, totalTiles);
        continue;
      }
      
      try {
        final url = TileServerConfig.getTileDownloadUrl(tile.z, tile.x, tile.y);
        final response = await http.get(
          Uri.parse(url),
          headers: {'User-Agent': 'ATLAS Travel App'},
        ).timeout(const Duration(seconds: 10));
        
        if (response.statusCode == 200) {
          await tileFile.writeAsBytes(response.bodyBytes);
          downloadedTiles++;
        } else {
          failedTiles++;
        }
      } catch (e) {
        failedTiles++;
      }
      
      onProgress?.call(downloadedTiles, totalTiles);
      
      // Small delay to avoid rate limiting
      await Future.delayed(const Duration(milliseconds: 50));
    }
    
    // Update tiles count for existing trip (don't overwrite trip data)
    await initialize();
    
    // Check if trip already exists
    final existing = await _database!.query(
      'downloaded_trips',
      where: 'trip_id = ?',
      whereArgs: [tripId],
    );
    
    if (existing.isEmpty) {
      // Only insert if not exists (saveTripForOffline wasn't called)
      await _database!.insert(
        'downloaded_trips',
        {
          'trip_id': tripId,
          'title': '',
          'activities': '[]',
          'bounds': jsonEncode({
            'ne_lat': northEast.latitude,
            'ne_lng': northEast.longitude,
            'sw_lat': southWest.latitude,
            'sw_lng': southWest.longitude,
          }),
          'downloaded_at': DateTime.now().toIso8601String(),
          'tiles_count': downloadedTiles,
        },
      );
    } else {
      // Just update tiles count, preserve existing data
      await _database!.update(
        'downloaded_trips',
        {'tiles_count': downloadedTiles},
        where: 'trip_id = ?',
        whereArgs: [tripId],
      );
    }
    
    return DownloadProgress(
      total: totalTiles,
      downloaded: downloadedTiles,
      failed: failedTiles,
    );
  }
  
  /// Get cached tile path if exists
  Future<String?> getCachedTilePath(String tripId, int z, int x, int y) async {
    final tileDir = await getTileCacheDir();
    final tilePath = '${tileDir.path}/$tripId/${z}_${x}_${y}.png';
    final file = File(tilePath);
    if (await file.exists()) {
      return tilePath;
    }
    return null;
  }
  
  /// Check if a trip has offline tiles
  Future<bool> hasCachedTiles(String tripId) async {
    await initialize();
    final result = await _database!.query(
      'downloaded_trips',
      where: 'trip_id = ?',
      whereArgs: [tripId],
    );
    // Return true if entry exists (even if tiles_count is 0, maybe only routes were cached)
    return result.isNotEmpty;
  }
  
  /// Delete cached tiles for a trip
  Future<void> deleteCachedTiles(String tripId) async {
    final tileDir = await getTileCacheDir();
    final tripTileDir = Directory('${tileDir.path}/$tripId');
    if (await tripTileDir.exists()) {
      await tripTileDir.delete(recursive: true);
    }
    
    await initialize();
    await _database!.delete('downloaded_trips', where: 'trip_id = ?', whereArgs: [tripId]);
    await _database!.delete('cached_routes', where: 'trip_id = ?', whereArgs: [tripId]);
  }
  
  /// Get total cache size
  Future<int> getCacheSize() async {
    final tileDir = await getTileCacheDir();
    int size = 0;
    
    if (await tileDir.exists()) {
      await for (final entity in tileDir.list(recursive: true)) {
        if (entity is File) {
          size += await entity.length();
        }
      }
    }
    
    return size;
  }
  
  // ==================== TRIP DATA CACHING ====================
  
  /// Save trip data for offline use (call this when downloading)
  Future<void> saveTripForOffline({
    required String tripId,
    required String title,
    required List<Map<String, dynamic>> activities,
    required LatLng northEast,
    required LatLng southWest,
    int tilesCount = 0,
  }) async {
    await initialize();
    
    final activitiesJson = jsonEncode(activities);
    if (kDebugMode) {
      print('💾 Saving trip for offline:');
      print('   - tripId: $tripId');
      print('   - title: $title');
      print('   - activities count: ${activities.length}');
      print('   - activities JSON length: ${activitiesJson.length}');
    }
    
    await _database!.insert(
      'downloaded_trips',
      {
        'trip_id': tripId,
        'title': title,
        'activities': activitiesJson,
        'bounds': jsonEncode({
          'ne_lat': northEast.latitude,
          'ne_lng': northEast.longitude,
          'sw_lat': southWest.latitude,
          'sw_lng': southWest.longitude,
        }),
        'downloaded_at': DateTime.now().toIso8601String(),
        'tiles_count': tilesCount,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    if (kDebugMode) print('💾 Saved trip "$title" for offline use');
  }
  
  /// Update tiles count after download
  Future<void> updateTripTilesCount(String tripId, int tilesCount) async {
    await initialize();
    await _database!.update(
      'downloaded_trips',
      {'tiles_count': tilesCount},
      where: 'trip_id = ?',
      whereArgs: [tripId],
    );
  }
  
  /// Get all downloaded trips
  Future<List<DownloadedTrip>> getDownloadedTrips() async {
    await initialize();
    final results = await _database!.query('downloaded_trips', orderBy: 'downloaded_at DESC');
    
    if (kDebugMode) {
      print('📂 Loading downloaded trips: ${results.length} found');
    }
    
    return results.map((row) {
      final activitiesStr = row['activities'] as String;
      if (kDebugMode) {
        print('   - Trip: ${row['title']}, activities JSON: ${activitiesStr.substring(0, activitiesStr.length.clamp(0, 100))}...');
      }
      
      List<dynamic> activitiesJson;
      try {
        activitiesJson = jsonDecode(activitiesStr) as List;
      } catch (e) {
        if (kDebugMode) print('   ❌ Error parsing activities: $e');
        activitiesJson = [];
      }
      
      // Convert each item to Map<String, dynamic>
      final activities = activitiesJson.map((item) {
        if (item is Map<String, dynamic>) return item;
        if (item is Map) return Map<String, dynamic>.from(item);
        return <String, dynamic>{};
      }).toList();
      
      if (kDebugMode) {
        print('   - Parsed activities: ${activities.length}');
      }
      
      return DownloadedTrip(
        tripId: row['trip_id'] as String,
        title: row['title'] as String,
        activities: activities,
        downloadedAt: DateTime.parse(row['downloaded_at'] as String),
        tilesCount: row['tiles_count'] as int,
      );
    }).toList();
  }
  
  /// Get a specific downloaded trip
  Future<DownloadedTrip?> getDownloadedTrip(String tripId) async {
    await initialize();
    final results = await _database!.query(
      'downloaded_trips',
      where: 'trip_id = ?',
      whereArgs: [tripId],
    );
    
    if (results.isEmpty) return null;
    
    final row = results.first;
    final activitiesJson = jsonDecode(row['activities'] as String) as List;
    return DownloadedTrip(
      tripId: row['trip_id'] as String,
      title: row['title'] as String,
      activities: activitiesJson.cast<Map<String, dynamic>>(),
      downloadedAt: DateTime.parse(row['downloaded_at'] as String),
      tilesCount: row['tiles_count'] as int,
    );
  }
  
  /// Get cached tile file for offline map display
  File? getCachedTileFile(String tripId, int z, int x, int y) {
    // Synchronous version for TileProvider
    try {
      final basePath = _tileCacheBasePath;
      if (basePath == null) return null;
      
      final tilePath = '$basePath/$tripId/${z}_${x}_${y}.png';
      final file = File(tilePath);
      if (file.existsSync()) {
        return file;
      }
    } catch (e) {
      if (kDebugMode) print('Error getting cached tile: $e');
    }
    return null;
  }
  
  String? _tileCacheBasePath;
  
  /// Initialize tile cache path (call once at startup)
  Future<void> initTileCachePath() async {
    final tileDir = await getTileCacheDir();
    _tileCacheBasePath = tileDir.path;
  }
  
  /// Get tile cache base path
  String? get tileCacheBasePath => _tileCacheBasePath;
  
  // Helper: Convert LatLng to tile coordinates (standard OSM formula)
  TileCoord _latLngToTile(LatLng latLng, int zoom) {
    final n = 1 << zoom; // 2^zoom
    
    final x = ((latLng.longitude + 180.0) / 360.0 * n).floor().clamp(0, n - 1);
    
    final latRad = latLng.latitude * math.pi / 180.0;
    final tanLat = latRad.isNaN ? 0.0 : latRad.abs() < 1.5 ? math.tan(latRad) : 0.0;
    final secLat = latRad.isNaN ? 1.0 : latRad.abs() < 1.5 ? 1.0 / math.cos(latRad) : 1.0;
    final mercatorY = tanLat + secLat;
    final logMercator = mercatorY > 0 ? math.log(mercatorY) : 0.0;
    final y = ((1.0 - logMercator / math.pi) / 2.0 * n).floor().clamp(0, n - 1);
    
    return TileCoord(x, y, zoom);
  }
}

/// Tile coordinate
class TileCoord {
  final int x;
  final int y;
  final int z;
  
  TileCoord(this.x, this.y, this.z);
}

/// Cached route data
class CachedRoute {
  final List<LatLng> points;
  final double distance;
  final double duration;
  
  CachedRoute({
    required this.points,
    required this.distance,
    required this.duration,
  });
}

/// Download progress
class DownloadProgress {
  final int total;
  final int downloaded;
  final int failed;
  
  DownloadProgress({
    required this.total,
    required this.downloaded,
    required this.failed,
  });
  
  double get percentage => total > 0 ? downloaded / total : 0;
  bool get isComplete => downloaded + failed >= total;
}

/// Downloaded trip data for offline use
class DownloadedTrip {
  final String tripId;
  final String title;
  final List<Map<String, dynamic>> activities;
  final DateTime downloadedAt;
  final int tilesCount;
  
  DownloadedTrip({
    required this.tripId,
    required this.title,
    required this.activities,
    required this.downloadedAt,
    required this.tilesCount,
  });
}
