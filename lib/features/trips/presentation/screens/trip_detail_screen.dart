import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_map/flutter_map.dart';
import '../../../../core/services/routing_service.dart';
import 'location_picker_screen.dart';

import '../../../../core/constants/app_colors.dart';
import '../../domain/repositories/trip_repository.dart';
import '../../domain/entities/trip.dart';
import '../../domain/entities/activity.dart';

import 'explore_region_screen.dart';

class TripDetailScreen extends StatefulWidget {
  final Trip trip;

  const TripDetailScreen({super.key, required this.trip});

  @override
  State<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends State<TripDetailScreen> {
  List<Activity> _activities = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadActivities();
  }

  Future<void> _loadActivities() async {
    final repo = context.read<TripRepository>();
    // Ascultăm stream-ul pentru actualizări
    repo.getActivities(widget.trip.id).listen((activities) {
      if (mounted) {
        setState(() {
          _activities = activities;
          _isLoading = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.trip.title,
            style: const TextStyle(
              color: AppColors.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8.0),
              child: TextButton.icon(
                icon: const Icon(
                  Icons.travel_explore,
                  color: AppColors.secondary,
                ),
                label: const Text(
                  "Explore",
                  style: TextStyle(
                    color: AppColors.secondary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.secondary.withOpacity(0.1),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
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
          bottom: const TabBar(
            labelColor: AppColors.secondary,
            unselectedLabelColor: Colors.grey,
            indicatorColor: AppColors.secondary,
            isScrollable: true,
            tabs: [
              Tab(text: 'Itinerary'),
              Tab(text: 'Map'),
              Tab(text: 'Budget & AI'),
              Tab(text: 'Packing'),
            ],
          ),
        ),
        body: TabBarView(
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _buildItineraryTab(context),
            _buildMapTab(context),
            const Center(child: Text("AI Budget Coming Soon")),
            const Center(child: Text("Packing List Coming Soon")),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          backgroundColor: AppColors.secondary,
          child: const Icon(Icons.add, color: Colors.white),
          onPressed: () => _showAddActivityDialog(context),
        ),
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
            Icon(Icons.map_outlined, size: 60, color: Colors.grey.shade300),
            const SizedBox(height: 10),
            const Text("No activities yet. Add one!"),
          ],
        ),
      );
    }

    final activities = _activities;

    return ListView.builder(
      padding: const EdgeInsets.all(24),
      itemCount: activities.length,
      itemBuilder: (context, index) {
        final item = activities[index];
        final isLast = index == activities.length - 1;

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 60,
                child: Text(
                  DateFormat('HH:mm').format(item.time),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
              Column(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: AppColors.secondary,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _getIconForType(item.type),
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  if (!isLast)
                    Expanded(
                      child: Container(
                        width: 2,
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(1),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 16),
              const SizedBox(width: 16),
              Expanded(
                child: GestureDetector(
                  onTap: () => _showEditActivityDialog(context, item),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 24),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                DateFormat('HH:mm').format(item.time),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                ),
                              ),
                              if (item.latitude != 0 && item.longitude != 0)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.location_on,
                                        size: 12,
                                        color: Colors.grey,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        "Location set",
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(
                                Icons.edit_outlined,
                                color: AppColors.secondary,
                              ),
                              onPressed: () =>
                                  _showEditActivityDialog(context, item),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                                color: Colors.red,
                              ),
                              onPressed: () {
                                repo.deleteActivity(widget.trip.id, item.id);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text("Activity removed"),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMapTab(BuildContext context) {
    final routingService = RoutingService();

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_activities.isEmpty) {
      return const Center(
        child: Text("Add activities with locations to see the route."),
      );
    }

    final activities = _activities;
    final points = activities
        .where((a) => a.latitude != 0 && a.longitude != 0)
        .map((a) => LatLng(a.latitude, a.longitude))
        .toList();

    if (points.isEmpty) {
      return const Center(child: Text("No locations set for activities yet."));
    }

    return FutureBuilder<List<LatLng>>(
      future: routingService.getRoute(points),
      builder: (context, routeSnapshot) {
        final routePoints = routeSnapshot.data ?? [];

        return FlutterMap(
          options: MapOptions(initialCenter: points.first, initialZoom: 10.0),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.r_k_blank.my_atlas',
            ),
            if (routePoints.isNotEmpty)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: routePoints,
                    strokeWidth: 4.0,
                    color: Colors.blue,
                  ),
                ],
              ),
            MarkerLayer(
              markers: activities.where((a) => a.latitude != 0).map((activity) {
                return Marker(
                  point: LatLng(activity.latitude, activity.longitude),
                  width: 40,
                  height: 40,
                  child: const Icon(
                    Icons.location_on,
                    color: Colors.red,
                    size: 40,
                  ),
                );
              }).toList(),
            ),
          ],
        );
      },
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
                      // Adăugăm item-ul din wishlist în excursie
                      final activity = Activity(
                        id: '', // ID nou
                        title: item.title,
                        time: DateTime.now(),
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
  final VoidCallback onActivityAdded;

  const _ManualActivityForm({
    required this.tripId,
    required this.onActivityAdded,
  });

  @override
  State<_ManualActivityForm> createState() => _ManualActivityFormState();
}

class _ManualActivityFormState extends State<_ManualActivityForm> {
  final _titleController = TextEditingController();
  TimeOfDay _selectedTime = TimeOfDay.now();
  String _selectedType = 'other';
  LatLng? _pickedLocation;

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
      final now = DateTime.now();
      final activityDate = DateTime(
        now.year,
        now.month,
        now.day,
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
  late TimeOfDay _selectedTime;
  late String _selectedType;
  LatLng? _pickedLocation;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.activity.title);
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
      final now = DateTime.now();
      final activityDate = DateTime(
        widget.activity.time.year,
        widget.activity.time.month,
        widget.activity.time.day,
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
