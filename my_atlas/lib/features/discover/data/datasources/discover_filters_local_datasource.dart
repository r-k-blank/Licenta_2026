import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/repositories/map_repository.dart';

class DiscoverFilterSettings {
  final DiscoverSourceMode sourceMode;
  final DiscoverSortMode sortMode;
  final List<String> selectedPoiCategories;

  const DiscoverFilterSettings({
    required this.sourceMode,
    required this.sortMode,
    required this.selectedPoiCategories,
  });
}

class DiscoverFiltersLocalDataSource {
  static const String _sourceModeKey = 'discover.source_mode';
  static const String _sortModeKey = 'discover.sort_mode';
  static const String _poiCategoriesKey = 'discover.poi_categories';

  static const Set<String> _allowedCategories = {
    'food',
    'culture',
    'nature',
    'shopping',
    'stay',
    'transport',
    'health',
    'other',
  };

  Future<DiscoverFilterSettings> load() async {
    final prefs = await SharedPreferences.getInstance();

    final sourceMode = _parseSourceMode(prefs.getString(_sourceModeKey));
    final sortMode = _parseSortMode(prefs.getString(_sortModeKey));
    final categories = _normalizeCategories(
      prefs.getStringList(_poiCategoriesKey) ?? const [],
    );

    return DiscoverFilterSettings(
      sourceMode: sourceMode,
      sortMode: sortMode,
      selectedPoiCategories: categories,
    );
  }

  Future<void> save(DiscoverFilterSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    final normalizedCategories = _normalizeCategories(
      settings.selectedPoiCategories,
    );

    await prefs.setString(_sourceModeKey, settings.sourceMode.name);
    await prefs.setString(_sortModeKey, settings.sortMode.name);
    await prefs.setStringList(_poiCategoriesKey, normalizedCategories);
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sourceModeKey);
    await prefs.remove(_sortModeKey);
    await prefs.remove(_poiCategoriesKey);
  }

  DiscoverSourceMode _parseSourceMode(String? raw) {
    if (raw == null) return DiscoverSourceMode.mixed;
    for (final mode in DiscoverSourceMode.values) {
      if (mode.name == raw) return mode;
    }
    return DiscoverSourceMode.mixed;
  }

  DiscoverSortMode _parseSortMode(String? raw) {
    if (raw == null) return DiscoverSortMode.nearest;
    for (final mode in DiscoverSortMode.values) {
      if (mode.name == raw) return mode;
    }
    return DiscoverSortMode.nearest;
  }

  List<String> _normalizeCategories(Iterable<String> categories) {
    final normalized = categories
        .map((item) => item.trim().toLowerCase())
        .where((item) => item.isNotEmpty && _allowedCategories.contains(item))
        .toSet()
        .toList()
      ..sort();
    return normalized;
  }
}
