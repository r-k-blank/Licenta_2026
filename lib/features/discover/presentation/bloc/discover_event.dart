abstract class DiscoverEvent {}

class DiscoverMapMoved extends DiscoverEvent {
  final double lat;
  final double lon;
  final double zoom;
  DiscoverMapMoved({required this.lat, required this.lon, required this.zoom});
}

class DiscoverMapClicked extends DiscoverEvent {
  final double lat;
  final double lon;
  final double zoom;
  DiscoverMapClicked({required this.lat, required this.lon, required this.zoom});
}

class DiscoverSearchRequested extends DiscoverEvent {
  final String query;
  DiscoverSearchRequested(this.query);
}