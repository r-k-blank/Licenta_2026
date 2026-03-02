import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:my_atlas/features/social/data/repositories/post_repository.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../trips/domain/entities/trip.dart';
import '../../../trips/domain/entities/activity.dart';
import '../../../trips/domain/repositories/trip_repository.dart';


class CreateJourneyScreen extends StatefulWidget {
  const CreateJourneyScreen({super.key});

  @override
  State<CreateJourneyScreen> createState() => _CreateJourneyScreenState();
}

class _CreateJourneyScreenState extends State<CreateJourneyScreen> {
  Trip? _selectedTrip;
  List<Activity> _activities = [];
  
  // Stocăm pozele și descrierile pentru fiecare activitate (Key = Activity ID)
  final Map<String, File> _photos = {};
  final Map<String, String> _captions = {};
  // Stocăm obiectele activity pentru acces rapid
  final Map<String, Activity> _activityMap = {};

  bool _isLoading = false;

  // 1. Selector de Excursie (Modal)
  void _pickTrip() {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return StreamBuilder<List<Trip>>(
          stream: context.read<TripRepository>().getTrips(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            
            // Sortăm: Cele mai recente primele (ca să găsești ușor ultima excursie)
            final trips = snapshot.data!;
            trips.sort((a, b) => b.startDate.compareTo(a.startDate));

            return Container(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text("Select a Trip to Share", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView.builder(
                      itemCount: trips.length,
                      itemBuilder: (context, index) {
                        final trip = trips[index];
                        return ListTile(
                          leading: const Icon(Icons.flight_takeoff, color: AppColors.secondary),
                          title: Text(trip.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(DateFormat('dd MMM yyyy').format(trip.startDate)),
                          onTap: () {
                            setState(() {
                              _selectedTrip = trip;
                              // Resetăm selecțiile anterioare
                              _activities = [];
                              _photos.clear();
                              _captions.clear();
                              _activityMap.clear();
                            });
                            _loadActivitiesForTrip(trip.id);
                            Navigator.pop(context);
                          },
                        );
                      },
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

  // 2. Încărcăm activitățile excursiei selectate
  void _loadActivitiesForTrip(String tripId) {
    // Atenție: getActivities returnează Stream, noi luăm doar prima valoare (Snapshot)
    // pentru că nu vrem să se schimbe UI-ul în timp ce userul scrie, dacă se schimbă ceva în DB.
    context.read<TripRepository>().getActivities(tripId).first.then((list) {
      setState(() {
        _activities = list;
        for (var act in list) {
          _activityMap[act.id] = act;
        }
      });
    });
  }

  // 3. Alegere Poză
  Future<void> _pickImageForActivity(String activityId) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (picked != null) {
      setState(() {
        _photos[activityId] = File(picked.path);
      });
    }
  }

  // 4. Submit
  Future<void> _submitJourney() async {
    if (_selectedTrip == null) return;
    if (_photos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Add at least one photo!")));
      return;
    }

    setState(() => _isLoading = true);

    try {
      await context.read<PostRepository>().createJourneyPost(
        trip: _selectedTrip!,
        photos: _photos,
        activities: _activityMap,
        descriptions: _captions,
      );
      
      if (mounted) {
        Navigator.pop(context); // Ieșim din ecran
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Journey Shared Successfully! 🌍")));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Share Journey"),
        actions: [
          TextButton(
            onPressed: _isLoading ? null : _submitJourney,
            child: _isLoading 
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text("POST", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // STEP 1: Select Trip
            InkWell(
              onTap: _pickTrip,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.secondary),
                  borderRadius: BorderRadius.circular(12),
                  color: AppColors.secondary.withOpacity(0.05),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.map, color: AppColors.secondary),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _selectedTrip == null ? "Select a Trip" : _selectedTrip!.title,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: _selectedTrip == null ? Colors.grey : Colors.black,
                          ),
                        ),
                        if (_selectedTrip != null)
                          Text(
                            DateFormat('dd MMM yyyy').format(_selectedTrip!.startDate),
                            style: TextStyle(color: Colors.grey[600], fontSize: 12),
                          ),
                      ],
                    ),
                    const Spacer(),
                    const Icon(Icons.arrow_drop_down),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // STEP 2: List of Activities (If trip selected)
            if (_selectedTrip != null && _activities.isEmpty)
              const Center(child: Padding(
                padding: EdgeInsets.all(20.0),
                child: Text("This trip has no activities yet. Add some in the Trips tab first!"),
              )),

            if (_activities.isNotEmpty) ...[
              const Text("Match photos to your itinerary:", style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _activities.length,
                itemBuilder: (context, index) {
                  final act = _activities[index];
                  final hasPhoto = _photos.containsKey(act.id);

                  return Card(
                    margin: const EdgeInsets.only(bottom: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 2,
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        children: [
                          // Header: Locația
                          Row(
                            children: [
                              const Icon(Icons.location_on, size: 16, color: Colors.grey),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  act.title, 
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          
                          // Row: Poză + Input Text
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // ZONA DE POZĂ (Clickable)
                              GestureDetector(
                                onTap: () => _pickImageForActivity(act.id),
                                child: Container(
                                  width: 80,
                                  height: 80,
                                  decoration: BoxDecoration(
                                    color: Colors.grey[200],
                                    borderRadius: BorderRadius.circular(8),
                                    image: hasPhoto 
                                      ? DecorationImage(image: FileImage(_photos[act.id]!), fit: BoxFit.cover)
                                      : null,
                                  ),
                                  child: !hasPhoto 
                                    ? const Icon(Icons.add_a_photo, color: Colors.grey)
                                    : null,
                                ),
                              ),
                              const SizedBox(width: 12),
                              
                              // INPUT TEXT
                              Expanded(
                                child: TextField(
                                  maxLines: 3,
                                  decoration: InputDecoration(
                                    hintText: "How was ${act.title}?",
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: const EdgeInsets.all(0),
                                  ),
                                  onChanged: (text) {
                                    _captions[act.id] = text;
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}