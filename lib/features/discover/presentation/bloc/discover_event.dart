import 'package:equatable/equatable.dart';
import 'package:flutter_map/flutter_map.dart';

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