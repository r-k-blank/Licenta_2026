import 'package:equatable/equatable.dart';
import 'package:flutter_map/flutter_map.dart';
import '../../domain/repositories/map_repository.dart';

abstract class DiscoverEvent extends Equatable {
  const DiscoverEvent();
  @override
  List<Object?> get props => [];
}

// Doar mișcare pentru update UI
class MapCameraMoved extends DiscoverEvent {
  final LatLngBounds bounds;
  final double zoom;
  const MapCameraMoved({required this.bounds, required this.zoom});
  
  @override
  List<Object?> get props => [bounds, zoom];
}

// Oprire pentru API Call
class MapCameraIdle extends DiscoverEvent {
  final LatLngBounds bounds;
  final double zoom;
  const MapCameraIdle({required this.bounds, required this.zoom});
  @override
  List<Object?> get props => [bounds, zoom];
}

// Căutare oraș
class MapSearchRequested extends DiscoverEvent {
  final String query;
  const MapSearchRequested(this.query);
  @override
  List<Object?> get props => [query];
}

class DiscoverSourceModeChanged extends DiscoverEvent {
  final DiscoverSourceMode sourceMode;
  const DiscoverSourceModeChanged(this.sourceMode);

  @override
  List<Object?> get props => [sourceMode];
}

class DiscoverSortModeChanged extends DiscoverEvent {
  final DiscoverSortMode sortMode;
  const DiscoverSortModeChanged(this.sortMode);

  @override
  List<Object?> get props => [sortMode];
}

class DiscoverPoiCategoryToggled extends DiscoverEvent {
  final String category;
  const DiscoverPoiCategoryToggled(this.category);

  @override
  List<Object?> get props => [category];
}

class DiscoverPoiCategoriesCleared extends DiscoverEvent {
  const DiscoverPoiCategoriesCleared();
}

class DiscoverFiltersRestoreRequested extends DiscoverEvent {
  final DiscoverSourceMode sourceMode;
  final DiscoverSortMode sortMode;
  final List<String> selectedPoiCategories;

  const DiscoverFiltersRestoreRequested({
    required this.sourceMode,
    required this.sortMode,
    required this.selectedPoiCategories,
  });

  @override
  List<Object?> get props => [sourceMode, sortMode, selectedPoiCategories];
}
