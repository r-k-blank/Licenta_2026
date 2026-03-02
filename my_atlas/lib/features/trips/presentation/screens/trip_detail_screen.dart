import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_map/flutter_map.dart';
import '../../../../core/constants/tile_server_config.dart';
import '../../../../core/services/routing_service.dart';
import '../../../../core/services/trip_state_service.dart';
import '../../../../core/services/offline_service.dart';
import 'location_picker_screen.dart';
import 'live_trip_screen.dart';

import '../../../../core/constants/app_colors.dart';
import '../../domain/repositories/trip_repository.dart';
import '../../domain/entities/trip.dart';
import '../../domain/entities/activity.dart';

import 'explore_region_screen.dart';

enum _ItineraryViewMode { timeline, calendar }

class TripDetailScreen extends StatefulWidget {
  final Trip trip;

  const TripDetailScreen({super.key, required this.trip});

  @override
  State<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends State<TripDetailScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  List<Activity> _activities = [];
  bool _isLoading = true;
  late TabController _tabController;
  StreamSubscription<List<Activity>>? _activitiesSubscription;
  _ItineraryViewMode _itineraryViewMode = _ItineraryViewMode.timeline;
  late DateTime _selectedCalendarDay;
  late DateTime _visibleCalendarMonth;
  bool _hasActiveTrip = false;
  bool _isDownloadedOffline = false;
  bool _isDownloading = false;
  double _downloadProgress = 0;
  
  // Budget expenses - stored locally for now
  List<Map<String, dynamic>> _expenses = [];
  
