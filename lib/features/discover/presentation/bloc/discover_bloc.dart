import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:latlong2/latlong.dart';
import 'package:rxdart/rxdart.dart';

import '../../domain/repositories/map_repository.dart';
import 'discover_event.dart';
import 'discover_state.dart';

class DiscoverBloc extends Bloc<DiscoverEvent, DiscoverState> {
  final MapRepository _mapRepository;
  LatLng? _lastFetchCenter;

  DiscoverBloc({required MapRepository mapRepository})
      : _mapRepository = mapRepository,
        super(const DiscoverInitial()) {
    
    // UI Update rapid
    on<MapCameraMoved>((event, emit) {
      if (state is DiscoverLoaded) {
        emit((state as DiscoverLoaded).copyWith(
          zoom: event.zoom,
          bounds: event.bounds,
          moveToLocation: null, // Resetăm comanda de move
        ));
      }
    });

    // API Call cu Debounce
    on<MapCameraIdle>(
      _onMapIdle,
      transformer: (events, mapper) => events
          .debounceTime(const Duration(milliseconds: 500))
          .asyncExpand(mapper),
    );

    // Search
    on<MapSearchRequested>(_onSearchRequested);
  }

  Future<void> _onMapIdle(MapCameraIdle event, Emitter<DiscoverState> emit) async {
    final currentCenter = event.bounds.center;

    // --- ANTI-SPAM LOGIC ---
    if (_lastFetchCenter != null) {
      final distance = const Distance().as(LengthUnit.Kilometer, _lastFetchCenter!, currentCenter);
      bool zoomChanged = false;
      if (state is DiscoverLoaded) {
        zoomChanged = ((state as DiscoverLoaded).zoom - event.zoom).abs() > 1.0;
      }
      // Dacă ne-am mișcat puțin (<2km) și zoom-ul e cam la fel, nu facem request.
      if (distance < 2.0 && !zoomChanged) return;
    }
    _lastFetchCenter = currentCenter;
    // -----------------------

    // Emit state curent
    final currentState = state is DiscoverLoaded 
        ? (state as DiscoverLoaded) 
        : const DiscoverLoaded();
    
    emit(currentState.copyWith(zoom: event.zoom, bounds: event.bounds));

    try {
      // Fetch date (Postări + POI)
      // MapRepository se ocupă de cache și decizia dacă aduce POI sau nu (bazat pe zoom)
      final items = await _mapRepository.getMapItems(
        bounds: event.bounds,
        zoom: event.zoom,
      );

      emit(currentState.copyWith(
        mapItems: items,
        zoom: event.zoom,
        bounds: event.bounds,
      ));
    } catch (e) {
      print("DiscoverBloc Error: $e");
    }
  }

  Future<void> _onSearchRequested(MapSearchRequested event, Emitter<DiscoverState> emit) async {
    try {
      final location = await _mapRepository.searchCity(event.query);
      if (location != null) {
        final currentState = state is DiscoverLoaded ? (state as DiscoverLoaded) : const DiscoverLoaded();
        emit(currentState.copyWith(
          moveToLocation: location,
          zoom: 13.0,
        ));
      }
    } catch (e) { print(e); }
  }
  
}
