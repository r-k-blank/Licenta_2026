import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:latlong2/latlong.dart';
import 'package:rxdart/rxdart.dart';

import '../../data/datasources/discover_filters_local_datasource.dart';
import '../../domain/repositories/map_repository.dart';
import 'discover_event.dart';
import 'discover_state.dart';

class DiscoverBloc extends Bloc<DiscoverEvent, DiscoverState> {
  final MapRepository _mapRepository;
  final DiscoverFiltersLocalDataSource _filtersLocalDataSource;

  static const Set<String> _allowedPoiCategories = {
    'food',
    'culture',
    'nature',
    'shopping',
    'stay',
    'transport',
    'health',
    'other',
  };

  LatLng? _lastFetchCenter;
  double? _lastFetchZoom;
  String _lastFilterFingerprint = '';

  DiscoverBloc({
    required MapRepository mapRepository,
    DiscoverFiltersLocalDataSource? filtersLocalDataSource,
  })
      : _mapRepository = mapRepository,
        _filtersLocalDataSource =
            filtersLocalDataSource ?? DiscoverFiltersLocalDataSource(),
        super(const DiscoverInitial()) {
    // UI update rapid
    on<MapCameraMoved>(_onMapCameraMoved);

    // API call cu debounce
    on<MapCameraIdle>(
      _onMapIdle,
      transformer: (events, mapper) => events
          .debounceTime(const Duration(milliseconds: 500))
          .asyncExpand(mapper),
    );

    // Search
    on<MapSearchRequested>(_onSearchRequested);

    // Faceted filters
    on<DiscoverSourceModeChanged>(_onSourceModeChanged);
    on<DiscoverSortModeChanged>(_onSortModeChanged);
    on<DiscoverPoiCategoryToggled>(_onPoiCategoryToggled);
    on<DiscoverPoiCategoriesCleared>(_onPoiCategoriesCleared);
    on<DiscoverFiltersRestoreRequested>(_onFiltersRestoreRequested);

    _restorePersistedFilters();
  }

  void _onMapCameraMoved(MapCameraMoved event, Emitter<DiscoverState> emit) {
    final current = _ensureLoadedState();
    emit(
      current.copyWith(
        zoom: event.zoom,
        bounds: event.bounds,
        moveToLocation: null,
      ),
    );
  }

  Future<void> _onMapIdle(
    MapCameraIdle event,
    Emitter<DiscoverState> emit,
  ) async {
    final current = _ensureLoadedState();
    final updated = current.copyWith(
      zoom: event.zoom,
      bounds: event.bounds,
      moveToLocation: null,
    );
    emit(updated);
    await _fetchMapItems(emit, updated, force: false);
  }

  Future<void> _onSourceModeChanged(
    DiscoverSourceModeChanged event,
    Emitter<DiscoverState> emit,
  ) async {
    final current = _ensureLoadedState();
    if (current.sourceMode == event.sourceMode) return;

    final updated = current.copyWith(
      sourceMode: event.sourceMode,
      moveToLocation: null,
    );
    emit(updated);
    await _persistFilters(updated);
    await _fetchMapItems(emit, updated, force: true);
  }

  Future<void> _onSortModeChanged(
    DiscoverSortModeChanged event,
    Emitter<DiscoverState> emit,
  ) async {
    final current = _ensureLoadedState();
    if (current.sortMode == event.sortMode) return;

    final updated = current.copyWith(
      sortMode: event.sortMode,
      moveToLocation: null,
    );
    emit(updated);
    await _persistFilters(updated);
    await _fetchMapItems(emit, updated, force: true);
  }

  Future<void> _onPoiCategoryToggled(
    DiscoverPoiCategoryToggled event,
    Emitter<DiscoverState> emit,
  ) async {
    final current = _ensureLoadedState();
    final category = event.category.trim().toLowerCase();
    if (category.isEmpty || !_allowedPoiCategories.contains(category)) return;

    final categories = [...current.selectedPoiCategories];
    if (categories.contains(category)) {
      categories.remove(category);
    } else {
      categories.add(category);
    }
    final normalizedCategories = _normalizeCategories(categories);

    final updated = current.copyWith(
      selectedPoiCategories: normalizedCategories,
      moveToLocation: null,
    );
    emit(updated);
    await _persistFilters(updated);
    await _fetchMapItems(emit, updated, force: true);
  }

  Future<void> _onPoiCategoriesCleared(
    DiscoverPoiCategoriesCleared event,
    Emitter<DiscoverState> emit,
  ) async {
    final current = _ensureLoadedState();
    if (current.selectedPoiCategories.isEmpty) return;

    final updated = current.copyWith(
      selectedPoiCategories: const [],
      moveToLocation: null,
    );
    emit(updated);
    await _persistFilters(updated);
    await _fetchMapItems(emit, updated, force: true);
  }

