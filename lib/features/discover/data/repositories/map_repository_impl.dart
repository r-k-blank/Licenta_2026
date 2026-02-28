import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../features/discover/data/datasources/places_remote_datasource.dart';
import '../../../../features/social/data/repositories/post_repository.dart';
import '../../domain/entities/map_item.dart';
import '../../domain/repositories/map_repository.dart';

class MapRepositoryImpl implements MapRepository {
  static const List<String> _poiFacetKeys = [
    'food',
    'culture',
    'nature',
    'shopping',
    'stay',
    'transport',
    'health',
    'other',
  ];

  final PostRepository _postRepository;
  final PlacesRemoteDataSource _placesService = PlacesRemoteDataSource();
  final Distance _distance = const Distance();

  // Cache
  List<MapItemPlace> _cachedPlaces = [];
  List<MapItemPost>? _cachedPosts;

  MapRepositoryImpl({
    PostRepository? postRepository,
  }) : _postRepository = postRepository ?? PostRepository();

  @override
  Future<MapItemsResult> getMapItems({
    required LatLngBounds bounds,
    required double zoom,
    required DiscoverSourceMode sourceMode,
    required DiscoverSortMode sortMode,
    List<String> selectedPoiCategories = const [],
  }) async {
    final center = bounds.center;
    final normalizedCategories = selectedPoiCategories
        .map((c) => c.trim().toLowerCase())
        .where((c) => c.isNotEmpty)
        .toSet();

    final includePosts = sourceMode != DiscoverSourceMode.poiOnly;
    final includePoi = sourceMode != DiscoverSourceMode.postsOnly;

    final visiblePosts = includePosts
        ? await _getVisiblePosts(bounds: bounds, zoom: zoom, sortMode: sortMode)
        : <MapItemPost>[];

    final poiData = includePoi
        ? await _getVisiblePois(
            bounds: bounds,
            center: center,
            zoom: zoom,
            sortMode: sortMode,
            selectedCategories: normalizedCategories,
          )
        : (
            places: <MapItemPlace>[],
            facetCounts: _emptyFacetCounts(),
          );

    final combinedItems = <MapItem>[
      ...visiblePosts,
      ...poiData.places,
    ];

    final sortedCombined = _sortMapItems(
      combinedItems,
      center: center,
      sortMode: sortMode,
    );

    return MapItemsResult(
      items: sortedCombined,
      poiFacetCounts: poiData.facetCounts,
      totalPoiCount: poiData.places.length,
      totalPostCount: visiblePosts.length,
    );
  }

  Future<List<MapItemPost>> _getVisiblePosts({
    required LatLngBounds bounds,
    required double zoom,
    required DiscoverSortMode sortMode,
  }) async {
    if (zoom <= 6.0) return [];

    if (_cachedPosts == null) {
      final posts = await _postRepository.getTrendingFeed();
      _cachedPosts = posts
          .where((p) => p.items.isNotEmpty && p.items.first.latitude != 0)
          .map((p) => MapItemPost(post: p))
          .toList();
    }

    final visible = _cachedPosts!
        .where((item) => bounds.contains(item.location))
        .toList();

    return _sortPosts(visible, bounds.center, sortMode);
  }

