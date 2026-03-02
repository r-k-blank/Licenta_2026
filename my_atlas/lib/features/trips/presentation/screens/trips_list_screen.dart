import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart'; // Pentru formatarea datei
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/connectivity_service.dart';
import '../../../../core/services/offline_service.dart';
import '../../domain/entities/trip.dart';
import '../bloc/trip_bloc.dart';
import '../bloc/trip_event.dart';
import '../bloc/trip_state.dart';
import '../widgets/trip_card.dart';
import 'trip_detail_screen.dart'; // Asigură-te că ai fișierul ăsta, chiar și gol
import 'ai_trip_planner_screen.dart';
import 'live_trip_screen.dart';
import '../../domain/entities/activity.dart';

class TripsListScreen extends StatefulWidget {
  const TripsListScreen({super.key});

  @override
  State<TripsListScreen> createState() => _TripsListScreenState();
}

class _TripsListScreenState extends State<TripsListScreen> {
  List<DownloadedTrip> _downloadedTrips = [];
  bool _isOffline = false;
  
  @override
  void initState() {
    super.initState();
    _loadDownloadedTrips();
    _isOffline = !ConnectivityService.instance.isOnline;
    
    // Listen for connectivity changes
    ConnectivityService.instance.connectivityStream.listen((isOnline) {
      if (mounted) {
        setState(() => _isOffline = !isOnline);
      }
    });
  }
  
