import 'package:equatable/equatable.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../domain/entities/map_item.dart';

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
  
  // Doar pentru a muta harta la Search
  final LatLng? moveToLocation;

  const DiscoverLoaded({
    this.mapItems = const [],
    this.zoom = 13.0,
    this.bounds,
    this.moveToLocation,
  });

  DiscoverLoaded copyWith({
    List<MapItem>? mapItems,
    double? zoom,
    LatLngBounds? bounds,
    LatLng? moveToLocation,
  }) {
    return DiscoverLoaded(
      mapItems: mapItems ?? this.mapItems,
      zoom: zoom ?? this.zoom,
      bounds: bounds ?? this.bounds,
      moveToLocation: moveToLocation,
    );
  }

  @override
  List<Object?> get props => [mapItems, zoom, bounds, moveToLocation];
}