  Future<({List<MapItemPlace> places, Map<String, int> facetCounts})> _getVisiblePois({
    required LatLngBounds bounds,
    required LatLng center,
    required double zoom,
    required DiscoverSortMode sortMode,
    required Set<String> selectedCategories,
  }) async {
    if (zoom >= 13.0) {
      try {
        print('🗺️ [ATLAS] Fetching local places from backend...');
        print(
          '🗺️ [ATLAS] Center: ${center.latitude.toStringAsFixed(5)}, ${center.longitude.toStringAsFixed(5)}',
        );

        final radius = zoom >= 15 ? 1000.0 : (zoom >= 14 ? 1500.0 : 2000.0);

        final result = await _placesService.getNearbyPlaces(
          lat: center.latitude,
          lon: center.longitude,
          radius: radius,
          categories: selectedCategories.toList(),
          sort: sortMode == DiscoverSortMode.popular ? 'popular' : 'nearest',
          includeFacets: true,
        );

        final fetchedPlacesAll = result.places
            .map((place) => MapItemPlace(place: place))
            .toList();
        final fetchedPlaces = fetchedPlacesAll
            .where((item) => bounds.contains(item.location))
            .toList();

        // Fix pentru cache: actualizăm cache-ul la fiecare fetch reușit.
        _cachedPlaces = fetchedPlacesAll;

        print(
          '✅ [ATLAS] Success: ${fetchedPlaces.length} visible places (radius: ${radius}m)',
        );

        final filteredPlaces = _applyCategoryFilter(
          fetchedPlaces,
          selectedCategories,
        );

        return (
          places: _sortPlaces(filteredPlaces, center, sortMode),
          facetCounts: _normalizeFacetCounts(result.facetCounts),
        );
      } catch (e, stackTrace) {
        print('❌ [ATLAS] ERROR fetching from backend: $e');
        print('Stack trace: $stackTrace');
      }
    } else {
      print('ℹ️ [ATLAS] Zoom too low ($zoom) to fetch local places (need >= 13.0)');
    }

    final visibleCached = _cachedPlaces
        .where((item) => bounds.contains(item.location))
        .toList();
    final facetCounts = _buildFacetCountsFromPlaces(visibleCached);
    final filteredCached = _applyCategoryFilter(visibleCached, selectedCategories);

    return (
      places: _sortPlaces(filteredCached, center, sortMode),
      facetCounts: facetCounts,
    );
  }

  List<MapItemPlace> _applyCategoryFilter(
    List<MapItemPlace> places,
    Set<String> selectedCategories,
  ) {
    if (selectedCategories.isEmpty) return places;

    return places.where((item) {
      final category = item.place.category.toLowerCase();
      if (selectedCategories.contains(category)) return true;

      final fallbackCategory = _mapTypeToCategory(item.place.type);
      return selectedCategories.contains(fallbackCategory);
    }).toList();
  }

  List<MapItem> _sortMapItems(
    List<MapItem> items, {
    required LatLng center,
    required DiscoverSortMode sortMode,
  }) {
    final sorted = [...items];

    if (sortMode == DiscoverSortMode.nearest) {
      sorted.sort((a, b) {
        final distanceA = _distanceTo(center, a.location);
        final distanceB = _distanceTo(center, b.location);
        return distanceA.compareTo(distanceB);
      });
      return sorted;
    }

    sorted.sort((a, b) {
      final popularityA = _mapItemPopularityScore(a);
      final popularityB = _mapItemPopularityScore(b);
      if (popularityA != popularityB) {
        return popularityB.compareTo(popularityA);
      }

      final distanceA = _distanceTo(center, a.location);
      final distanceB = _distanceTo(center, b.location);
      return distanceA.compareTo(distanceB);
    });
    return sorted;
  }

  List<MapItemPost> _sortPosts(
    List<MapItemPost> posts,
    LatLng center,
    DiscoverSortMode sortMode,
  ) {
    final sorted = [...posts];

    if (sortMode == DiscoverSortMode.nearest) {
      sorted.sort((a, b) {
        final distanceA = _distanceTo(center, a.location);
        final distanceB = _distanceTo(center, b.location);
        return distanceA.compareTo(distanceB);
      });
      return sorted;
    }

    sorted.sort((a, b) {
      final popularityA = _postPopularityScore(a);
      final popularityB = _postPopularityScore(b);
      if (popularityA != popularityB) {
        return popularityB.compareTo(popularityA);
      }
      return _distanceTo(center, a.location).compareTo(
        _distanceTo(center, b.location),
      );
    });
    return sorted;
  }

  List<MapItemPlace> _sortPlaces(
    List<MapItemPlace> places,
    LatLng center,
    DiscoverSortMode sortMode,
  ) {
    final sorted = [...places];

    if (sortMode == DiscoverSortMode.nearest) {
      sorted.sort((a, b) {
        final distanceA = _distanceTo(center, a.location);
        final distanceB = _distanceTo(center, b.location);
        return distanceA.compareTo(distanceB);
      });
      return sorted;
    }

    sorted.sort((a, b) {
      final popularityA = _placePopularityScore(a);
      final popularityB = _placePopularityScore(b);
      if (popularityA != popularityB) {
        return popularityB.compareTo(popularityA);
      }
      return _distanceTo(center, a.location).compareTo(
        _distanceTo(center, b.location),
      );
    });

    return sorted;
  }

