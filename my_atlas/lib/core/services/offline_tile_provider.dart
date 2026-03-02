import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'offline_service.dart';
import 'connectivity_service.dart';

/// Custom TileProvider that uses cached tiles when offline
class OfflineTileProvider extends TileProvider {
  final String tripId;
  final OfflineService _offlineService = OfflineService.instance;
  final ConnectivityService _connectivityService = ConnectivityService.instance;
  
  OfflineTileProvider({required this.tripId});
  
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    // Try to get cached tile first when offline
    if (!_connectivityService.isOnline) {
      final cachedFile = _offlineService.getCachedTileFile(
        tripId, 
        coordinates.z.toInt(), 
        coordinates.x.toInt(), 
        coordinates.y.toInt(),
      );
      
      if (cachedFile != null && cachedFile.existsSync()) {
        if (kDebugMode) {
          print('📦 Using cached tile: ${coordinates.z}/${coordinates.x}/${coordinates.y}');
        }
        return FileImage(cachedFile);
      }
    }
    
    // Fall back to network tile
    final url = getTileUrl(coordinates, options);
    return NetworkImage(url, headers: headers);
  }
}

/// TileProvider that prioritizes cached tiles, falls back to network
class HybridTileProvider extends TileProvider {
  final String tripId;
  final OfflineService _offlineService = OfflineService.instance;
  
  HybridTileProvider({required this.tripId});
  
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    // Always try cached tile first
    final cachedFile = _offlineService.getCachedTileFile(
      tripId, 
      coordinates.z.toInt(), 
      coordinates.x.toInt(), 
      coordinates.y.toInt(),
    );
    
    if (cachedFile != null && cachedFile.existsSync()) {
      return FileImage(cachedFile);
    }
    
    // Fall back to network tile
    final url = getTileUrl(coordinates, options);
    return NetworkImage(url, headers: headers);
  }
}