  Future<void> _loadDownloadedTrips() async {
    final trips = await OfflineService.instance.getDownloadedTrips();
    if (mounted) {
      setState(() => _downloadedTrips = trips);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Text(
              'My Journeys',
              style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
            ),
            if (_isOffline) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.orange.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.cloud_off, size: 14, color: Colors.orange),
                    SizedBox(width: 4),
                    Text('Offline', style: TextStyle(fontSize: 12, color: Colors.orange)),
                  ],
                ),
              ),
            ],
          ],
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        actions: [
          // Buton AI Trip Planner
          Container(
            margin: const EdgeInsets.only(right: 8),
            child: IconButton(
              icon: const Text('🤖', style: TextStyle(fontSize: 24)),
              tooltip: 'AI Trip Planner',
              onPressed: _isOffline ? null : () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const AiTripPlannerScreen(),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      body: _isOffline ? _buildOfflineContent() : _buildOnlineContent(),
      
      // Butonul plutitor (+) - disabled when offline
      floatingActionButton: _isOffline ? null : FloatingActionButton(
        backgroundColor: AppColors.secondary,
        child: const Icon(Icons.add, color: Colors.white),
        onPressed: () => _showAddTripDialog(context),
      ),
    );
  }
  
  // Content when offline - show downloaded trips only
  Widget _buildOfflineContent() {
    if (_downloadedTrips.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.cloud_off, size: 80, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            const Text(
              "You're Offline",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              "No trips downloaded for offline use.\nConnect to internet and download a trip first.",
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }
    
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _downloadedTrips.length + 1, // +1 for header
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                const Icon(Icons.download_done, color: AppColors.success),
                const SizedBox(width: 8),
                Text(
                  'Downloaded Trips (${_downloadedTrips.length})',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.success,
                  ),
                ),
              ],
            ),
          );
        }
        
        final downloadedTrip = _downloadedTrips[index - 1];
        return _buildDownloadedTripCard(downloadedTrip);
      },
    );
  }
  
  Widget _buildDownloadedTripCard(DownloadedTrip downloadedTrip) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _startOfflineTrip(downloadedTrip),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.map, color: AppColors.primary, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      downloadedTrip.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${downloadedTrip.activities.length} activities • ${downloadedTrip.tilesCount} tiles',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    Text(
                      'Downloaded ${DateFormat('d MMM').format(downloadedTrip.downloadedAt)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow,
                  color: AppColors.success,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  void _startOfflineTrip(DownloadedTrip downloadedTrip) {
    // Debug logging
    print('🔍 Starting offline trip: ${downloadedTrip.title}');
    print('🔍 Activities count: ${downloadedTrip.activities.length}');
    print('🔍 Activities data: ${downloadedTrip.activities}');
    
    // Convert downloaded activities to Activity objects
    final activities = downloadedTrip.activities.map((a) {
      print('🔍 Processing activity: $a');
      return Activity(
        id: a['id']?.toString() ?? '',
        title: a['title']?.toString() ?? '',
        description: a['description']?.toString(),
        time: DateTime.tryParse(a['time']?.toString() ?? '') ?? DateTime.now(),
        type: a['type']?.toString() ?? 'other',
        latitude: _toDouble(a['latitude']),
        longitude: _toDouble(a['longitude']),
        imageUrl: a['imageUrl']?.toString(),
      );
    }).toList();
    
    print('🔍 Converted activities count: ${activities.length}');
    
    // Create a Trip object for LiveTripScreen
    final trip = Trip(
      id: downloadedTrip.tripId,
      title: downloadedTrip.title,
      startDate: downloadedTrip.downloadedAt,
      imageUrl: '', // No image for offline trips
      budget: 0,
    );
    
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LiveTripScreen(
          trip: trip,
          activities: activities,
        ),
      ),
    );
  }
  
  double _toDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }
  
  // Original online content
  Widget _buildOnlineContent() {
    return BlocBuilder<TripBloc, TripState>(
      builder: (context, state) {
        // CAZ 1: Se încarcă
        if (state is TripLoading) {
          return const Center(child: CircularProgressIndicator());
        }
        
        // CAZ 2: Eroare
        if (state is TripError) {
          return Center(child: Text('Error: ${state.message}'));
        }

        // CAZ 3: Avem date (sau lista e goală)
        if (state is TripLoaded) {
          if (state.trips.isEmpty && _downloadedTrips.isEmpty) {
            return _buildEmptyState(context);
          }
          
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: state.trips.length + (_downloadedTrips.isNotEmpty ? 1 : 0),
            itemBuilder: (context, index) {
              // Show downloaded trips section at top if any
              if (_downloadedTrips.isNotEmpty && index == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          const Icon(Icons.download_done, color: AppColors.success, size: 18),
                          const SizedBox(width: 4),
                          Text(
                            '${_downloadedTrips.length} trip(s) available offline',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(),
                    const SizedBox(height: 8),
                  ],
                );
              }
              
              final tripIndex = _downloadedTrips.isNotEmpty ? index - 1 : index;
              final trip = state.trips[tripIndex];
              final isDownloaded = _downloadedTrips.any((d) => d.tripId == trip.id);
              
              return TripCard(
                title: trip.title,
                date: DateFormat('d MMM yyyy').format(trip.startDate),
                budget: "€${trip.budget.toStringAsFixed(0)}",
                imageUrl: trip.imageUrl,
                isDownloaded: isDownloaded,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => TripDetailScreen(trip: trip),
                    ),
                  );
                },
                onDelete: () {
                  context.read<TripBloc>().add(DeleteTripPressed(trip.id));
                },
              );
            },
          );
        }

        return const SizedBox.shrink();
      },
    );
  }

  // Widget pentru când nu ai nicio excursie
  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.flight_takeoff, size: 80, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          const Text(
            "Ready for takeoff?",
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text("Add your first trip to start planning."),
          const SizedBox(height: 24),
          // Buton AI Planner
          OutlinedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AiTripPlannerScreen(),
                ),
              );
            },
            icon: const Text('🤖', style: TextStyle(fontSize: 18)),
            label: const Text('Let AI plan for you'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }

  // Formularul de adăugare (Bottom Sheet)
  void _showAddTripDialog(BuildContext context) {
    final titleController = TextEditingController();
    final budgetController = TextEditingController();
    DateTime selectedDate = DateTime.now();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true, // Ca să nu fie acoperit de tastatură
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          left: 20,
          right: 20,
          top: 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'New Adventure',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            TextField(
              controller: titleController,
              decoration: const InputDecoration(
                labelText: 'Destination / Title',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.place),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: budgetController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Total Budget (€)',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.euro),
              ),
            ),
            const SizedBox(height: 16),
            // Selector de Dată Simplu
            StatefulBuilder(
              builder: (context, setState) => ListTile(
                title: Text("Start Date: ${DateFormat('d MMM yyyy').format(selectedDate)}"),
                trailing: const Icon(Icons.calendar_today),
                shape: RoundedRectangleBorder(
                    side: const BorderSide(color: Colors.grey),
                    borderRadius: BorderRadius.circular(4)),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: selectedDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) {
                    setState(() => selectedDate = picked);
                  }
                },
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.secondary,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              onPressed: () {
                if (titleController.text.isNotEmpty) {
                  // 🔥 TRIMITERE EVENIMENT CĂTRE BLOC
                  // Observă cum folosim contextul PĂRINTE (context, nu ctx) pentru a găsi BLoC-ul
                  context.read<TripBloc>().add(
                    AddTripPressed(
                      titleController.text,
                      selectedDate,
                      double.tryParse(budgetController.text) ?? 0.0,
                    ),
                  );
                  Navigator.pop(ctx); // Închide fereastra
                }
              },
              child: const Text('Create Trip', style: TextStyle(fontSize: 16, color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}