  Future<void> _onFiltersRestoreRequested(
    DiscoverFiltersRestoreRequested event,
    Emitter<DiscoverState> emit,
  ) async {
    final current = _ensureLoadedState();
    final normalizedCategories = _normalizeCategories(event.selectedPoiCategories);

    final unchanged = current.sourceMode == event.sourceMode &&
        current.sortMode == event.sortMode &&
        _listsEqual(current.selectedPoiCategories, normalizedCategories);

    if (unchanged) return;

    final updated = current.copyWith(
      sourceMode: event.sourceMode,
      sortMode: event.sortMode,
      selectedPoiCategories: normalizedCategories,
      moveToLocation: null,
    );
    emit(updated);
    await _fetchMapItems(emit, updated, force: true);
  }

  Future<void> _fetchMapItems(
    Emitter<DiscoverState> emit,
    DiscoverLoaded currentState, {
    required bool force,
  }) async {
    final bounds = currentState.bounds;
    if (bounds == null) return;

    final currentCenter = bounds.center;
    final filterFingerprint = _buildFilterFingerprint(currentState);

    if (!force && _lastFetchCenter != null) {
      final distanceMeters = const Distance().as(
        LengthUnit.Meter,
        _lastFetchCenter!,
        currentCenter,
      );
      final zoomChanged = _lastFetchZoom == null
          ? true
          : (_lastFetchZoom! - currentState.zoom).abs() > 0.5;
      final filtersChanged = _lastFilterFingerprint != filterFingerprint;

      if (distanceMeters < 500 && !zoomChanged && !filtersChanged) {
        print(
          '⏭️ [Discover] Skip fetch: moved ${distanceMeters.toStringAsFixed(0)}m, zoom unchanged, filters unchanged',
        );
        return;
      }
    }

    _lastFetchCenter = currentCenter;
    _lastFetchZoom = currentState.zoom;
    _lastFilterFingerprint = filterFingerprint;

    try {
      final result = await _mapRepository.getMapItems(
        bounds: bounds,
        zoom: currentState.zoom,
        sourceMode: currentState.sourceMode,
        sortMode: currentState.sortMode,
        selectedPoiCategories: currentState.selectedPoiCategories,
      );

      emit(
        currentState.copyWith(
          mapItems: result.items,
          poiFacetCounts: result.poiFacetCounts,
          totalPoiCount: result.totalPoiCount,
          totalPostCount: result.totalPostCount,
          moveToLocation: null,
        ),
      );
    } catch (e) {
      print('❌ [DiscoverBloc] Error loading map items: $e');
      emit(DiscoverError('Failed to load map items'));
      emit(currentState);
    }
  }

  String _buildFilterFingerprint(DiscoverLoaded state) {
    final categories = [...state.selectedPoiCategories]..sort();
    return '${state.sourceMode.name}|${state.sortMode.name}|${categories.join(',')}';
  }

  Future<void> _restorePersistedFilters() async {
    try {
      final settings = await _filtersLocalDataSource.load();
      if (isClosed) return;
      add(
        DiscoverFiltersRestoreRequested(
          sourceMode: settings.sourceMode,
          sortMode: settings.sortMode,
          selectedPoiCategories: settings.selectedPoiCategories,
        ),
      );
    } catch (e) {
      print('❌ [DiscoverBloc] Failed to restore discover filters: $e');
    }
  }

  Future<void> _persistFilters(DiscoverLoaded state) async {
    try {
      await _filtersLocalDataSource.save(
        DiscoverFilterSettings(
          sourceMode: state.sourceMode,
          sortMode: state.sortMode,
          selectedPoiCategories: _normalizeCategories(
            state.selectedPoiCategories,
          ),
        ),
      );
    } catch (e) {
      print('❌ [DiscoverBloc] Failed to persist discover filters: $e');
    }
  }

  List<String> _normalizeCategories(Iterable<String> categories) {
    final normalized = categories
        .map((item) => item.trim().toLowerCase())
        .where((item) => item.isNotEmpty && _allowedPoiCategories.contains(item))
        .toSet()
        .toList()
      ..sort();
    return normalized;
  }

  bool _listsEqual(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<void> _onSearchRequested(
    MapSearchRequested event,
    Emitter<DiscoverState> emit,
  ) async {
    try {
      final location = await _mapRepository.searchCity(event.query);
      if (location != null) {
        final current = _ensureLoadedState();
        emit(
          current.copyWith(
            moveToLocation: location,
            zoom: 13.0,
          ),
        );
      }
    } catch (e) {
      print('❌ [DiscoverBloc] Search error: $e');
    }
  }

  DiscoverLoaded _ensureLoadedState() {
    if (state is DiscoverLoaded) {
      return state as DiscoverLoaded;
    }
    return const DiscoverLoaded();
  }
}
