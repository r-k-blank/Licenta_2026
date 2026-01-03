import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/repositories/trip_repository_impl.dart';
import '../../domain/entities/trip.dart';
import '../../domain/entities/activity.dart';

class TripDetailScreen extends StatelessWidget {
  final Trip trip;

  const TripDetailScreen({super.key, required this.trip});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            trip.title,
            style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.white,
          elevation: 0,
          iconTheme: const IconThemeData(color: AppColors.primary),
          bottom: const TabBar(
            labelColor: AppColors.secondary,
            unselectedLabelColor: Colors.grey,
            indicatorColor: AppColors.secondary,
            tabs: [
              Tab(text: 'Itinerary'),
              Tab(text: 'Budget & AI'),
              Tab(text: 'Packing'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildItineraryTab(context),
            const Center(child: Text("AI Budget Coming Soon")), // Placeholder
            const Center(child: Text("Packing List Coming Soon")), // Placeholder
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

  // --- TAB 1: ITINERARIUL REAL ---
  Widget _buildItineraryTab(BuildContext context) {
    final repo = context.read<TripRepository>();

    return StreamBuilder<List<Activity>>(
      stream: repo.getActivities(trip.id),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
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

        final activities = snapshot.data!;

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
                  // Ora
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
                  // Linia verticală + Bulina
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
                  // Cardul cu Detalii
                  Expanded(
                    child: Dismissible( // Slide to delete
                      key: Key(item.id),
                      direction: DismissDirection.endToStart,
                      background: Container(color: Colors.red),
                      onDismissed: (_) {
                        repo.deleteActivity(trip.id, item.id);
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 24),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          item.title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // Helper pentru iconițe
  IconData _getIconForType(String type) {
    switch (type) {
      case 'food': return Icons.restaurant;
      case 'museum': return Icons.museum;
      case 'transport': return Icons.directions_bus;
      default: return Icons.place;
    }
  }

  // --- FORMULARUL DE ADĂUGARE ---
  void _showAddActivityDialog(BuildContext context) {
    final titleController = TextEditingController();
    TimeOfDay selectedTime = TimeOfDay.now();
    String selectedType = 'other';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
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
        child: StatefulBuilder(
          builder: (context, setState) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Add Activity',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              TextField(
                controller: titleController,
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
                      title: Text("Time: ${selectedTime.format(context)}"),
                      leading: const Icon(Icons.access_time),
                      onTap: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: selectedTime,
                        );
                        if (picked != null) {
                          setState(() => selectedTime = picked);
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Dropdown simplu pentru tip
                  DropdownButton<String>(
                    value: selectedType,
                    items: const [
                      DropdownMenuItem(value: 'other', child: Icon(Icons.place)),
                      DropdownMenuItem(value: 'food', child: Icon(Icons.restaurant)),
                      DropdownMenuItem(value: 'museum', child: Icon(Icons.museum)),
                    ],
                    onChanged: (val) => setState(() => selectedType = val!),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                onPressed: () {
                  if (titleController.text.isNotEmpty) {
                    final now = DateTime.now();
                    final activityDate = DateTime(
                      now.year, now.month, now.day, 
                      selectedTime.hour, selectedTime.minute
                    );

                    final activity = Activity(
                      id: '', // Auto-gen
                      title: titleController.text,
                      time: activityDate,
                      type: selectedType,
                    );

                    // Adăugăm direct prin Repository
                    context.read<TripRepository>().addActivity(trip.id, activity);
                    
                    Navigator.pop(ctx);
                  }
                },
                child: const Text('Add to Itinerary', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}