  // Packing items - stored locally for now  
  Map<String, List<Map<String, dynamic>>> _packingItems = {
    'Essentials': [
      {'name': 'Passport / ID', 'packed': false},
      {'name': 'Phone & Charger', 'packed': false},
      {'name': 'Wallet', 'packed': false},
      {'name': 'Travel Insurance', 'packed': false},
    ],
    'Clothing': [
      {'name': 'T-shirts', 'packed': false},
      {'name': 'Pants / Shorts', 'packed': false},
      {'name': 'Underwear', 'packed': false},
      {'name': 'Socks', 'packed': false},
      {'name': 'Jacket', 'packed': false},
    ],
    'Toiletries': [
      {'name': 'Toothbrush', 'packed': false},
      {'name': 'Toothpaste', 'packed': false},
      {'name': 'Deodorant', 'packed': false},
      {'name': 'Shampoo', 'packed': false},
    ],
    'Electronics': [
      {'name': 'Camera', 'packed': false},
      {'name': 'Power Bank', 'packed': false},
      {'name': 'Headphones', 'packed': false},
      {'name': 'Adapters', 'packed': false},
    ],
    'Health': [
      {'name': 'Medications', 'packed': false},
      {'name': 'First Aid Kit', 'packed': false},
      {'name': 'Sunscreen', 'packed': false},
      {'name': 'Hand Sanitizer', 'packed': false},
    ],
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tabController = TabController(length: 4, vsync: this);
    _selectedCalendarDay = _dateOnly(widget.trip.startDate);
    _visibleCalendarMonth = DateTime(
      _selectedCalendarDay.year,
      _selectedCalendarDay.month,
      1,
    );
    _tabController.addListener(() {
      setState(() {}); // Rebuild to show/hide FAB
    });
    _loadActivities();
    _checkActiveTrip();
    _checkOfflineStatus();
  }
  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Refresh offline status when app comes back to foreground
    if (state == AppLifecycleState.resumed) {
      _checkOfflineStatus();
      _checkActiveTrip();
    }
  }
  
  Future<void> _checkActiveTrip() async {
    final savedState = await TripStateService.instance.getActiveTripState();
    if (mounted) {
      setState(() {
        _hasActiveTrip = savedState != null && savedState.tripId == widget.trip.id;
      });
    }
  }
  
  Future<void> _checkOfflineStatus() async {
    final hasOffline = await OfflineService.instance.hasCachedTiles(widget.trip.id);
    if (mounted) {
      setState(() => _isDownloadedOffline = hasOffline);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _activitiesSubscription?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadActivities() async {
    final repo = context.read<TripRepository>();
    _activitiesSubscription?.cancel();
    _activitiesSubscription = repo.getActivities(widget.trip.id).listen((activities) {
      final sortedActivities = [...activities]
        ..sort((a, b) => a.time.compareTo(b.time));
      if (mounted) {
        setState(() {
          _activities = sortedActivities;
          _syncCalendarSelection(sortedActivities);
          _isLoading = false;
        });
      }
    });
  }

  DateTime _dateOnly(DateTime value) => DateTime(value.year, value.month, value.day);

  bool _isSameDate(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  void _syncCalendarSelection(List<Activity> activities) {
    if (activities.isEmpty) return;

    final hasSelectedDayActivity = activities.any(
      (activity) => _isSameDate(activity.time, _selectedCalendarDay),
    );

    if (!hasSelectedDayActivity) {
      _selectedCalendarDay = _dateOnly(activities.first.time);
    }

    _visibleCalendarMonth = DateTime(
      _selectedCalendarDay.year,
      _selectedCalendarDay.month,
      1,
    );
  }

  Map<DateTime, List<Activity>> _groupActivitiesByDate(List<Activity> activities) {
    final groupedActivities = <DateTime, List<Activity>>{};

    for (final activity in activities) {
      final dayKey = _dateOnly(activity.time);
      groupedActivities.putIfAbsent(dayKey, () => []);
      groupedActivities[dayKey]!.add(activity);
    }

    for (final dayActivities in groupedActivities.values) {
      dayActivities.sort((a, b) => a.time.compareTo(b.time));
    }

    return groupedActivities;
  }
  
  Future<void> _startOrResumeTrip() async {
    if (_activities.where((a) => a.latitude != 0).isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add activities with locations first!'),
        ),
      );
      return;
    }
    
    // Check if there's an active trip state for this trip
    final tripStateService = TripStateService.instance;
    final savedState = await tripStateService.getActiveTripState();
    
    if (savedState != null && savedState.tripId == widget.trip.id) {
      // Resume the existing trip
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => LiveTripScreen(
            trip: widget.trip,
            activities: _activities,
            resumeState: savedState,
          ),
        ),
      );
      // Refresh active trip state when returning
      _checkActiveTrip();
    } else if (savedState != null && savedState.tripId != widget.trip.id) {
      // There's a different trip in progress - ask user what to do
      _showDifferentTripDialog(savedState);
    } else {
      // Start fresh
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => LiveTripScreen(
            trip: widget.trip,
            activities: _activities,
          ),
        ),
      );
      // Refresh active trip state when returning
      _checkActiveTrip();
    }
  }
  
  void _showDifferentTripDialog(TripState otherTripState) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.orange),
            SizedBox(width: 8),
            Text('Trip in Progress'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'You have another trip in progress:',
              style: TextStyle(color: Colors.grey[600]),
            ),
            const SizedBox(height: 8),
            Text(
              otherTripState.tripTitle,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            Text(
              '${otherTripState.visitedActivityIds.length} places visited',
              style: TextStyle(color: Colors.grey[600], fontSize: 13),
            ),
            const SizedBox(height: 12),
            const Text('What would you like to do?'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              // Discard old trip and start new one
              await TripStateService.instance.clearTripState();
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => LiveTripScreen(
                    trip: widget.trip,
                    activities: _activities,
                  ),
                ),
              );
            },
            child: const Text('Discard & Start New', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
  
  void _showOfflineDialog() {
    if (_isDownloadedOffline) {
      // Show options: view info or delete
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.cloud_done, color: AppColors.success),
              SizedBox(width: 8),
              Text('Available Offline'),
            ],
          ),
          content: const Text(
            'This trip is ready for offline use. Maps and routes are cached on your device.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await _deleteOfflineData();
              },
              child: const Text('Delete Offline Data', style: TextStyle(color: Colors.red)),
            ),
          ],
        ),
      );
    } else {
      // Show download dialog
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.cloud_download, color: Colors.blue),
              SizedBox(width: 8),
              Text('Download for Offline'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Download maps and routes for this trip to use offline.'),
              const SizedBox(height: 16),
              Text(
                '${_activities.where((a) => a.latitude != 0).length} locations will be cached',
                style: TextStyle(color: Colors.grey[600], fontSize: 13),
              ),
              const SizedBox(height: 8),
              Text(
                'Estimated: ~${_estimateDownloadSize()} MB',
                style: TextStyle(color: Colors.grey[600], fontSize: 13),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _downloadForOffline();
              },
              icon: const Icon(Icons.download, size: 18, color: Colors.white),
              label: const Text('Download', style: TextStyle(color: Colors.white)),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
            ),
          ],
        ),
      );
    }
  }
  
  int _estimateDownloadSize() {
    // Rough estimate: ~50KB per tile, zoom 14-17, ~100 tiles per location
    final locations = _activities.where((a) => a.latitude != 0).length;
    return (locations * 100 * 50 / 1024).round().clamp(5, 100);
  }
  
  Future<void> _downloadForOffline() async {
    if (_activities.isEmpty) return;
    
    setState(() {
      _isDownloading = true;
      _downloadProgress = 0;
    });
    
    try {
      final offlineService = OfflineService.instance;
      await offlineService.initialize();
      await offlineService.initTileCachePath();
      
      // Get bounding box from activities
      final locations = _activities
          .where((a) => a.latitude != 0 && a.longitude != 0)
          .toList();
      
      if (locations.isEmpty) {
        throw Exception('No valid locations');
      }
      
      double minLat = 90, maxLat = -90, minLng = 180, maxLng = -180;
      for (final a in locations) {
        if (a.latitude < minLat) minLat = a.latitude;
        if (a.latitude > maxLat) maxLat = a.latitude;
        if (a.longitude < minLng) minLng = a.longitude;
        if (a.longitude > maxLng) maxLng = a.longitude;
      }
      
      // Add padding
      final latPadding = (maxLat - minLat) * 0.1 + 0.005;
      final lngPadding = (maxLng - minLng) * 0.1 + 0.005;
      
      final northEast = LatLng(maxLat + latPadding, maxLng + lngPadding);
      final southWest = LatLng(minLat - latPadding, minLng - lngPadding);
      
      // 0. Save trip data and activities for offline use
      final activitiesData = _activities.map((a) => {
        'id': a.id,
        'title': a.title,
        'description': a.description,
        'time': a.time.toIso8601String(),
        'type': a.type,
        'latitude': a.latitude,
        'longitude': a.longitude,
        'imageUrl': a.imageUrl,
      }).toList();
      
      await offlineService.saveTripForOffline(
        tripId: widget.trip.id,
        title: widget.trip.title,
        activities: activitiesData,
        northEast: northEast,
        southWest: southWest,
      );
      
      if (mounted) {
        setState(() => _downloadProgress = 0.1);
      }
      
      // 1. Download map tiles
      final tileResult = await offlineService.downloadTilesForArea(
        tripId: widget.trip.id,
        northEast: northEast,
        southWest: southWest,
        zoomLevels: [14, 15, 16],
        onProgress: (downloaded, total) {
          if (mounted) {
            setState(() => _downloadProgress = 0.1 + (downloaded / total * 0.6));
          }
        },
      );
      
      // Update tiles count
      await offlineService.updateTripTilesCount(widget.trip.id, tileResult.downloaded);
      
      // 2. Pre-cache routes
      final locationPoints = locations.map((a) => LatLng(a.latitude, a.longitude)).toList();
      final routesCached = await offlineService.precacheRoutesForTrip(widget.trip.id, locationPoints);
      
      if (mounted) {
        setState(() {
          _downloadProgress = 1.0;
          _isDownloading = false;
          _isDownloadedOffline = true;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.cloud_done, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Trip ready! ${tileResult.downloaded} tiles, $routesCached routes'),
                ),
              ],
            ),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isDownloading = false;
          _downloadProgress = 0;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Download failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
  
  Future<void> _deleteOfflineData() async {
    try {
      await OfflineService.instance.deleteCachedTiles(widget.trip.id);
      
      if (mounted) {
        setState(() => _isDownloadedOffline = false);
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Offline data deleted')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.trip.title,
          style: const TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          // Download for offline button
          Padding(
            padding: const EdgeInsets.only(right: 4.0),
            child: IconButton(
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _isDownloadedOffline 
                      ? AppColors.success.withOpacity(0.1)
                      : Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: _isDownloading
                    ? SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          value: _downloadProgress,
                          strokeWidth: 2,
                          color: Colors.blue,
                        ),
                      )
                    : Icon(
                        _isDownloadedOffline ? Icons.offline_pin : Icons.cloud_download,
                        color: _isDownloadedOffline ? AppColors.success : Colors.blue,
                        size: 22,
                      ),
              ),
              tooltip: _isDownloadedOffline ? 'Available Offline' : 'Download for Offline',
              onPressed: (_isDownloading || _isDownloadedOffline) ? () {
                 if (_isDownloadedOffline) _showOfflineDialog();
              } : () => _showOfflineDialog(),
            ),
          ),
          // Start/Resume Trip button
          Padding(
            padding: const EdgeInsets.only(right: 4.0),
            child: IconButton(
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _hasActiveTrip 
                      ? AppColors.secondary.withOpacity(0.1)
                      : AppColors.success.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  _hasActiveTrip ? Icons.play_circle_outline : Icons.play_arrow,
                  color: _hasActiveTrip ? AppColors.secondary : AppColors.success,
                  size: 22,
                ),
              ),
              tooltip: _hasActiveTrip ? 'Resume Trip' : 'Start Trip',
              onPressed: () => _startOrResumeTrip(),
            ),
          ),
          // Explore button
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: TextButton.icon(
              icon: const Icon(
                Icons.travel_explore,
                color: AppColors.secondary,
                size: 20,
              ),
              label: const Text(
                "Explore",
                style: TextStyle(
                  color: AppColors.secondary,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              style: TextButton.styleFrom(
                backgroundColor: AppColors.secondary.withOpacity(0.1),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        ExploreRegionScreen(trip: widget.trip),
                  ),
                );
              },
            ),
          ),
        ],
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.secondary,
          unselectedLabelColor: Colors.grey,
          indicatorColor: AppColors.secondary,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Itinerary'),
            Tab(text: 'Map'),
            Tab(text: 'Budget'),
            Tab(text: 'Packing'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          _buildItineraryTab(context),
          _buildMapTab(context),
          _buildBudgetTab(context),
          _buildPackingTab(context),
        ],
      ),
      // FAB doar pe Itinerary tab (index 0)
      floatingActionButton: _tabController.index == 0
          ? FloatingActionButton(
              backgroundColor: AppColors.secondary,
              child: const Icon(Icons.add, color: Colors.white),
              onPressed: () => _showAddActivityDialog(context),
            )
          : null,
    );
  }

  Widget _buildBudgetTab(BuildContext context) {
    // Budget categories cu iconuri și culori
    final budgetCategories = [
      {'name': 'Accommodation', 'icon': Icons.hotel, 'color': Colors.blue, 'key': 'accommodation'},
      {'name': 'Transport', 'icon': Icons.directions_car, 'color': Colors.orange, 'key': 'transport'},
      {'name': 'Food & Drinks', 'icon': Icons.restaurant, 'color': Colors.green, 'key': 'food'},
      {'name': 'Activities', 'icon': Icons.local_activity, 'color': Colors.purple, 'key': 'activities'},
      {'name': 'Shopping', 'icon': Icons.shopping_bag, 'color': Colors.pink, 'key': 'shopping'},
      {'name': 'Other', 'icon': Icons.more_horiz, 'color': Colors.grey, 'key': 'other'},
    ];

    // Calculăm totalul pentru fiecare categorie
    double getCategoryTotal(String key) {
      return _expenses
          .where((e) => e['category'] == key)
          .fold(0.0, (sum, e) => sum + (e['amount'] as double));
    }

    final totalBudget = widget.trip.budget;
    final totalSpent = _expenses.fold<double>(0, (sum, e) => sum + (e['amount'] as double));
    final remaining = totalBudget - totalSpent;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Budget overview card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primary, AppColors.primary.withOpacity(0.8)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withOpacity(0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total Budget',
                      style: TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${_expenses.length} expenses',
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '\$${totalBudget.toStringAsFixed(0)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: totalBudget > 0 ? (totalSpent / totalBudget).clamp(0.0, 1.0) : 0,
                    backgroundColor: Colors.white.withOpacity(0.2),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      totalSpent > totalBudget ? Colors.red : AppColors.success,
                    ),
                    minHeight: 8,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildBudgetStat('Spent', '\$${totalSpent.toStringAsFixed(0)}', Colors.white70),
                    _buildBudgetStat('Remaining', '\$${remaining.toStringAsFixed(0)}', 
                      remaining >= 0 ? AppColors.success : Colors.red),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // Add Expense Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _showAddExpenseDialog(context),
              icon: const Icon(Icons.add, color: Colors.white),
              label: const Text('Add Expense', style: TextStyle(color: Colors.white)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.secondary,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(height: 20),
          // Categories header
          const Text(
            'By Category',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.primary),
          ),
          const SizedBox(height: 12),
          // Category cards
          ...budgetCategories.map((cat) {
            final categoryTotal = getCategoryTotal(cat['key'] as String);
            final categoryExpenses = _expenses.where((e) => e['category'] == cat['key']).toList();
            
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.withOpacity(0.1)),
              ),
              child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: (cat['color'] as Color).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(cat['icon'] as IconData, color: cat['color'] as Color, size: 20),
                  ),
                  title: Text(cat['name'] as String, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
                  trailing: Text(
                    '\$${categoryTotal.toStringAsFixed(0)}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: categoryTotal > 0 ? AppColors.primary : Colors.grey,
                    ),
                  ),
                  children: categoryExpenses.isEmpty
                      ? [
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text('No expenses yet', style: TextStyle(color: Colors.grey[500], fontSize: 13)),
                          ),
                        ]
                      : categoryExpenses.map((expense) => ListTile(
                          dense: true,
                          title: Text(expense['description'] as String, style: const TextStyle(fontSize: 13)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('\$${(expense['amount'] as double).toStringAsFixed(0)}',
                                style: const TextStyle(fontWeight: FontWeight.w500)),
                              IconButton(
                                icon: Icon(Icons.close, size: 16, color: Colors.grey[400]),
                                onPressed: () {
                                  setState(() => _expenses.remove(expense));
                                },
                              ),
                            ],
                          ),
                        )).toList(),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  void _showAddExpenseDialog(BuildContext context) {
    final descController = TextEditingController();
    final amountController = TextEditingController();
    String selectedCategory = 'food';

    final categories = [
      {'key': 'accommodation', 'name': 'Accommodation', 'icon': Icons.hotel},
      {'key': 'transport', 'name': 'Transport', 'icon': Icons.directions_car},
      {'key': 'food', 'name': 'Food & Drinks', 'icon': Icons.restaurant},
      {'key': 'activities', 'name': 'Activities', 'icon': Icons.local_activity},
      {'key': 'shopping', 'name': 'Shopping', 'icon': Icons.shopping_bag},
      {'key': 'other', 'name': 'Other', 'icon': Icons.more_horiz},
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 20, right: 20, top: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Add Expense', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 20),
              TextField(
                controller: descController,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  hintText: 'e.g. Dinner at restaurant',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.description),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: amountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Amount',
                  hintText: '0.00',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.attach_money),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Category', style: TextStyle(fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: categories.map((cat) => ChoiceChip(
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(cat['icon'] as IconData, size: 16,
                        color: selectedCategory == cat['key'] ? Colors.white : AppColors.primary),
                      const SizedBox(width: 4),
                      Text(cat['name'] as String, style: TextStyle(fontSize: 12,
                        color: selectedCategory == cat['key'] ? Colors.white : AppColors.primary)),
                    ],
                  ),
                  selected: selectedCategory == cat['key'],
                  selectedColor: AppColors.secondary,
                  onSelected: (selected) {
                    if (selected) setModalState(() => selectedCategory = cat['key'] as String);
                  },
                )).toList(),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    final amount = double.tryParse(amountController.text) ?? 0;
                    if (descController.text.isNotEmpty && amount > 0) {
                      setState(() {
                        _expenses.add({
                          'description': descController.text,
                          'amount': amount,
                          'category': selectedCategory,
                          'date': DateTime.now(),
                        });
                      });
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Expense added!')),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.secondary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('Add Expense', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBudgetStat(String label, String value, Color valueColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white60,
            fontSize: 12,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildPackingTab(BuildContext context) {
    final categoryMeta = {
      'Essentials': {'icon': Icons.star, 'color': Colors.amber},
      'Clothing': {'icon': Icons.checkroom, 'color': Colors.blue},
      'Toiletries': {'icon': Icons.clean_hands, 'color': Colors.teal},
      'Electronics': {'icon': Icons.devices, 'color': Colors.purple},
      'Health': {'icon': Icons.medical_services, 'color': Colors.red},
      'Custom': {'icon': Icons.add_box, 'color': AppColors.secondary},
    };

    // Calculăm totalul de items packed
    int totalItems = 0;
    int packedItems = 0;
    _packingItems.forEach((category, items) {
      totalItems += items.length;
      packedItems += items.where((i) => i['packed'] == true).length;
    });

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.secondary, AppColors.secondary.withOpacity(0.8)],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.luggage, color: Colors.white, size: 32),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Packing List',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'Never forget the essentials',
                        style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    '$packedItems / $totalItems',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Progress bar
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: totalItems > 0 ? packedItems / totalItems : 0,
              backgroundColor: Colors.grey[200],
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.success),
              minHeight: 6,
            ),
          ),
          const SizedBox(height: 16),
          // Categories
          ..._packingItems.entries.map((entry) {
            final categoryName = entry.key;
            final items = entry.value;
            final meta = categoryMeta[categoryName] ?? categoryMeta['Custom']!;
            final categoryPacked = items.where((i) => i['packed'] == true).length;

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.withOpacity(0.1)),
              ),
              child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: (meta['color'] as Color).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(meta['icon'] as IconData, color: meta['color'] as Color, size: 20),
                  ),
                  title: Text(categoryName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                  subtitle: Text(
                    '$categoryPacked / ${items.length} packed',
                    style: TextStyle(fontSize: 12, color: categoryPacked == items.length && items.isNotEmpty
                        ? AppColors.success : Colors.grey[600]),
                  ),
                  children: items.asMap().entries.map((itemEntry) {
                    final index = itemEntry.key;
                    final item = itemEntry.value;
                    return ListTile(
                      dense: true,
                      leading: Checkbox(
                        value: item['packed'] as bool,
                        onChanged: (val) {
                          setState(() {
                            _packingItems[categoryName]![index]['packed'] = val ?? false;
                          });
                        },
                        activeColor: AppColors.success,
                      ),
                      title: Text(
                        item['name'] as String,
                        style: TextStyle(
                          fontSize: 14,
                          decoration: item['packed'] == true ? TextDecoration.lineThrough : null,
                          color: item['packed'] == true ? Colors.grey : Colors.black,
                        ),
                      ),
                      trailing: IconButton(
                        icon: Icon(Icons.close, size: 18, color: Colors.grey[400]),
                        onPressed: () {
                          setState(() {
                            _packingItems[categoryName]!.removeAt(index);
                          });
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
            );
          }),
          const SizedBox(height: 16),
          // Add custom item button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _showAddPackingItemDialog(context),
              icon: const Icon(Icons.add, color: Colors.white),
              label: const Text('Add Item', style: TextStyle(color: Colors.white)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.secondary,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showAddPackingItemDialog(BuildContext context) {
    final itemController = TextEditingController();
    String selectedCategory = 'Essentials';
    final categories = _packingItems.keys.toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 20, right: 20, top: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Add Packing Item', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 20),
              TextField(
                controller: itemController,
                decoration: const InputDecoration(
                  labelText: 'Item name',
                  hintText: 'e.g. Sunglasses',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.luggage),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Category', style: TextStyle(fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: categories.map((cat) => ChoiceChip(
                  label: Text(cat, style: TextStyle(fontSize: 13,
                    color: selectedCategory == cat ? Colors.white : AppColors.primary)),
                  selected: selectedCategory == cat,
                  selectedColor: AppColors.secondary,
                  onSelected: (selected) {
                    if (selected) setModalState(() => selectedCategory = cat);
                  },
                )).toList(),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    if (itemController.text.isNotEmpty) {
                      setState(() {
                        _packingItems[selectedCategory]!.add({
                          'name': itemController.text,
                          'packed': false,
                        });
                      });
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Item added!')),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.secondary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('Add Item', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPackingItem(String item) {
    return ListTile(
      dense: true,
      leading: Checkbox(
        value: false,
        onChanged: (val) {},
        activeColor: AppColors.secondary,
      ),
      title: Text(item, style: const TextStyle(fontSize: 14)),
      trailing: IconButton(
        icon: Icon(Icons.close, size: 18, color: Colors.grey[400]),
        onPressed: () {},
      ),
    );
  }

  Widget _buildItineraryTab(BuildContext context) {
    final repo = context.read<TripRepository>();

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_activities.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.secondary.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.calendar_today_outlined,
                size: 48,
                color: AppColors.secondary.withOpacity(0.5),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              "No activities yet",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Tap + to add your first activity",
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      );
    }

    final groupedActivities = _groupActivitiesByDate(_activities);
    final sortedDays = groupedActivities.keys.toList()..sort();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: const Text('Timeline'),
                  selected: _itineraryViewMode == _ItineraryViewMode.timeline,
                  selectedColor: AppColors.secondary.withOpacity(0.15),
                  labelStyle: TextStyle(
                    color: _itineraryViewMode == _ItineraryViewMode.timeline
                        ? AppColors.secondary
                        : Colors.grey[700],
                    fontWeight: FontWeight.w600,
                  ),
                  side: BorderSide(
                    color: _itineraryViewMode == _ItineraryViewMode.timeline
                        ? AppColors.secondary
                        : Colors.grey.withOpacity(0.3),
                  ),
                  onSelected: (_) {
                    setState(() => _itineraryViewMode = _ItineraryViewMode.timeline);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  label: const Text('Calendar'),
                  selected: _itineraryViewMode == _ItineraryViewMode.calendar,
                  selectedColor: AppColors.secondary.withOpacity(0.15),
                  labelStyle: TextStyle(
                    color: _itineraryViewMode == _ItineraryViewMode.calendar
                        ? AppColors.secondary
                        : Colors.grey[700],
                    fontWeight: FontWeight.w600,
                  ),
                  side: BorderSide(
                    color: _itineraryViewMode == _ItineraryViewMode.calendar
                        ? AppColors.secondary
                        : Colors.grey.withOpacity(0.3),
                  ),
                  onSelected: (_) {
                    setState(() => _itineraryViewMode = _ItineraryViewMode.calendar);
                  },
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: _itineraryViewMode == _ItineraryViewMode.timeline
                ? _buildTimelineItinerary(
                    context,
                    repo,
                    groupedActivities,
                    sortedDays,
                  )
                : _buildCalendarItinerary(context, repo, groupedActivities),
          ),
        ),
      ],
    );
  }

  Widget _buildTimelineItinerary(
    BuildContext context,
    TripRepository repo,
    Map<DateTime, List<Activity>> groupedActivities,
    List<DateTime> sortedDays,
  ) {
    return ListView.builder(
      key: const ValueKey('timeline_itinerary'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: sortedDays.length,
      itemBuilder: (context, dayIndex) {
        final dayDate = sortedDays[dayIndex];
        final dayActivities = groupedActivities[dayDate]!;
        final dayNumber = dayIndex + 1;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 8, bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.primary,
                    AppColors.primary.withOpacity(0.8),
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Day $dayNumber',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          DateFormat('EEEE').format(dayDate),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          DateFormat('d MMMM yyyy').format(dayDate),
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.8),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${dayActivities.length} ${dayActivities.length == 1 ? 'activity' : 'activities'}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ...dayActivities.asMap().entries.map((entry) {
              final index = entry.key;
              final activity = entry.value;
              final isLast = index == dayActivities.length - 1;

              return _buildCompactActivityCard(
                context,
                activity,
                index + 1,
                isLast,
                repo,
              );
            }),
            if (dayIndex < sortedDays.length - 1) const SizedBox(height: 8),
          ],
        );
      },
    );
  }

  Widget _buildCalendarItinerary(
    BuildContext context,
    TripRepository repo,
    Map<DateTime, List<Activity>> groupedActivities,
  ) {
    final monthStart = DateTime(
      _visibleCalendarMonth.year,
      _visibleCalendarMonth.month,
      1,
    );
    final gridStart = monthStart.subtract(Duration(days: monthStart.weekday - 1));
    final visibleDays = List.generate(
      42,
      (index) => gridStart.add(Duration(days: index)),
    );
    final selectedDayActivities = groupedActivities[_selectedCalendarDay] ?? [];

    return ListView(
      key: const ValueKey('calendar_itinerary'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              IconButton(
                onPressed: () {
                  setState(() {
                    _visibleCalendarMonth = DateTime(
                      _visibleCalendarMonth.year,
                      _visibleCalendarMonth.month - 1,
                      1,
                    );
                  });
                },
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  DateFormat('MMMM yyyy').format(monthStart),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: AppColors.primary,
                  ),
                ),
              ),
              IconButton(
                onPressed: () {
                  setState(() {
                    _visibleCalendarMonth = DateTime(
                      _visibleCalendarMonth.year,
                      _visibleCalendarMonth.month + 1,
                      1,
                    );
                  });
                },
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: const [
                    Expanded(
                      child: Center(
                        child: Text(
                          'Mon',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          'Tue',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          'Wed',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          'Thu',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          'Fri',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          'Sat',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          'Sun',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                itemCount: visibleDays.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: 0.9,
                ),
                itemBuilder: (context, index) {
                  final day = visibleDays[index];
                  final dayKey = _dateOnly(day);
                  final activityCount = groupedActivities[dayKey]?.length ?? 0;
                  final isSelected = _isSameDate(day, _selectedCalendarDay);
                  final isToday = _isSameDate(day, DateTime.now());
                  final isCurrentMonth =
                      day.month == monthStart.month && day.year == monthStart.year;

                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedCalendarDay = dayKey;
                        _visibleCalendarMonth = DateTime(day.year, day.month, 1);
                      });
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.secondary.withOpacity(0.18)
                            : isToday
                                ? AppColors.primary.withOpacity(0.08)
                                : Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.secondary
                              : isToday
                                  ? AppColors.primary.withOpacity(0.5)
                                  : Colors.grey.withOpacity(0.2),
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '${day.day}',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: isCurrentMonth
                                  ? AppColors.primary
                                  : Colors.grey.withOpacity(0.5),
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (activityCount > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.secondary
                                    : AppColors.success.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '$activityCount',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: isSelected
                                      ? Colors.white
                                      : AppColors.success,
                                ),
                              ),
                            )
                          else
                            const SizedBox(height: 14),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.06),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(Icons.event, color: AppColors.primary.withOpacity(0.8), size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  DateFormat('EEEE, d MMMM yyyy').format(_selectedCalendarDay),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
              Text(
                '${selectedDayActivities.length} ${selectedDayActivities.length == 1 ? 'activity' : 'activities'}',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[700],
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (selectedDayActivities.isEmpty)
          Container(
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.withOpacity(0.2)),
            ),
            child: Row(
              children: [
                Icon(Icons.event_busy, color: Colors.grey[500], size: 18),
                const SizedBox(width: 8),
                Text(
                  'No activities for this day',
                  style: TextStyle(color: Colors.grey[700]),
                ),
              ],
            ),
          )
        else
          ...selectedDayActivities.asMap().entries.map((entry) {
            final index = entry.key;
            final activity = entry.value;
            final isLast = index == selectedDayActivities.length - 1;
            return _buildCompactActivityCard(
              context,
              activity,
              index + 1,
              isLast,
              repo,
            );
          }),
      ],
    );
  }

  Widget _buildCompactActivityCard(
    BuildContext context,
    Activity activity,
    int orderNum,
    bool isLast,
    TripRepository repo,
  ) {
    return Padding(
      padding: const EdgeInsets.only(left: 8, bottom: 8),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Timeline indicator
            Column(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppColors.secondary,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.secondary.withOpacity(0.3),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      '$orderNum',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.secondary.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            // Activity card
            Expanded(
              child: GestureDetector(
                onTap: () => _showEditActivityDialog(context, activity),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.grey.withOpacity(0.1),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      // Time badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          DateFormat('HH:mm').format(activity.time),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Activity info
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              activity.title,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (activity.latitude != 0 && activity.longitude != 0)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.location_on,
                                      size: 12,
                                      color: AppColors.success,
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      'Location set',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.success,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      // Type icon
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: _getColorForType(activity.type).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Icon(
                          _getIconForType(activity.type),
                          color: _getColorForType(activity.type),
                          size: 16,
                        ),
                      ),
                      // Actions
                      PopupMenuButton<String>(
                        padding: EdgeInsets.zero,
                        icon: Icon(
                          Icons.more_vert,
                          color: Colors.grey[400],
                          size: 20,
                        ),
                        itemBuilder: (context) => [
                          const PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit_outlined, size: 18),
                                SizedBox(width: 8),
                                Text('Edit'),
                              ],
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(Icons.delete_outline, size: 18, color: Colors.red),
                                SizedBox(width: 8),
                                Text('Delete', style: TextStyle(color: Colors.red)),
                              ],
                            ),
                          ),
                        ],
                        onSelected: (value) {
                          if (value == 'edit') {
                            _showEditActivityDialog(context, activity);
                          } else if (value == 'delete') {
                            repo.deleteActivity(widget.trip.id, activity.id);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Activity removed')),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getColorForType(String type) {
    switch (type) {
      case 'food':
        return Colors.orange;
      case 'museum':
        return Colors.purple;
      case 'transport':
        return Colors.blue;
      default:
        return AppColors.secondary;
    }
  }

  Widget _buildMapTab(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final activitiesWithLocation = _activities
        .where((a) => a.latitude != 0 && a.longitude != 0)
        .toList();

    if (activitiesWithLocation.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.map_outlined,
                size: 48,
                color: AppColors.primary.withOpacity(0.5),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              "No locations yet",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Add locations to activities to see your route",
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      );
    }

    final points = activitiesWithLocation
        .map((a) => LatLng(a.latitude, a.longitude))
        .toList();

    // Calculăm bounds pentru a vedea toate punctele
    double minLat = points.map((p) => p.latitude).reduce((a, b) => a < b ? a : b);
    double maxLat = points.map((p) => p.latitude).reduce((a, b) => a > b ? a : b);
    double minLng = points.map((p) => p.longitude).reduce((a, b) => a < b ? a : b);
    double maxLng = points.map((p) => p.longitude).reduce((a, b) => a > b ? a : b);
    
    final center = LatLng(
      (minLat + maxLat) / 2,
      (minLng + maxLng) / 2,
    );

    final routingService = RoutingService();

    return FutureBuilder<List<LatLng>>(
      future: routingService.getRoute(points),
      builder: (context, routeSnapshot) {
        final routePoints = routeSnapshot.data ?? [];

        return Stack(
          children: [
            FlutterMap(
              options: MapOptions(
                initialCenter: center,
                initialZoom: points.length == 1 ? 14.0 : 12.0,
              ),
              children: [
                TileLayer(
                  urlTemplate: TileServerConfig.rasterTileUrlTemplate,
                  userAgentPackageName: 'com.r_k_blank.my_atlas',
                ),
                if (routePoints.isNotEmpty)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: routePoints,
                        strokeWidth: 4.0,
                        color: AppColors.secondary.withOpacity(0.8),
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: activitiesWithLocation.asMap().entries.map((entry) {
                    final index = entry.key;
                    final activity = entry.value;
                    return Marker(
                      point: LatLng(activity.latitude, activity.longitude),
                      width: 36,
                      height: 36,
                      child: GestureDetector(
                        onTap: () => _showActivityInfoDialog(context, activity, index + 1),
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.secondary,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.2),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              '${index + 1}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
            // Legend card
            Positioned(
              bottom: 16,
              left: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.route, size: 16, color: AppColors.secondary),
                        const SizedBox(width: 8),
                        Text(
                          '${activitiesWithLocation.length} stops',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'Tap markers for details',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showActivityInfoDialog(BuildContext context, Activity activity, int orderNum) {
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
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.secondary,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      '$orderNum',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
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
                        DateFormat('EEEE, d MMM • HH:mm').format(activity.time),
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _getColorForType(activity.type).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    _getIconForType(activity.type),
                    color: _getColorForType(activity.type),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _showEditActivityDialog(context, activity);
                    },
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.secondary,
                    ),
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close, color: Colors.white),
                    label: const Text('Close', style: TextStyle(color: Colors.white)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  IconData _getIconForType(String type) {
    switch (type) {
      case 'food':
        return Icons.restaurant;
      case 'museum':
        return Icons.museum;
      case 'transport':
        return Icons.directions_bus;
      default:
        return Icons.place;
    }
  }

  // --- DIALOG PENTRU EDITARE ACTIVITATE ---
  void _showEditActivityDialog(BuildContext context, Activity activity) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return _EditActivityForm(
          tripId: widget.trip.id,
          activity: activity,
          onActivityUpdated: () => Navigator.pop(ctx),
        );
      },
    );
  }

  // --- MODAL CU 2 TAB-URI: MANUAL & WISHLIST ---
  void _showAddActivityDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return DefaultTabController(
          length: 2,
          child: Container(
            height: MediaQuery.of(context).size.height * 0.7,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const TabBar(
                  labelColor: AppColors.primary,
                  indicatorColor: AppColors.secondary,
                  tabs: [
                    Tab(text: "Manual"),
                    Tab(text: "From Wishlist ❤️"),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: TabBarView(
                    children: [
                      // TAB 1: FORMULAR MANUAL
                      _ManualActivityForm(
                        tripId: widget.trip.id,
                        initialDate: _selectedCalendarDay,
                        onActivityAdded: () => Navigator.pop(ctx),
                      ),

                      // TAB 2: LISTA DE DORINȚE
                      _buildWishlistSelector(ctx, context),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildWishlistSelector(BuildContext ctx, BuildContext mainContext) {
    final repo = mainContext.read<TripRepository>();

    return FutureBuilder<void>(
      // Forțăm încărcarea wishlist-ului
      future: Future.delayed(Duration.zero),
      builder: (context, _) {
        return StreamBuilder<List<Activity>>(
          stream: repo.getWishlist(),
          builder: (context, snapshot) {
            // Arătăm loading dacă nu avem date încă
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            if (!snapshot.hasData || snapshot.data!.isEmpty) {
              return const Center(child: Text("Your wishlist is empty."));
            }

            final wishlist = snapshot.data!;

            return ListView.builder(
              itemCount: wishlist.length,
              itemBuilder: (context, index) {
                final item = wishlist[index];
                return ListTile(
                  leading: const Icon(Icons.bookmark, color: Colors.red),
                  title: Text(
                    item.title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(item.type),
                  trailing: IconButton(
                    icon: const Icon(
                      Icons.add_circle,
                      color: AppColors.success,
                    ),
                    onPressed: () {
                      final now = DateTime.now();
                      // Adăugăm item-ul din wishlist în excursie
                      final activity = Activity(
                        id: '', // ID nou
                        title: item.title,
                        time: DateTime(
                          _selectedCalendarDay.year,
                          _selectedCalendarDay.month,
                          _selectedCalendarDay.day,
                          now.hour,
                          now.minute,
                        ),
                        type: item.type,
                        latitude: item.latitude,
                        longitude: item.longitude,
                      );

                      mainContext.read<TripRepository>().addActivity(
                        widget.trip.id,
                        activity,
                      );
                      Navigator.pop(ctx);

                      ScaffoldMessenger.of(mainContext).showSnackBar(
                        SnackBar(content: Text("Added ${item.title} to trip!")),
                      );
                    },
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

/// Widget stateful pentru formularul manual de adăugare activitate
/// Menține starea corect când se navighează la LocationPickerScreen
class _ManualActivityForm extends StatefulWidget {
  final String tripId;
  final DateTime initialDate;
  final VoidCallback onActivityAdded;

  const _ManualActivityForm({
    required this.tripId,
    required this.initialDate,
    required this.onActivityAdded,
  });

  @override
  State<_ManualActivityForm> createState() => _ManualActivityFormState();
}

class _ManualActivityFormState extends State<_ManualActivityForm> {
  final _titleController = TextEditingController();
  late DateTime _selectedDate;
  TimeOfDay _selectedTime = TimeOfDay.now();
  String _selectedType = 'other';
  LatLng? _pickedLocation;

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime(
      widget.initialDate.year,
      widget.initialDate.month,
      widget.initialDate.day,
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 20),
          TextField(
            controller: _titleController,
            decoration: const InputDecoration(
              labelText: 'Activity Name',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.edit),
            ),
          ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text("Date: ${DateFormat('d MMM yyyy').format(_selectedDate)}"),
            leading: const Icon(Icons.calendar_today),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _selectedDate,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (picked != null) {
                setState(() {
                  _selectedDate = DateTime(picked.year, picked.month, picked.day);
                });
              }
            },
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text("Time: ${_selectedTime.format(context)}"),
                  leading: const Icon(Icons.access_time),
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: _selectedTime,
                    );
                    if (picked != null) {
                      setState(() => _selectedTime = picked);
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              DropdownButton<String>(
                value: _selectedType,
                items: const [
                  DropdownMenuItem(value: 'other', child: Icon(Icons.place)),
                  DropdownMenuItem(
                    value: 'food',
                    child: Icon(Icons.restaurant),
                  ),
                  DropdownMenuItem(value: 'museum', child: Icon(Icons.museum)),
                ],
                onChanged: (val) => setState(() => _selectedType = val!),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.map,
              color: _pickedLocation == null ? Colors.grey : AppColors.success,
            ),
            title: Text(
              _pickedLocation == null
                  ? "Pick Location on Map"
                  : "Location Selected ✅",
              style: TextStyle(
                color: _pickedLocation == null
                    ? Colors.black
                    : AppColors.success,
                fontWeight: FontWeight.bold,
              ),
            ),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const LocationPickerScreen(),
                ),
              );
              if (result != null && result is LatLng) {
                setState(() => _pickedLocation = result);
              }
            },
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.secondary,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            onPressed: _submitActivity,
            child: const Text(
              'Add Activity',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _submitActivity() {
    if (_titleController.text.isNotEmpty) {
      final activityDate = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

      final activity = Activity(
        id: '',
        title: _titleController.text,
        time: activityDate,
        type: _selectedType,
        latitude: _pickedLocation?.latitude ?? 0.0,
        longitude: _pickedLocation?.longitude ?? 0.0,
      );

      context.read<TripRepository>().addActivity(widget.tripId, activity);

      widget.onActivityAdded();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Added ${activity.title} to trip!")),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter an activity name")),
      );
    }
  }
}

/// Widget stateful pentru editarea unei activități existente
class _EditActivityForm extends StatefulWidget {
  final String tripId;
  final Activity activity;
  final VoidCallback onActivityUpdated;

  const _EditActivityForm({
    required this.tripId,
    required this.activity,
    required this.onActivityUpdated,
  });

  @override
  State<_EditActivityForm> createState() => _EditActivityFormState();
}

class _EditActivityFormState extends State<_EditActivityForm> {
  late final TextEditingController _titleController;
  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  late String _selectedType;
  LatLng? _pickedLocation;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.activity.title);
    _selectedDate = DateTime(
      widget.activity.time.year,
      widget.activity.time.month,
      widget.activity.time.day,
    );
    _selectedTime = TimeOfDay(
      hour: widget.activity.time.hour,
      minute: widget.activity.time.minute,
    );
    _selectedType = widget.activity.type;
    if (widget.activity.latitude != 0 && widget.activity.longitude != 0) {
      _pickedLocation = LatLng(
        widget.activity.latitude,
        widget.activity.longitude,
      );
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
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
            const Text(
              "Edit Activity",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Activity Name',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.edit),
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text("Date: ${DateFormat('d MMM yyyy').format(_selectedDate)}"),
              leading: const Icon(Icons.calendar_today),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _selectedDate,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );
                if (picked != null) {
                  setState(() {
                    _selectedDate = DateTime(picked.year, picked.month, picked.day);
                  });
                }
              },
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text("Time: ${_selectedTime.format(context)}"),
                    leading: const Icon(Icons.access_time),
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: _selectedTime,
                      );
                      if (picked != null) {
                        setState(() => _selectedTime = picked);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                DropdownButton<String>(
                  value: _selectedType,
                  items: const [
                    DropdownMenuItem(value: 'other', child: Icon(Icons.place)),
                    DropdownMenuItem(
                      value: 'food',
                      child: Icon(Icons.restaurant),
                    ),
                    DropdownMenuItem(
                      value: 'museum',
                      child: Icon(Icons.museum),
                    ),
                    DropdownMenuItem(
                      value: 'transport',
                      child: Icon(Icons.directions_bus),
                    ),
                  ],
                  onChanged: (val) => setState(() => _selectedType = val!),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.map,
                color: _pickedLocation == null
                    ? Colors.grey
                    : AppColors.success,
              ),
              title: Text(
                _pickedLocation == null
                    ? "Pick Location on Map"
                    : "Location Selected ✅",
                style: TextStyle(
                  color: _pickedLocation == null
                      ? Colors.black
                      : AppColors.success,
                  fontWeight: FontWeight.bold,
                ),
              ),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        LocationPickerScreen(initialLocation: _pickedLocation),
                  ),
                );
                if (result != null && result is LatLng) {
                  setState(() => _pickedLocation = result);
                }
              },
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.secondary,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              onPressed: _submitEdit,
              child: const Text(
                'Save Changes',
                style: TextStyle(color: Colors.white),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  void _submitEdit() {
    if (_titleController.text.isNotEmpty) {
      final activityDate = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

      context.read<TripRepository>().updateActivity(
        widget.tripId,
        widget.activity.id,
        title: _titleController.text,
        time: activityDate,
        type: _selectedType,
        latitude: _pickedLocation?.latitude,
        longitude: _pickedLocation?.longitude,
      );

      widget.onActivityUpdated();

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Activity updated!")));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter an activity name")),
      );
    }
  }
}
