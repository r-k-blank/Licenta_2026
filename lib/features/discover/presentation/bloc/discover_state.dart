import 'package:latlong2/latlong.dart';
import 'package:flutter_map/flutter_map.dart';
import '../../../trips/domain/entities/activity.dart';

abstract class DiscoverState {}

class DiscoverInitial extends DiscoverState {}
class DiscoverLoading extends DiscoverState {}
class DiscoverError extends DiscoverState { final String message; DiscoverError(this.message); }

class DiscoverLoaded extends DiscoverState {
  final List<Activity> places;
  final String? selectedCountryName;
  final List<LatLng> countryBorderPoints;
  final LatLngBounds? countryBounds;
  final LatLng? moveToLocation;
  final double? moveToZoom;

  DiscoverLoaded(
    this.places, {
    this.selectedCountryName,
    this.countryBorderPoints = const [],
    this.countryBounds,
    this.moveToLocation,
    this.moveToZoom,
  });
}