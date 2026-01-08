import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_atlas/features/discover/data/datasources/mapbox_service.dart';
import 'package:my_atlas/features/trips/domain/repositories/trip_repository.dart';
import '../../../../core/constants/app_colors.dart';
import '../../domain/entities/activity.dart';
import '../../domain/entities/trip.dart';

class ExploreRegionScreen extends StatefulWidget {
  final Trip trip;
  const ExploreRegionScreen({super.key, required this.trip});

  @override
  State<ExploreRegionScreen> createState() => _ExploreRegionScreenState();
}

class _ExploreRegionScreenState extends State<ExploreRegionScreen> {
  final TextEditingController _cityController = TextEditingController();
  final MapboxService _mapboxService = MapboxService();
  
  List<Activity> _places = [];
  bool _isLoading = false;
  
  // 👇 SCHIMBARE: Pornim cu 'museum' pentru că returnează mereu rezultate sigure
  String _activeQuery = 'museum'; 

  void _updateFilter(String query) {
    setState(() {
      _activeQuery = query;
    });
    if (_cityController.text.isNotEmpty) {
      _searchCityAndPlaces();
    }
  }

  Future<void> _searchCityAndPlaces() async {
    if (_cityController.text.isEmpty) return;
    
    setState(() => _isLoading = true);
    FocusScope.of(context).unfocus();

    try {
      // 1. Găsim coordonatele (pentru a avea "proximity" corect)
      final coords = await _mapboxService.getCityCoordinates(_cityController.text);
      
      if (coords != null) {
        // 2. Căutăm locuri folosind STRATEGIA NOUĂ: "museum in London"
        final results = await _mapboxService.getPlaces(
          query: _activeQuery,           // ex: "museum"
          cityName: _cityController.text,// ex: "London"
          lat: coords['lat']!, 
          lon: coords['lon']!
        );

        setState(() {
          _places = results;
          _isLoading = false;
        });

        if (results.isEmpty && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("No places found. Try another category.")),
          );
        }
      } else {
        setState(() => _isLoading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("City not found!")),
          );
        }
      }
    } catch (e) {
      setState(() => _isLoading = false);
      print(e);
    }
  }

  void _addToItinerary(Activity place) {
    context.read<TripRepository>().addActivity(widget.trip.id, place);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("${place.title} added!"),
        backgroundColor: AppColors.success,
        duration: const Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Explore Destination"),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: AppColors.surface,
            child: Column(
              children: [
                TextField(
                  controller: _cityController,
                  decoration: InputDecoration(
                    hintText: "Enter city (e.g. London, Rome)",
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none
                    ),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.arrow_forward, color: AppColors.secondary),
                      onPressed: _searchCityAndPlaces,
                    ),
                  ),
                  onSubmitted: (_) => _searchCityAndPlaces(),
                ),
                const SizedBox(height: 10),
                
                // --- FILTRE ACTUALIZATE ---
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      // 👇 Cuvinte cheie mai bune pentru Mapbox
                      _buildFilterChip("Museums", "museum"),
                      _buildFilterChip("Landmarks", "monument"), // Sau "landmark"
                      _buildFilterChip("Restaurants", "restaurant"),
                      _buildFilterChip("Hotels", "hotel"),
                      _buildFilterChip("Parks", "park"),
                      _buildFilterChip("Cafes", "cafe"),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _places.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.map, size: 60, color: Colors.grey.shade300),
                            const SizedBox(height: 10),
                            const Text("Enter a city to explore.", style: TextStyle(color: Colors.grey)),
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: _places.length,
                        itemBuilder: (context, index) {
                          final place = _places[index];
                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: AppColors.secondary.withOpacity(0.1),
                                child: Icon(_getIconForType(place.type), color: AppColors.secondary, size: 20),
                              ),
                              title: Text(place.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text(place.type.toUpperCase()),
                              trailing: IconButton(
                                icon: const Icon(Icons.add_circle_outline, color: AppColors.secondary),
                                onPressed: () => _addToItinerary(place),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String queryKey) {
    final isSelected = _activeQuery == queryKey;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (selected) {
          if (selected) {
            _updateFilter(queryKey);
          }
        },
        selectedColor: AppColors.secondary,
        labelStyle: TextStyle(color: isSelected ? Colors.white : Colors.black),
      ),
    );
  }

  IconData _getIconForType(String type) {
    if (type.contains('museum')) return Icons.museum;
    if (type.contains('restaurant') || type.contains('food') || type.contains('cafe')) return Icons.restaurant;
    if (type.contains('hotel')) return Icons.hotel;
    if (type.contains('park')) return Icons.park;
    return Icons.camera_alt;
  }
}