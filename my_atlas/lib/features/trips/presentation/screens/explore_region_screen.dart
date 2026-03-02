import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_atlas/features/discover/data/datasources/places_api_service.dart';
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
  final TextEditingController _searchController = TextEditingController();
  final PlacesApiService _placesService = PlacesApiService();
  
  List<Activity> _places = [];
  bool _isLoading = false;
  String _activeCategory = 'all';
  String _lastSearchedCity = '';
  double? _cityLat;
  double? _cityLon;

  // Categorii disponibile
  final List<Map<String, dynamic>> _categories = [
    {'key': 'all', 'label': 'All', 'icon': Icons.apps, 'query': ''},
    {'key': 'museum', 'label': 'Museums', 'icon': Icons.museum, 'query': 'museum'},
    {'key': 'landmark', 'label': 'Landmarks', 'icon': Icons.account_balance, 'query': 'monument'},
    {'key': 'restaurant', 'label': 'Restaurants', 'icon': Icons.restaurant, 'query': 'restaurant'},
    {'key': 'park', 'label': 'Parks', 'icon': Icons.park, 'query': 'park'},
    {'key': 'hotel', 'label': 'Hotels', 'icon': Icons.hotel, 'query': 'hotel'},
    {'key': 'cafe', 'label': 'Cafes', 'icon': Icons.local_cafe, 'query': 'cafe'},
  ];

  void _updateCategory(String key) {
    setState(() => _activeCategory = key);
    if (_cityLat != null && _cityLon != null) {
      _searchPlaces();
    }
  }

  Future<void> _searchCity() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;
    
    setState(() => _isLoading = true);
    FocusScope.of(context).unfocus();

    try {
      // Găsim coordonatele orașului
      final coords = await _placesService.getCityCoordinates(query);
      
      if (coords != null) {
        _cityLat = coords['lat'];
        _cityLon = coords['lon'];
        _lastSearchedCity = query;
        await _searchPlaces();
      } else {
        setState(() => _isLoading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('City "$query" not found. Try another name.'),
              backgroundColor: Colors.red[400],
            ),
          );
        }
      }
    } catch (e) {
      setState(() => _isLoading = false);
      print('Error: $e');
    }
  }

  Future<void> _searchPlaces() async {
    if (_cityLat == null || _cityLon == null) return;
    
    setState(() => _isLoading = true);

    try {
      final categoryData = _categories.firstWhere((c) => c['key'] == _activeCategory);
      final query = categoryData['query'] as String;
      
      final results = await _placesService.searchNearby(
        lat: _cityLat!,
        lon: _cityLon!,
        radius: 15000, // 15km pentru oraș
        query: query,
      );

      // Filtrăm rezultatele dacă avem o categorie selectată
      List<Activity> filteredResults = results;
      if (_activeCategory != 'all' && query.isNotEmpty) {
        filteredResults = results.where((place) {
          final type = place.type.toLowerCase();
          final title = place.title.toLowerCase();
          
          switch (_activeCategory) {
            case 'museum':
              return type.contains('museum') || title.contains('museum') || title.contains('muzeu');
            case 'landmark':
              return type.contains('monument') || type.contains('memorial') || 
                     type.contains('attraction') || type.contains('historic') ||
                     title.contains('monument') || title.contains('arch') || title.contains('gate');
            case 'restaurant':
              return type.contains('restaurant') || type.contains('food');
            case 'park':
              return type.contains('park') || type.contains('garden');
            case 'hotel':
              return type.contains('hotel') || type.contains('hostel') || type.contains('motel');
            case 'cafe':
              return type.contains('cafe') || type.contains('coffee');
            default:
              return true;
          }
        }).toList();
      }

      setState(() {
        _places = filteredResults;
        _isLoading = false;
      });

      if (filteredResults.isEmpty && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No ${categoryData['label'].toString().toLowerCase()} found in $_lastSearchedCity'),
            action: SnackBarAction(
              label: 'Show All',
              onPressed: () {
                _updateCategory('all');
              },
            ),
          ),
        );
      }
    } catch (e) {
      setState(() => _isLoading = false);
      print('Search error: $e');
    }
  }

  void _addToItinerary(Activity place) {
    context.read<TripRepository>().addActivity(widget.trip.id, place);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text('${place.title} added to trip!')),
          ],
        ),
        backgroundColor: AppColors.success,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Explore Destination', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.primary,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Search & Filters
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                // Search field
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search city (e.g. Chișinău, Paris)',
                    prefixIcon: const Icon(Icons.location_city),
                    filled: true,
                    fillColor: AppColors.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    suffixIcon: IconButton(
                      icon: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.secondary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.search, color: Colors.white, size: 20),
                      ),
                      onPressed: _searchCity,
                    ),
                  ),
                  onSubmitted: (_) => _searchCity(),
                ),
                const SizedBox(height: 12),
                // Category filters
                SizedBox(
                  height: 40,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _categories.length,
                    itemBuilder: (context, index) {
                      final cat = _categories[index];
                      final isSelected = _activeCategory == cat['key'];
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          avatar: Icon(
                            cat['icon'] as IconData,
                            size: 16,
                            color: isSelected ? Colors.white : AppColors.primary,
                          ),
                          label: Text(
                            cat['label'] as String,
                            style: TextStyle(
                              color: isSelected ? Colors.white : AppColors.primary,
                              fontSize: 13,
                            ),
                          ),
                          selected: isSelected,
                          selectedColor: AppColors.secondary,
                          backgroundColor: Colors.white,
                          side: BorderSide(
                            color: isSelected ? AppColors.secondary : Colors.grey.shade300,
                          ),
                          onSelected: (_) => _updateCategory(cat['key'] as String),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          // Results
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.secondary))
                : _places.isEmpty
                    ? _buildEmptyState()
                    : _buildResultsList(),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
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
              _lastSearchedCity.isEmpty ? Icons.travel_explore : Icons.search_off,
              size: 48,
              color: AppColors.secondary.withOpacity(0.5),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _lastSearchedCity.isEmpty ? 'Explore places' : 'No results',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _lastSearchedCity.isEmpty
                ? 'Enter a city name to discover interesting places'
                : 'Try a different category or city',
            style: TextStyle(fontSize: 14, color: Colors.grey[600]),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildResultsList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.place, size: 18, color: Colors.grey[600]),
              const SizedBox(width: 4),
              Text(
                '$_lastSearchedCity • ${_places.length} places found',
                style: TextStyle(color: Colors.grey[600], fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _places.length,
            itemBuilder: (context, index) {
              final place = _places[index];
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: _getColorForType(place.type).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      _getIconForType(place.type),
                      color: _getColorForType(place.type),
                    ),
                  ),
                  title: Text(
                    place.title,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: _getColorForType(place.type).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            place.type.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: _getColorForType(place.type),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  trailing: IconButton(
                    icon: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.secondary.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.add, color: AppColors.secondary, size: 20),
                    ),
                    onPressed: () => _addToItinerary(place),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  IconData _getIconForType(String type) {
    final t = type.toLowerCase();
    if (t.contains('museum')) return Icons.museum;
    if (t.contains('restaurant') || t.contains('food')) return Icons.restaurant;
    if (t.contains('hotel') || t.contains('hostel')) return Icons.hotel;
    if (t.contains('park') || t.contains('garden')) return Icons.park;
    if (t.contains('cafe') || t.contains('coffee')) return Icons.local_cafe;
    if (t.contains('monument') || t.contains('memorial')) return Icons.account_balance;
    if (t.contains('church') || t.contains('cathedral')) return Icons.church;
    return Icons.place;
  }

  Color _getColorForType(String type) {
    final t = type.toLowerCase();
    if (t.contains('museum')) return Colors.purple;
    if (t.contains('restaurant') || t.contains('food')) return Colors.orange;
    if (t.contains('hotel') || t.contains('hostel')) return Colors.blue;
    if (t.contains('park') || t.contains('garden')) return Colors.green;
    if (t.contains('cafe') || t.contains('coffee')) return Colors.brown;
    if (t.contains('monument') || t.contains('memorial')) return Colors.indigo;
    return AppColors.secondary;
  }
}