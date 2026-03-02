import 'package:equatable/equatable.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../domain/entities/map_item.dart';
import '../../domain/repositories/map_repository.dart';

abstract class DiscoverState extends Equatable {
  const DiscoverState();
  @override
  List<Object?> get props => [];
}

class DiscoverInitial extends DiscoverState {
  const DiscoverInitial();
}

class DiscoverLoading extends DiscoverState {
  const DiscoverLoading();
}

class DiscoverError extends DiscoverState {
  final String message;
  const DiscoverError(this.message);
  @override
  List<Object?> get props => [message];
}

class DiscoverLoaded extends DiscoverState {
  final List<MapItem> mapItems;
  final double zoom;
  final LatLngBounds? bounds;
  final DiscoverSourceMode sourceMode;
  final DiscoverSortMode sortMode;
  final List<String> selectedPoiCategories;
  final Map<String, int> poiFacetCounts;
  final int totalPoiCount;
  final int totalPostCount;
  
  // Doar pentru a muta harta la Search
  final LatLng? moveToLocation;

  const DiscoverLoaded({
    this.mapItems = const [],
    this.zoom = 13.0,
    this.bounds,
    this.sourceMode = DiscoverSourceMode.mixed,
    this.sortMode = DiscoverSortMode.nearest,
    this.selectedPoiCategories = const [],
    this.poiFacetCounts = const {},
    this.totalPoiCount = 0,
    this.totalPostCount = 0,
    this.moveToLocation,
  });

  bool get isPoiFilterActive => selectedPoiCategories.isNotEmpty;

  int get totalFacetCount {
    if (poiFacetCounts.isEmpty) return 0;
    return poiFacetCounts.values.fold<int>(0, (sum, count) => sum + count);
  }

  DiscoverLoaded copyWith({
    List<MapItem>? mapItems,
    double? zoom,
    LatLngBounds? bounds,
    DiscoverSourceMode? sourceMode,
    DiscoverSortMode? sortMode,
    List<String>? selectedPoiCategories,
    Map<String, int>? poiFacetCounts,
    int? totalPoiCount,
    int? totalPostCount,
    LatLng? moveToLocation,
  }) {
    return DiscoverLoaded(
      mapItems: mapItems ?? this.mapItems,
      zoom: zoom ?? this.zoom,
      bounds: bounds ?? this.bounds,
      sourceMode: sourceMode ?? this.sourceMode,
      sortMode: sortMode ?? this.sortMode,
      selectedPoiCategories: selectedPoiCategories ?? this.selectedPoiCategories,
      poiFacetCounts: poiFacetCounts ?? this.poiFacetCounts,
      totalPoiCount: totalPoiCount ?? this.totalPoiCount,
      totalPostCount: totalPostCount ?? this.totalPostCount,
      moveToLocation: moveToLocation,
    );
  }

  @override
  List<Object?> get props => [
        mapItems,
        zoom,
        bounds,
        sourceMode,
        sortMode,
        selectedPoiCategories,
        poiFacetCounts,
        totalPoiCount,
        totalPostCount,
        moveToLocation,
      ];
}
