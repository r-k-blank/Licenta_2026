import 'package:flutter/material.dart';
import 'package:my_atlas/core/constants/app_colors.dart';
import 'package:my_atlas/core/services/trip_state_service.dart';
import 'package:my_atlas/features/discover/presentation/screens/discover_screen.dart';
import 'package:my_atlas/features/social/presentation/screens/community_feed_screen.dart';
import 'package:my_atlas/features/social/presentation/screens/profile_screen.dart';
import 'package:my_atlas/features/trips/presentation/screens/trips_list_screen.dart';
import 'package:my_atlas/features/trips/presentation/screens/live_trip_screen.dart';
import 'package:my_atlas/features/trips/domain/entities/activity.dart';
import 'package:my_atlas/features/trips/domain/entities/trip.dart';


class MainNavigation extends StatefulWidget {
  const MainNavigation({Key? key}) : super(key: key);

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 0;
  bool _checkingActiveTrip = true;

  final List<Widget> _screens = const [
    DiscoverScreen(),
    TripsListScreen(),
    CommunityFeedScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _checkForActiveTrip();
  }
  
  Future<void> _checkForActiveTrip() async {
    final tripStateService = TripStateService.instance;
    final state = await tripStateService.getActiveTripState();
    
    setState(() => _checkingActiveTrip = false);
    
    // Only show resume if there's actual progress (visited places or was tracking)
    if (state != null && mounted) {
      final hasProgress = state.visitedActivityIds.isNotEmpty || state.isTracking;
      if (hasProgress) {
        _showResumeDialog(state);
      } else {
        // No progress, clear the stale state
        await tripStateService.clearTripState();
      }
    }
  }
  
  void _showResumeDialog(TripState state) {
    showDialog(
      context: context,
      barrierDismissible: false,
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
              child: const Icon(Icons.restore, color: AppColors.secondary),
            ),
            const SizedBox(width: 12),
            const Text('Resume Trip?'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              state.tripTitle,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              '${state.visitedActivityIds.length}/${state.activities.length} places visited',
              style: TextStyle(color: Colors.grey[600]),
            ),
            const SizedBox(height: 4),
            Text(
              'Last active: ${_formatLastActive(state.lastUpdated)}',
              style: TextStyle(color: Colors.grey[600], fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await TripStateService.instance.clearTripState();
            },
            child: const Text('Discard'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _resumeTrip(state);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.secondary,
            ),
            child: const Text('Resume', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
  
  String _formatLastActive(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes} min ago';
    } else if (diff.inHours < 24) {
      return '${diff.inHours} hours ago';
    } else {
      return '${diff.inDays} days ago';
    }
  }
  
  void _resumeTrip(TripState state) {
    // Convert ActivityData back to Activity
    final activities = state.activities.map((a) => Activity(
      id: a.id,
      title: a.title,
      latitude: a.latitude,
      longitude: a.longitude,
      time: DateTime.now(), // Placeholder
      description: '',
      type: 'visit',
    )).toList();
    
    // Create minimal Trip object
    final trip = Trip(
      id: state.tripId,
      title: state.tripTitle,
      startDate: state.startedAt,
      imageUrl: '',
      budget: 0.0,
    );
    
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LiveTripScreen(
          trip: trip,
          activities: activities,
          resumeState: state,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_currentIndex],
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
            ),
          ],
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) => setState(() => _currentIndex = index),
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          selectedItemColor: AppColors.secondary,
          unselectedItemColor: Colors.grey,
          selectedFontSize: 12,
          unselectedFontSize: 12,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.explore),
              label: 'Discover',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.map),
              label: 'Trips',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.people),
              label: 'Community',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}