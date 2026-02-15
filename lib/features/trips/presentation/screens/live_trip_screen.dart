import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/tile_server_config.dart';
import '../../../../core/services/routing_service.dart';
import '../../../../core/services/trip_state_service.dart';
import '../../../../core/services/connectivity_service.dart';
import '../../../../core/services/offline_service.dart';
import '../../../../core/services/offline_tile_provider.dart';
import '../../domain/entities/trip.dart';
import '../../domain/entities/activity.dart';
import 'share_trip_screen.dart';

class LiveTripScreen extends StatefulWidget {
  final Trip trip;
  final List<Activity> activities;
  final TripState? resumeState; // For resuming trips

  const LiveTripScreen({
    super.key,
    required this.trip,
    required this.activities,
    this.resumeState,
  });

  @override
  State<LiveTripScreen> createState() => _LiveTripScreenState();
}

class _LiveTripScreenState extends State<LiveTripScreen> {
  final MapController _mapController = MapController();
  final RoutingService _routingService = RoutingService();
  final TripStateService _tripStateService = TripStateService.instance;
  final ConnectivityService _connectivityService = ConnectivityService.instance;
  
  LatLng? _currentPosition;
  StreamSubscription<Position>? _positionStream;
  StreamSubscription<bool>? _connectivitySubscription;
  bool _isTracking = false;
  bool _isCentered = true;
  bool _isOffline = false;
  bool _hasOfflineTiles = false;
  
  // Track visited activities
  Set<String> _visitedActivityIds = {};
  String? _currentActivityId;
  
  // Photos per activity
  Map<String, List<File>> _activityPhotos = {};
  
  // Route data
  List<LatLng> _routeToNext = [];
  RouteInfo? _routeInfo;
  bool _isRouteEstimated = false; // True when route is straight line (offline estimate)
  List<Activity> _optimizedActivities = [];
  
  // Check-in radius in meters
  static const double _checkInRadius = 100;

  @override
  void initState() {
    super.initState();
    _checkOfflineTiles();
    _initConnectivity();
    _optimizeActivities();
    _restoreStateIfNeeded();
    _initLocation();
  }
  
  Future<void> _checkOfflineTiles() async {
    final hasTiles = await OfflineService.instance.hasCachedTiles(widget.trip.id);
    if (mounted) {
      setState(() => _hasOfflineTiles = hasTiles);
    }
  }

  @override
  void dispose() {
    // Cancel position stream first to avoid geolocator errors
    _positionStream?.cancel();
    _positionStream = null;
    _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
    // Save state after canceling streams
    _saveTripState();
    super.dispose();
  }
  
  void _initConnectivity() {
    _isOffline = !_connectivityService.isOnline;
    _connectivitySubscription = _connectivityService.connectivityStream.listen((isOnline) {
      setState(() => _isOffline = !isOnline);
      if (isOnline) {
        // Sync any pending data when back online
        _syncPendingData();
      }
    });
  }
  
