import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_atlas/core/constants/app_colors.dart';
import '../../../../core/services/trip_state_service.dart';
import '../../../social/data/datasources/post_api_service.dart';
import '../../../social/data/repositories/post_repository.dart';

class PublishJourneyScreen extends StatefulWidget {
  final TripState trip;

  const PublishJourneyScreen({
    super.key,
    required this.trip,
  });

  @override
  State<PublishJourneyScreen> createState() => _PublishJourneyScreenState();
}

class _PublishJourneyScreenState extends State<PublishJourneyScreen> {
  final TripStateService _tripStateService = TripStateService.instance;
  final TextEditingController _titleController = TextEditingController();
  
  // Map activityId -> List of loaded photos
  Map<String, List<File>> _loadedPhotos = {};
  // Map activityId -> ActivityData
  Map<String, ActivityData> _activitiesMap = {};
  
  // Selection state
  // Set of selected photo paths
  final Set<String> _selectedPhotos = {};
  // Map photo path -> Description
  final Map<String, String> _photoDescriptions = {};
  
  bool _isLoading = true;
  bool _isPublishing = false;

  @override
  void initState() {
    super.initState();
    _titleController.text = widget.trip.tripTitle;
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    
    // Create map for easy access
    for (var act in widget.trip.activities) {
      _activitiesMap[act.id] = act;
    }

    // Load photos for visited activities
    for (var id in widget.trip.visitedActivityIds) {
      final photos = await _tripStateService.getPersistedPhotos(widget.trip.tripId, id);
      if (photos.isNotEmpty) {
        _loadedPhotos[id] = photos;
        // Select all by default
        for (var p in photos) {
          _selectedPhotos.add(p.path);
          _photoDescriptions[p.path] = _activitiesMap[id]?.title ?? '';
        }
      }
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _publish() async {
    if (_selectedPhotos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select at least one photo')),
      );
      return;
    }

    if (_titleController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a trip title')),
      );
      return;
    }

    setState(() => _isPublishing = true);

    try {
      final List<PostItemData> items = [];

      // Iterate through visited activities to maintain order
      for (var activityId in widget.trip.visitedActivityIds) {
        final photos = _loadedPhotos[activityId];
        if (photos == null) continue;

        final activity = _activitiesMap[activityId];
        if (activity == null) continue;

        for (var photo in photos) {
          if (_selectedPhotos.contains(photo.path)) {
            items.add(PostItemData(
              imageFile: photo,
              locationName: activity.title,
              description: _photoDescriptions[photo.path] ?? activity.title,
              latitude: activity.latitude,
              longitude: activity.longitude,
            ));
          }
        }
      }

      await context.read<PostRepository>().createJourneyFromState(
        title: _titleController.text,
        items: items,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Trip published successfully!')),
        );
        Navigator.pop(context); // Close publish screen
        // Optionally ask to delete from history?
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error publishing: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isPublishing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Publish Trip'),
        actions: [
          TextButton(
            onPressed: _isPublishing ? null : _publish,
            child: _isPublishing 
              ? const SizedBox(
                  width: 20, 
                  height: 20, 
                  child: CircularProgressIndicator(strokeWidth: 2)
                )
              : const Text('POST', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _titleController,
                    decoration: const InputDecoration(
                      labelText: 'Trip Title',
                      border: OutlineInputBorder(),
                    ),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 24),
                  
                  if (_loadedPhotos.isEmpty)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: Text(
                          'No photos found for this trip.',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    )
                  else
                    ...widget.trip.visitedActivityIds.map((id) {
                      final photos = _loadedPhotos[id];
                      if (photos == null || photos.isEmpty) return const SizedBox.shrink();
                      
                      final activity = _activitiesMap[id];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                const Icon(Icons.place, size: 16, color: AppColors.primary),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    activity?.title ?? 'Unknown Place',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(
                            height: 280,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: photos.length,
                              itemBuilder: (ctx, i) {
                                final photo = photos[i];
                                final isSelected = _selectedPhotos.contains(photo.path);
                                
                                return Container(
                                  width: 200,
                                  margin: const EdgeInsets.only(right: 12),
                                  child: Column(
                                    children: [
                                      Stack(
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(12),
                                            child: Image.file(
                                              photo,
                                              height: 200,
                                              width: 200,
                                              fit: BoxFit.cover,
                                              color: isSelected ? null : Colors.white.withOpacity(0.6),
                                              colorBlendMode: isSelected ? null : BlendMode.lighten,
                                            ),
                                          ),
                                          Positioned(
                                            top: 8,
                                            right: 8,
                                            child: GestureDetector(
                                              onTap: () {
                                                setState(() {
                                                  if (isSelected) {
                                                    _selectedPhotos.remove(photo.path);
                                                  } else {
                                                    _selectedPhotos.add(photo.path);
                                                  }
                                                });
                                              },
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  color: isSelected ? AppColors.primary : Colors.grey.withOpacity(0.5),
                                                  shape: BoxShape.circle,
                                                  border: Border.all(color: Colors.white, width: 2),
                                                ),
                                                padding: const EdgeInsets.all(4),
                                                child: Icon(
                                                  Icons.check,
                                                  size: 16,
                                                  color: isSelected ? Colors.white : Colors.transparent,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (isSelected)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 8),
                                          child: TextField(
                                            decoration: const InputDecoration(
                                              hintText: 'Add caption...',
                                              isDense: true,
                                              border: InputBorder.none,
                                            ),
                                            style: const TextStyle(fontSize: 13),
                                            maxLines: 2,
                                            onChanged: (val) {
                                              _photoDescriptions[photo.path] = val;
                                            },
                                            controller: TextEditingController(text: _photoDescriptions[photo.path]),
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],
                      );
                    }).toList(),
                ],
              ),
            ),
    );
  }
}
