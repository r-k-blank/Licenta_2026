import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_map/flutter_map.dart';
import '../../data/datasources/opentripmap_service.dart'; // Păstrăm DOAR pentru conturul țărilor (Nominatim)
import '../../data/datasources/mapbox_service.dart';      // Folosim pentru locuri
import 'discover_event.dart';
import 'discover_state.dart';

class DiscoverBloc extends Bloc<DiscoverEvent, DiscoverState> {
  final OpenTripMapService _otmService; // Doar pentru țări
  final MapboxService _mapboxService;   // Pentru locuri și search

  DiscoverBloc() 
      : _otmService = OpenTripMapService(),
        _mapboxService = MapboxService(),
        super(DiscoverInitial()) {
    
    // 1. CLICK PE HARTĂ (SELECTARE ȚARĂ) - Rămâne neschimbat, e bun
    on<DiscoverMapClicked>((event, emit) async {
      if (event.zoom < 9) { // Am scăzut puțin pragul
        emit(DiscoverLoading());
        
        // Folosim OTM Service (care cheamă Nominatim) pentru contur
        final countryData = await _otmService.getCountryDetails(event.lat, event.lon);
        
        if (countryData != null) {
          final List<LatLng> borderPoints = _parseGeoJson(countryData['geometry']);
          final bbox = countryData['bbox'];
          final bounds = LatLngBounds(
            LatLng(double.parse(bbox[0]), double.parse(bbox[2])),
            LatLng(double.parse(bbox[1]), double.parse(bbox[3])),
          );

          emit(DiscoverLoaded(
            const [], 
            selectedCountryName: countryData['name'],
            countryBorderPoints: borderPoints,
            countryBounds: bounds,
          ));
        } else {
          emit(DiscoverError("No country found here."));
        }
      } 
    });

    // 2. MIȘCARE HARTĂ -> ÎNCĂRCARE LOCURI (FOLOSIM MAPBOX ACUM)
    on<DiscoverMapMoved>((event, emit) async {
       // Dacă zoom e decent
       if (event.zoom >= 10) {
         final currentState = state;
         List<LatLng> currentBorders = [];
         String? currentName;
         
         if (currentState is DiscoverLoaded) {
           currentBorders = currentState.countryBorderPoints;
           currentName = currentState.selectedCountryName;
         }

         try {
           // 👇 SCHIMBARE: Folosim Mapbox aici
           final places = await _mapboxService.getPlacesAround(event.lat, event.lon);
           
           emit(DiscoverLoaded(
             places,
             selectedCountryName: currentName,
             countryBorderPoints: currentBorders,
           ));
         } catch (e) {
           print("Eroare Mapbox Places: $e");
         }
       }
    });

    // 3. SEARCH (Rămâne pe Mapbox)
    on<DiscoverSearchRequested>((event, emit) async {
      emit(DiscoverLoading());
      try {
        final coords = await _mapboxService.getCityCoordinates(event.query);
        if (coords != null) {
          final lat = coords['lat']!;
          final lon = coords['lon']!;
          
          // Imediat ce găsim orașul, căutăm și locuri acolo
          final places = await _mapboxService.getPlacesAround(lat, lon);
          
          emit(DiscoverLoaded(
            places, 
            moveToLocation: LatLng(lat, lon),
            moveToZoom: 14.0
          ));
        } else {
          emit(DiscoverError("Location not found"));
        }
      } catch (e) {
        emit(DiscoverError("Search failed: $e"));
      }
    });
  }

  List<LatLng> _parseGeoJson(dynamic geometry) {
    List<LatLng> points = [];
    try {
      if (geometry['type'] == 'Polygon') {
        final coords = geometry['coordinates'][0] as List;
        for (var point in coords) points.add(LatLng(point[1].toDouble(), point[0].toDouble()));
      } else if (geometry['type'] == 'MultiPolygon') {
        final coords = geometry['coordinates'][0][0] as List;
        for (var point in coords) points.add(LatLng(point[1].toDouble(), point[0].toDouble()));
      }
    } catch (e) { print(e); }
    return points;
  }
}