  Future<void> _syncPendingData() async {
    // TODO: Sync any pending API calls when back online
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            Icon(Icons.wifi, color: Colors.white),
            SizedBox(width: 8),
            Text('Back online!'),
          ],
        ),
        backgroundColor: AppColors.success,
        duration: Duration(seconds: 2),
      ),
    );
  }
  
  Future<void> _restoreStateIfNeeded() async {
    if (widget.resumeState != null) {
      // Restore from provided state
      setState(() {
        _visitedActivityIds = widget.resumeState!.visitedActivityIds.toSet();
        _currentActivityId = widget.resumeState!.currentActivityId;
        _isTracking = widget.resumeState!.isTracking;
        if (widget.resumeState!.lastLatitude != null && 
            widget.resumeState!.lastLongitude != null) {
          _currentPosition = LatLng(
            widget.resumeState!.lastLatitude!,
            widget.resumeState!.lastLongitude!,
          );
        }
      });
      
      // Restore photos
      await _restorePhotos();
      
      // Resume tracking if was tracking
      if (_isTracking) {
        _startTrackingInternal(showSnackbar: false);
      }
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.restore, color: Colors.white),
              const SizedBox(width: 8),
              Text('Trip resumed! ${_visitedActivityIds.length} places already visited.'),
            ],
          ),
          backgroundColor: AppColors.secondary,
        ),
      );
    }
  }
  
  Future<void> _restorePhotos() async {
    final photoPaths = await _tripStateService.getPhotoPaths(widget.trip.id);
    
    for (final entry in photoPaths.entries) {
      final activityId = entry.key;
      final paths = entry.value;
      
      final files = paths
          .map((p) => File(p))
          .where((f) => f.existsSync())
          .toList();
      
      if (files.isNotEmpty) {
        _activityPhotos[activityId] = files;
      }
    }
    
    if (mounted) setState(() {});
  }
  
  Future<void> _saveTripState() async {
    if (!_isTracking && _visitedActivityIds.isEmpty) {
      // Don't save if trip hasn't started or no progress
      return;
    }
    
    final state = TripState(
      tripId: widget.trip.id,
      tripTitle: widget.trip.title,
      visitedActivityIds: _visitedActivityIds.toList(),
      currentActivityId: _currentActivityId,
      isTracking: _isTracking,
      startedAt: DateTime.now(), // Will be overwritten if exists
      lastUpdated: DateTime.now(),
      lastLatitude: _currentPosition?.latitude,
      lastLongitude: _currentPosition?.longitude,
      activities: widget.activities.map((a) => ActivityData(
        id: a.id,
        title: a.title,
        latitude: a.latitude,
        longitude: a.longitude,
      )).toList(),
    );
    
    await _tripStateService.saveTripState(state);
    
    // Save photo paths
    final photoPaths = _activityPhotos.map((key, value) =>
        MapEntry(key, value.map((f) => f.path).toList()));
    await _tripStateService.savePhotoPaths(widget.trip.id, photoPaths);
  }

  void _optimizeActivities() {
    // Filtrăm activitățile cu locații valide
    final activitiesWithLocation = widget.activities
        .where((a) => a.latitude != 0 && a.longitude != 0)
        .toList();
    
    if (activitiesWithLocation.length <= 1) {
      _optimizedActivities = activitiesWithLocation;
      return;
    }
    
    // Extragem coordonatele
    final points = activitiesWithLocation
        .map((a) => LatLng(a.latitude, a.longitude))
        .toList();
    
    // Optimizăm ordinea
    final optimizedOrder = _routingService.optimizeRouteOrder(points);
    
    // Reordonăm activitățile
    _optimizedActivities = optimizedOrder
        .map((i) => activitiesWithLocation[i])
        .toList();
  }

  Future<void> _initLocation() async {
    // Check permissions
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _showError('Location services are disabled. Please enable them.');
      // Use last known position as fallback
      _tryLastKnownPosition();
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        _showError('Location permission denied');
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      _showError('Location permissions are permanently denied');
      return;
    }

    // Get initial position with timeout (GPS can be slow offline)
    try {
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      ).timeout(
        const Duration(seconds: 15),
        onTimeout: () async {
          // Try last known position as fallback
          final lastKnown = await Geolocator.getLastKnownPosition();
          if (lastKnown != null) {
            return lastKnown;
          }
          throw Exception('GPS timeout');
        },
      );
      
      if (mounted) {
        setState(() {
          _currentPosition = LatLng(position.latitude, position.longitude);
        });
        print('📍 Got position: ${position.latitude}, ${position.longitude}');
        // Calculate initial route
        _updateRouteToNextActivity();
      }
    } catch (e) {
      print('❌ Error getting location: $e');
      // Try last known as final fallback
      _tryLastKnownPosition();
    }
  }
  
  Future<void> _tryLastKnownPosition() async {
    try {
      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null && mounted) {
        setState(() {
          _currentPosition = LatLng(lastKnown.latitude, lastKnown.longitude);
        });
        print('📍 Using last known position: ${lastKnown.latitude}, ${lastKnown.longitude}');
      }
    } catch (e) {
      print('❌ Could not get last known position: $e');
    }
  }

  Future<void> _updateRouteToNextActivity() async {
    if (_currentPosition == null) return;
    
    final nextActivity = _getNextActivity();
    if (nextActivity == null) {
      setState(() {
        _routeToNext = [];
        _routeInfo = null;
        _isRouteEstimated = false;
      });
      return;
    }
    
    final destination = LatLng(nextActivity.latitude, nextActivity.longitude);
    
    try {
      final routeInfo = await _routingService.getRouteInfo(_currentPosition!, destination);
      if (routeInfo != null && mounted) {
        setState(() {
          _routeToNext = routeInfo.points;
          _routeInfo = routeInfo;
          // Route is estimated if it's just 2 points (straight line)
          _isRouteEstimated = routeInfo.points.length <= 2;
        });
        
        if (_isRouteEstimated && _isOffline) {
          print('📍 Using estimated route (straight line) - no cached route found');
        }
      }
    } catch (e) {
      print('Error getting route: $e');
    }
  }

  void _startTracking() {
    _startTrackingInternal(showSnackbar: true);
  }
  
  void _startTrackingInternal({bool showSnackbar = true}) {
    setState(() => _isTracking = true);
    
    // Re-optimize based on current position
    if (_currentPosition != null) {
      _reoptimizeFromCurrentPosition();
    }
    
    _positionStream = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10, // Update every 10 meters
      ),
    ).listen((Position position) {
      final newPos = LatLng(position.latitude, position.longitude);
      final oldPos = _currentPosition;
      
      setState(() {
        _currentPosition = newPos;
      });
      
      if (_isCentered) {
        _mapController.move(_currentPosition!, _mapController.camera.zoom);
      }
      
      // Check if near any activity
      _checkProximityToActivities();
      
      // Update route if moved significantly (more than 50m)
      if (oldPos == null || _calculateDistance(oldPos, newPos) > 50) {
        _updateRouteToNextActivity();
      }
      
      // Periodically save state
      _saveTripState();
    });

    if (showSnackbar) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              Icon(Icons.gps_fixed, color: Colors.white),
              SizedBox(width: 8),
              Text('Trip started! Tracking your location...'),
            ],
          ),
          backgroundColor: AppColors.success,
        ),
      );
    }
    
    // Save initial state
    _saveTripState();
  }

  void _reoptimizeFromCurrentPosition() {
    if (_currentPosition == null) return;
    
    // Filtrăm activitățile nevizitate cu locații
    final unvisitedActivities = _optimizedActivities
        .where((a) => !_visitedActivityIds.contains(a.id))
        .toList();
    
    if (unvisitedActivities.length <= 1) return;
    
    // Extragem coordonatele
    final points = unvisitedActivities
        .map((a) => LatLng(a.latitude, a.longitude))
        .toList();
    
    // Optimizăm de la poziția curentă
    final optimizedOrder = _routingService.optimizeRouteOrder(
      points,
      startFrom: _currentPosition,
    );
    
    // Actualizăm lista optimizată
    final reordered = optimizedOrder.map((i) => unvisitedActivities[i]).toList();
    
    // Păstrăm activitățile vizitate la început
    final visited = _optimizedActivities
        .where((a) => _visitedActivityIds.contains(a.id))
        .toList();
    
    setState(() {
      _optimizedActivities = [...visited, ...reordered];
    });
  }

  double _calculateDistance(LatLng a, LatLng b) {
    return const Distance().as(LengthUnit.Meter, a, b);
  }

  void _stopTracking() {
    _positionStream?.cancel();
    setState(() => _isTracking = false);
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.stop_circle, color: Colors.white),
            const SizedBox(width: 8),
            Text('Trip paused. ${_visitedActivityIds.length} places visited.'),
          ],
        ),
        backgroundColor: AppColors.primary,
      ),
    );
  }

  void _checkProximityToActivities() {
    if (_currentPosition == null) return;
    
    for (final activity in _optimizedActivities) {
      if (activity.latitude == 0 || activity.longitude == 0) continue;
      if (_visitedActivityIds.contains(activity.id)) continue;
      
      final activityPos = LatLng(activity.latitude, activity.longitude);
      final distanceMeters = _calculateDistance(_currentPosition!, activityPos);
      
      if (distanceMeters <= _checkInRadius) {
        // Arrived at activity!
        _onArrivedAtActivity(activity);
        break;
      }
    }
  }

  void _onArrivedAtActivity(Activity activity) {
    setState(() {
      _currentActivityId = activity.id;
    });
    
    // Show arrival dialog
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _buildArrivalSheet(activity),
    );
  }

  Widget _buildArrivalSheet(Activity activity) {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: AppColors.success.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.location_on,
              color: AppColors.success,
              size: 32,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            '🎉 You\'ve arrived!',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            activity.title,
            style: const TextStyle(
              fontSize: 18,
              color: AppColors.primary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    _takePhoto(activity);
                  },
                  icon: const Icon(Icons.camera_alt),
                  label: const Text('Take Photo'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    _checkInActivity(activity);
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.check, color: Colors.white),
                  label: const Text('Check In', style: TextStyle(color: Colors.white)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Maybe later'),
          ),
        ],
      ),
    );
  }

  void _checkInActivity(Activity activity) {
    setState(() {
      _visitedActivityIds.add(activity.id);
      _currentActivityId = null;
    });
    
    // Update route to next activity
    _updateRouteToNextActivity();
    
    // Save state after check-in
    _saveTripState();
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(child: Text('Checked in at ${activity.title}!')),
          ],
        ),
        backgroundColor: AppColors.success,
      ),
    );
  }

  Future<void> _takePhoto(Activity activity) async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.camera);
    
    if (image != null) {
      final photoFile = File(image.path);
      
      // Persist the photo locally
      final persistedPath = await _tripStateService.persistPhoto(
        widget.trip.id, 
        activity.id, 
        photoFile,
      );
      
      final fileToStore = persistedPath != null ? File(persistedPath) : photoFile;
      
      setState(() {
        _activityPhotos.putIfAbsent(activity.id, () => []);
        _activityPhotos[activity.id]!.add(fileToStore);
      });
      
      // Save state after taking photo
      _saveTripState();
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              Icon(Icons.photo, color: Colors.white),
              SizedBox(width: 8),
              Text('Photo saved!'),
            ],
          ),
          backgroundColor: AppColors.secondary,
        ),
      );
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  Activity? _getNextActivity() {
    // Returnează prima activitate nevizitată din lista optimizată
    for (final activity in _optimizedActivities) {
      if (!_visitedActivityIds.contains(activity.id)) {
        return activity;
      }
    }
    return null;
  }

  String _formatDistance(double meters) {
    if (meters < 1000) {
      return '${meters.round()} m';
    } else {
      return '${(meters / 1000).toStringAsFixed(1)} km';
    }
  }

  @override
  Widget build(BuildContext context) {
    // Calculate center for map
    LatLng mapCenter = _currentPosition ?? 
        (_optimizedActivities.isNotEmpty 
            ? LatLng(_optimizedActivities.first.latitude, _optimizedActivities.first.longitude)
            : const LatLng(47.0, 28.8));

    final nextActivity = _getNextActivity();

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.trip.title),
            if (_isOffline) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.orange,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.wifi_off, size: 14, color: Colors.white),
                    SizedBox(width: 4),
                    Text('Offline', style: TextStyle(fontSize: 12, color: Colors.white)),
                  ],
                ),
              ),
            ],
          ],
        ),
        backgroundColor: _isTracking ? AppColors.success : Colors.white,
        foregroundColor: _isTracking ? Colors.white : AppColors.primary,
        elevation: 0,
        actions: [
          if (_visitedActivityIds.isNotEmpty)
            TextButton.icon(
              onPressed: _showTripSummary,
              icon: Icon(Icons.photo_library, 
                color: _isTracking ? Colors.white : AppColors.secondary),
              label: Text(
                '${_visitedActivityIds.length}/${_optimizedActivities.length}',
                style: TextStyle(
                  color: _isTracking ? Colors.white : AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
      body: Stack(
        children: [
          // Map
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: mapCenter,
              initialZoom: 14.0,
              onPositionChanged: (pos, hasGesture) {
                if (hasGesture) {
                  setState(() => _isCentered = false);
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: TileServerConfig.rasterTileUrlTemplate,
                userAgentPackageName: 'com.r_k_blank.my_atlas',
                // Use cached tiles when available (offline or hybrid mode)
                tileProvider: _hasOfflineTiles 
                    ? HybridTileProvider(tripId: widget.trip.id)
                    : null,
              ),
              // Route polyline to next activity
              if (_routeToNext.isNotEmpty)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _routeToNext,
                      strokeWidth: _isRouteEstimated ? 3.0 : 5.0,
                      color: _isRouteEstimated 
                          ? Colors.grey.withValues(alpha: 0.6)
                          : AppColors.secondary.withValues(alpha: 0.8),
                      // Use dashed pattern for estimated routes
                      pattern: _isRouteEstimated 
                          ? const StrokePattern.dotted()
                          : const StrokePattern.solid(),
                    ),
                  ],
                ),
              // Activity markers
              MarkerLayer(
                markers: _optimizedActivities.asMap().entries.map((entry) {
                  final index = entry.key;
                  final activity = entry.value;
                  final isVisited = _visitedActivityIds.contains(activity.id);
                  final isCurrent = _currentActivityId == activity.id;
                  final isNext = nextActivity?.id == activity.id;
                  
                  return Marker(
                    point: LatLng(activity.latitude, activity.longitude),
                    width: 44,
                    height: 44,
                    child: GestureDetector(
                      onTap: () => _showActivityDetails(activity, index + 1),
                      child: Container(
                        decoration: BoxDecoration(
                          color: isVisited 
                              ? AppColors.success 
                              : (isCurrent || isNext ? AppColors.secondary : AppColors.primary),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Center(
                          child: isVisited
                              ? const Icon(Icons.check, color: Colors.white, size: 22)
                              : Text(
                                  '${index + 1}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              // Current position marker
              if (_currentPosition != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _currentPosition!,
                      width: 30,
                      height: 30,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.blue,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.blue.withOpacity(0.3),
                              blurRadius: 10,
                              spreadRadius: 3,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.person,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),

          // Next activity card with route info
          if (nextActivity != null && _isTracking)
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.secondary.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.navigation,
                            color: AppColors.secondary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Next stop',
                                style: TextStyle(fontSize: 12, color: Colors.grey),
                              ),
                              Text(
                                nextActivity.title,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (_routeInfo != null) ...[
                      const SizedBox(height: 12),
                      // Show warning if route is estimated (offline)
                      if (_isRouteEstimated && _isOffline)
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.info_outline, size: 14, color: Colors.orange.shade700),
                              const SizedBox(width: 4),
                              Text(
                                'Estimated distance (offline)',
                                style: TextStyle(fontSize: 11, color: Colors.orange.shade700),
                              ),
                            ],
                          ),
                        ),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.route, size: 16, color: AppColors.primary),
                                  const SizedBox(width: 4),
                                  Text(
                                    _routeInfo!.formattedDistance,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: AppColors.secondary.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.access_time, size: 16, color: AppColors.secondary),
                                  const SizedBox(width: 4),
                                  Text(
                                    _routeInfo!.formattedDuration,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.secondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),

          // Progress bar at bottom
          Positioned(
            bottom: 100,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Trip Progress',
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        '${_visitedActivityIds.length} / ${_optimizedActivities.length} visited',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: _optimizedActivities.isNotEmpty
                          ? _visitedActivityIds.length / _optimizedActivities.length
                          : 0,
                      backgroundColor: Colors.grey[200],
                      valueColor: const AlwaysStoppedAnimation<Color>(AppColors.success),
                      minHeight: 8,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Center button
          if (!_isCentered && _currentPosition != null)
            Positioned(
              bottom: 180,
              right: 16,
              child: FloatingActionButton.small(
                heroTag: 'center',
                backgroundColor: Colors.white,
                onPressed: () {
                  _mapController.move(_currentPosition!, _mapController.camera.zoom);
                  setState(() => _isCentered = true);
                },
                child: const Icon(Icons.my_location, color: AppColors.primary),
              ),
            ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: SafeArea(
          child: _isTracking
              ? Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _stopTracking,
                        icon: const Icon(Icons.pause),
                        label: const Text('Pause Trip'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          side: const BorderSide(color: AppColors.primary),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _endTrip,
                        icon: const Icon(Icons.flag, color: Colors.white),
                        label: const Text('End Trip', style: TextStyle(color: Colors.white)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.secondary,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                  ],
                )
              : ElevatedButton.icon(
                  onPressed: _startTracking,
                  icon: const Icon(Icons.play_arrow, color: Colors.white),
                  label: const Text(
                    'Start Trip',
                    style: TextStyle(color: Colors.white, fontSize: 16),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    minimumSize: const Size(double.infinity, 50),
                  ),
                ),
        ),
      ),
    );
  }

  void _showActivityDetails(Activity activity, int orderNum) {
    final isVisited = _visitedActivityIds.contains(activity.id);
    // Filter only existing photos
    final photos = (_activityPhotos[activity.id] ?? [])
        .where((f) => f.existsSync())
        .toList();
    
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: isVisited ? AppColors.success : AppColors.secondary,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: isVisited
                        ? const Icon(Icons.check, color: Colors.white)
                        : Text(
                            '$orderNum',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activity.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        isVisited ? '✓ Visited' : 'Not visited yet',
                        style: TextStyle(
                          color: isVisited ? AppColors.success : Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (photos.isNotEmpty) ...[
              const SizedBox(height: 16),
              SizedBox(
                height: 80,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: photos.length,
                  itemBuilder: (ctx, i) => Container(
                    width: 80,
                    height: 80,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      image: DecorationImage(
                        image: FileImage(photos[i]),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _takePhoto(activity);
                    },
                    icon: const Icon(Icons.camera_alt),
                    label: Text(photos.isEmpty ? 'Take Photo' : 'Add Photo'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: isVisited
                        ? null
                        : () {
                            _checkInActivity(activity);
                            Navigator.pop(ctx);
                          },
                    icon: Icon(
                      isVisited ? Icons.check : Icons.location_on,
                      color: Colors.white,
                    ),
                    label: Text(
                      isVisited ? 'Visited' : 'Check In',
                      style: const TextStyle(color: Colors.white),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isVisited ? Colors.grey : AppColors.success,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
  
  void _shareTrip() {
    // Get only visited activities
    final visitedActivities = widget.activities
        .where((a) => _visitedActivityIds.contains(a.id))
        .toList();
    
    // Filter photos to only include existing files
    final filteredPhotos = <String, List<File>>{};
    for (final entry in _activityPhotos.entries) {
      final existingPhotos = entry.value.where((f) => f.existsSync()).toList();
      if (existingPhotos.isNotEmpty) {
        filteredPhotos[entry.key] = existingPhotos;
      }
    }
    
    if (visitedActivities.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No places visited to share!')),
      );
      return;
    }
    
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ShareTripScreen(
          trip: widget.trip,
          visitedActivities: visitedActivities,
          activityPhotos: filteredPhotos,
        ),
      ),
    );
  }

  void _showTripSummary() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (ctx, scrollController) => Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Trip Summary',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${_visitedActivityIds.length} places visited',
                        style: TextStyle(color: Colors.grey[600]),
                      ),
                    ],
                  ),
                  // Share Trip Button
                  if (_visitedActivityIds.isNotEmpty)
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _shareTrip();
                      },
                      icon: const Icon(Icons.share, size: 18, color: Colors.white),
                      label: const Text('Share', style: TextStyle(color: Colors.white)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.secondary,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  itemCount: widget.activities.length,
                  itemBuilder: (ctx, index) {
                    final activity = widget.activities[index];
                    final isVisited = _visitedActivityIds.contains(activity.id);
                    // Filter only existing photos
                    final photos = (_activityPhotos[activity.id] ?? [])
                        .where((f) => f.existsSync())
                        .toList();
                    
                    return Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isVisited ? AppColors.success.withOpacity(0.1) : Colors.grey[100],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isVisited ? AppColors.success : Colors.grey.shade300,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                isVisited ? Icons.check_circle : Icons.circle_outlined,
                                color: isVisited ? AppColors.success : Colors.grey,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  activity.title,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: isVisited ? AppColors.primary : Colors.grey,
                                  ),
                                ),
                              ),
                              if (photos.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: AppColors.secondary.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.photo, size: 14, color: AppColors.secondary),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${photos.length}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.secondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                          if (photos.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 60,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                itemCount: photos.length,
                                itemBuilder: (ctx, i) => Container(
                                  width: 60,
                                  height: 60,
                                  margin: const EdgeInsets.only(right: 8),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8),
                                    image: DecorationImage(
                                      image: FileImage(photos[i]),
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _endTrip() {
    final photoCount = _activityPhotos.values.fold<int>(
      0, 
      (sum, photos) => sum + photos.where((f) => f.existsSync()).length,
    );
    
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.secondary.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.flag, color: AppColors.secondary),
            ),
            const SizedBox(width: 12),
            const Text('End Trip?'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _buildEndTripStat(Icons.location_on, '${_visitedActivityIds.length}', 'places'),
                const SizedBox(width: 16),
                _buildEndTripStat(Icons.camera_alt, '$photoCount', 'photos'),
              ],
            ),
            const SizedBox(height: 16),
            const Text('What would you like to do?'),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          // First row of actions
          Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Continue'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        _stopTracking();
                        // Archive trip instead of just clearing
                        await _tripStateService.archiveCurrentTrip();
                        _shareTrip();
                      },
                      icon: const Icon(Icons.share, size: 16, color: Colors.white),
                      label: const Text('Share', style: TextStyle(color: Colors.white, fontSize: 13)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.secondary,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        _stopTracking();
                        // Archive trip instead of clearing
                        await _tripStateService.archiveCurrentTrip();
                        
                        if (mounted) {
                          Navigator.pop(context); // Go back to trip details
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Trip ended and saved to history')),
                          );
                        }
                      },
                      icon: const Icon(Icons.archive, size: 16),
                      label: const Text('Save & End', style: TextStyle(fontSize: 13)),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        _restartTrip();
                      },
                      icon: const Icon(Icons.refresh, size: 16, color: AppColors.primary),
                      label: const Text('Restart', style: TextStyle(fontSize: 13, color: AppColors.primary)),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: const BorderSide(color: AppColors.primary),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
  
  void _restartTrip() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.refresh, color: AppColors.primary),
            SizedBox(width: 8),
            Text('Restart Trip?'),
          ],
        ),
        content: const Text(
          'This will reset all progress and photos. Are you sure you want to start over?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              
              // Clear all state
              await _tripStateService.clearTripState();
              _positionStream?.cancel();
              
              // Reset local state
              setState(() {
                _visitedActivityIds.clear();
                _activityPhotos.clear();
                _currentActivityId = null;
                _isTracking = false;
                _routeToNext = [];
                _routeInfo = null;
              });
              
              // Re-optimize activities
              _optimizeActivities();
              
              // Update route
              _updateRouteToNextActivity();
              
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Row(
                    children: [
                      Icon(Icons.refresh, color: Colors.white),
                      SizedBox(width: 8),
                      Text('Trip restarted! Ready to go again.'),
                    ],
                  ),
                  backgroundColor: AppColors.primary,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
            ),
            child: const Text('Restart', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
  


  Widget _buildEndTripStat(IconData icon, String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.primary, size: 24),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }
}
