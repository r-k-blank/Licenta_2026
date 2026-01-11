import 'package:latlong2/latlong.dart';
import '../../data/models/place_model.dart'; // Import PlaceModel
import '../../../social/data/models/post_model.dart';
import '../../../trips/domain/entities/activity.dart';

/// Clasa de bază închisă (Sealed).
/// Nimeni nu poate extinde această clasă în afara acestui fișier.
sealed class MapItem {
  final String id;
  final LatLng location;

  const MapItem({required this.id, required this.location});
}

/// Reprezintă o locație din PostGIS (Backend Propriu)
class MapItemPlace extends MapItem {
  final PlaceModel place;

  MapItemPlace({required this.place})
      : super(
          id: 'place_${place.id}',
          location: LatLng(place.latitude, place.longitude),
        );
}

/// Reprezintă o postare a unui utilizator (din Social)
class MapItemPost extends MapItem {
  final PostModel post;

  MapItemPost({required this.post})
      : super(
          id: 'post_${post.id}',
          // Asumăm că PostModel are itemi cu coordonate. Luăm prima poză ca ancoră.
          location: LatLng(
            post.items.first.latitude,
            post.items.first.longitude,
          ),
        );
}

/// Reprezintă un loc de interes (din Mapbox)
class MapItemPoi extends MapItem {
  final Activity poi;

  MapItemPoi({required this.poi})
      : super(
          id: 'poi_${poi.id}',
          location: LatLng(poi.latitude, poi.longitude),
        );
}