  double _distanceTo(LatLng from, LatLng to) {
    return _distance.as(LengthUnit.Meter, from, to);
  }

  double _postPopularityScore(MapItemPost item) {
    final now = DateTime.now();
    final ageHours = now.difference(item.post.timestamp).inHours;
    final agePenalty = (ageHours / 48).clamp(0, 20).toDouble();
    final likesScore = item.post.likes * 3.5;
    final commentsScore = item.post.commentsCount * 2.0;
    return likesScore + commentsScore + 20 - agePenalty;
  }

  double _placePopularityScore(MapItemPlace item) {
    final backendScore = item.place.popularityScore;
    if (backendScore > 0) return backendScore;

    final category = item.place.category.toLowerCase();
    switch (category) {
      case 'culture':
        return 88;
      case 'food':
        return 82;
      case 'nature':
        return 78;
      case 'shopping':
        return 70;
      case 'stay':
        return 66;
      case 'health':
        return 62;
      case 'transport':
        return 58;
      default:
        return 54;
    }
  }

  double _mapItemPopularityScore(MapItem item) {
    return switch (item) {
      MapItemPost post => _postPopularityScore(post),
      MapItemPlace place => _placePopularityScore(place),
      MapItemPoi poi => _legacyPoiPopularityScore(poi),
    };
  }

  double _legacyPoiPopularityScore(MapItemPoi item) {
    final type = item.poi.type.toLowerCase();
    if (type.contains('museum')) return 88;
    if (type.contains('restaurant') || type.contains('cafe')) return 82;
    if (type.contains('park')) return 78;
    return 60;
  }

  Map<String, int> _emptyFacetCounts() {
    return {for (final key in _poiFacetKeys) key: 0};
  }

  Map<String, int> _normalizeFacetCounts(Map<String, int> rawCounts) {
    final normalized = _emptyFacetCounts();
    rawCounts.forEach((key, value) {
      final normalizedKey = key.toLowerCase();
      if (normalized.containsKey(normalizedKey)) {
        normalized[normalizedKey] = value;
      }
    });
    return normalized;
  }

  Map<String, int> _buildFacetCountsFromPlaces(List<MapItemPlace> places) {
    final counts = _emptyFacetCounts();
    for (final item in places) {
      final category = item.place.category.toLowerCase();
      if (counts.containsKey(category)) {
        counts[category] = (counts[category] ?? 0) + 1;
      } else {
        final mapped = _mapTypeToCategory(item.place.type);
        counts[mapped] = (counts[mapped] ?? 0) + 1;
      }
    }
    return counts;
  }

  String _mapTypeToCategory(String rawType) {
    final type = rawType.toLowerCase();
    if (type.contains('restaurant') || type.contains('cafe') || type.contains('bar')) {
      return 'food';
    }
    if (type.contains('museum') || type.contains('historic') || type.contains('attraction')) {
      return 'culture';
    }
    if (type.contains('park') || type.contains('garden') || type.contains('forest')) {
      return 'nature';
    }
    if (type.contains('shop') || type.contains('market') || type.contains('mall')) {
      return 'shopping';
    }
    if (type.contains('hotel') || type.contains('hostel') || type.contains('guest_house')) {
      return 'stay';
    }
    if (type.contains('bus') || type.contains('station') || type.contains('parking')) {
      return 'transport';
    }
    if (type.contains('hospital') || type.contains('pharmacy') || type.contains('clinic')) {
      return 'health';
    }
    return 'other';
  }

  @override
  void clearCache() {
    _cachedPlaces = [];
    _cachedPosts = null;
    print('🧹 [ATLAS] Cache cleared');
  }

  @override
  Future<LatLng?> searchCity(String query) async {
    // Use local backend for geocoding (via OSM data in PostgreSQL)
    final backendResult = await _placesService.searchCity(query);
    if (backendResult != null) {
      return LatLng(backendResult['lat']!, backendResult['lon']!);
    }
    return null;
  }

  @override
  Future<Map<String, dynamic>?> getCountryDetails(double lat, double lon) async {
    // Not implemented - can add backend endpoint if needed
    return null;
  }
}
