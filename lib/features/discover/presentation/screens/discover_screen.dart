import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:my_atlas/features/social/presentation/widgets/feed_post_card.dart';

import '../../../../core/constants/app_colors.dart';
import '../../domain/entities/map_item.dart';
import '../bloc/discover_bloc.dart';
import '../bloc/discover_event.dart';
import '../bloc/discover_state.dart';
import '../../../trips/domain/repositories/trip_repository.dart';
import '../../../trips/domain/entities/activity.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();

  LatLng? _myLocation;
  bool _isLoadingLocation = true;
  bool _isMapReady = false;

  @override
  void initState() {
    super.initState();
    _locateUser();
  }

  Future<void> _locateUser() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) throw Exception('Location services disabled');

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) throw Exception('Denied');
      }
      if (permission == LocationPermission.deniedForever)
        throw Exception('Permanent Denied');

      Position position = await Geolocator.getCurrentPosition();

      if (mounted) {
        setState(() {
          _myLocation = LatLng(position.latitude, position.longitude);
          _isLoadingLocation = false;
        });
        if (_isMapReady) {
          _mapController.move(_myLocation!, 13.0);
          Future.delayed(const Duration(milliseconds: 500), _triggerMapUpdate);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _myLocation = const LatLng(48.8566, 2.3522); // Paris fallback
          _isLoadingLocation = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BlocConsumer<DiscoverBloc, DiscoverState>(
        listener: (context, state) {
          if (state is DiscoverError) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(state.message)));
          }
          // Navigare la Search
          if (state is DiscoverLoaded && state.moveToLocation != null) {
            final currentCenter = _mapController.camera.center;
            if (currentCenter != state.moveToLocation) {
              _mapController.move(state.moveToLocation!, 13.0);
            }
          }
        },
        builder: (context, state) {
          final List<MapItem> items = state is DiscoverLoaded
              ? state.mapItems
              : [];

          if (_isLoadingLocation) {
            return const Center(child: CircularProgressIndicator());
          }

          return Stack(
            children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _myLocation ?? const LatLng(48.8566, 2.3522),
                  initialZoom: 13.0,
                  minZoom: 2.0,
                  maxZoom: 18.0,
                  // Am scos onTap (nu mai apăsăm pe țări)
                  onMapReady: () {
                    _isMapReady = true;
                    _triggerMapUpdate();
                  },
                  onPositionChanged: (camera, hasGesture) {
                    if (_isMapReady) {
                      // Update UI state immediately
                      context.read<DiscoverBloc>().add(
                        MapCameraMoved(
                          bounds: camera.visibleBounds,
                          zoom: camera.zoom,
                        ),
                      );
                    }
                  },
                  onMapEvent: (event) {
                    // Trigger API call only when gesture ends (finger lifted)
                    if (_isMapReady && event is MapEventMoveEnd) {
                      _triggerMapUpdate();
                    }
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png',
                    subdomains: const ['a', 'b', 'c', 'd'],
                  ),

                  // CLUSTERING (Postări + POI)
                  MarkerClusterLayerWidget(
                    options: MarkerClusterLayerOptions(
                      maxClusterRadius: 45,
                      size: const Size(40, 40),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(50),
                      maxZoom: 15,
                      markers: _buildMarkers(items),
                      onClusterTap: (cluster) {
                        // Dacă suntem la zoom maxim și userul apasă pe cluster,
                        // înseamnă că sunt multe postări în exact același loc.
                        // Le deschidem într-un feed.
                        if (_mapController.camera.zoom >= 15) {
                          _showClusterFeed(context, cluster.markers);
                        }
                        // Altfel, cluster-ul face zoom automat (comportament default)
                      },
                      builder: (context, markers) {
                        return Container(
                          decoration: BoxDecoration(
                            color: AppColors.secondary,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                            boxShadow: const [
                              BoxShadow(blurRadius: 5, color: Colors.black26),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              markers.length.toString(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  // USER LOCATION
                  if (_myLocation != null)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _myLocation!,
                          width: 20,
                          height: 20,
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.blueAccent,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: const [
                                BoxShadow(blurRadius: 5, color: Colors.black26),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),

              // SEARCH BAR
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 8.0,
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: const [
                        BoxShadow(blurRadius: 10, color: Colors.black12),
                      ],
                    ),
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: "Search city (e.g. Rome, Tokyo)...",
                        prefixIcon: const Icon(
                          Icons.search,
                          color: AppColors.primary,
                        ),
                        suffixIcon: IconButton(
                          icon: const Icon(
                            Icons.arrow_forward,
                            color: AppColors.secondary,
                          ),
                          onPressed: _performSearch,
                        ),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 15,
                        ),
                      ),
                      onSubmitted: (_) => _performSearch(),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 0),
        child: FloatingActionButton(
          heroTag: 'gps_fab',
          backgroundColor: Colors.white,
          child: const Icon(Icons.my_location, color: Colors.blue),
          onPressed: () {
            if (_myLocation != null) {
              _mapController.move(_myLocation!, 14.0);
              _triggerMapUpdate();
            } else {
              _locateUser();
            }
          },
        ),
      ),
    );
  }

  void _performSearch() {
    if (_searchController.text.isNotEmpty) {
      FocusScope.of(context).unfocus();
      context.read<DiscoverBloc>().add(
        MapSearchRequested(_searchController.text),
      );
    }
  }

  void _triggerMapUpdate() {
    final bounds = _mapController.camera.visibleBounds;
    final zoom = _mapController.camera.zoom;
    context.read<DiscoverBloc>().add(MapCameraIdle(bounds: bounds, zoom: zoom));
  }

  List<Marker> _buildMarkers(List<MapItem> items) {
    return items.map((item) {
      return Marker(
        point: item.location,
        width: 40,
        height: 40,
        child: GestureDetector(
          onTap: () => _showItemDetails(item),
          child: _buildMarkerIcon(item),
        ),
      );
    }).toList();
  }

  Widget _buildMarkerIcon(MapItem item) {
    return switch (item) {
      // Postare: Arată poza userului sau poza postării
      MapItemPost p => Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black26)],
          image: DecorationImage(
            image: NetworkImage(p.post.items.first.imageUrl),
            fit: BoxFit.cover,
          ),
        ),
      ),
      // Locație din Backend (ATLAS)
      MapItemPlace p => Container(
        decoration: const BoxDecoration(
          color: Colors.blue, // Culoare distinctă pentru locurile tale
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(blurRadius: 2, color: Colors.black26)],
        ),
        child: Icon(
          _getIconForType(p.place.type),
          color: Colors.white,
          size: 20,
        ),
      ),
      // POI: Arată iconiță
      MapItemPoi p => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(blurRadius: 2, color: Colors.black12)],
        ),
        child: Icon(
          _getIconForType(p.poi.type),
          color: AppColors.primary,
          size: 20,
        ),
      ),
    };
  }

  IconData _getIconForType(String type) {
    final t = type.toLowerCase();
    if (t.contains('cafe')) return Icons.local_cafe;
    if (t.contains('pharmacy')) return Icons.local_pharmacy;
    if (t.contains('restaurant') || t.contains('food')) return Icons.restaurant;
    if (t.contains('park')) return Icons.park;
    if (t.contains('bank')) return Icons.account_balance;
    if (t.contains('atm')) return Icons.atm;
    if (t.contains('school') || t.contains('university')) return Icons.school;
    
    if (t.contains('museum')) return Icons.museum;
    return Icons.place;
  }

  // --- MENU DETALII (Wishlist / View Post) ---
  void _showItemDetails(MapItem item) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String title = "Unknown";
        String subtitle = "Map Item";
        IconData icon = Icons.place;

        if (item is MapItemPoi) {
          title = item.poi.title;
          subtitle = "Point of Interest (Mapbox)";
          icon = _getIconForType(item.poi.type);
        } else if (item is MapItemPost) {
          title = item.post.userName;
          subtitle = "Traveller Post";
          icon = Icons.person;
        } else if (item is MapItemPlace) {
          title = item.place.name;
          subtitle = "${item.place.type} • ${item.place.distanceMeters.toStringAsFixed(0)}m away";
          icon = _getIconForType(item.place.type);
        }

        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header comun
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.secondary.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      color: AppColors.secondary,
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          subtitle,
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // --- BUTON PENTRU PLACE (ATLAS BACKEND) ---
              if (item is MapItemPlace)
                Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blueAccent,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        icon: const Icon(Icons.directions, color: Colors.white),
                        label: const Text("Navigate", style: TextStyle(color: Colors.white)),
                        onPressed: () {
                          // TODO: Launch Google Maps / Waze
                          Navigator.pop(ctx);
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                     SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        icon: const Icon(Icons.favorite_border, color: Colors.white),
                        label: const Text("Add to Wishlist", style: TextStyle(color: Colors.white)),
                        onPressed: () {
                          // Creem un Activity din PlaceModel pentru wishlist
                          final activity = Activity(
                            id: item.place.id,
                            title: item.place.name,
                            time: DateTime.now(),
                            type: item.place.type,
                            latitude: item.place.latitude,
                            longitude: item.place.longitude,
                          );
                          context.read<TripRepository>().addToWishlist(activity);
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text("${item.place.name} saved to Wishlist!"),
                              backgroundColor: Colors.green,
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),


              // --- BUTON PENTRU POI (Locație Mapbox) ---
              if (item is MapItemPoi)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(
                      Icons.favorite_border,
                      color: Colors.white,
                    ),
                    label: const Text(
                      "Add to Wishlist",
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                    onPressed: () {
                      context.read<TripRepository>().addToWishlist(item.poi);
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text("${item.poi.title} saved to Wishlist!"),
                          backgroundColor: Colors.green,
                        ),
                      );
                    },
                  ),
                ),

              // --- BUTON PENTRU POSTARE USER ---
              if (item is MapItemPost)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(ctx); // 1. Închidem meniul de jos (BottomSheet)
                      
                      // 2. Navigăm la un ecran nou care conține doar acea postare
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => Scaffold(
                            appBar: AppBar(
                              title: const Text("Post Details", style: TextStyle(color: AppColors.primary)),
                              backgroundColor: Colors.white,
                              iconTheme: const IconThemeData(color: AppColors.primary),
                              elevation: 0,
                            ),
                            // Reutilizăm FeedPostCard pe care îl ai deja creat!
                            body: SingleChildScrollView(
                              padding: const EdgeInsets.only(top: 10),
                              child: FeedPostCard(post: item.post),
                            ),
                          ),
                        ),
                      );
                    },
                    child: const Text("View Post Details"),
                  ),
                ),

              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
  }

  // 👇 Funcție NOUĂ pentru Feed Comun (Cluster)
  void _showClusterFeed(BuildContext context, List<Marker> markers) {
    // Extragem itemii din markeri (e puțin trick, dar markerii noștri sunt construiți din items)
    // Deoarece flutter_map nu leagă direct markerul de obiectul de date,
    // afișăm doar un mesaj generic sau navigăm la o listă generală.

    // O soluție mai bună: Când construim markerul, îi dăm un Key cu ID-ul itemului.
    // Dar pentru rapiditate, deschidem doar un dialog informativ:

    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                "${markers.length} Items Here",
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Divider(),
              const SizedBox(height: 10),
              const Text(
                "Zoom in more to see individual posts, or browse the Community Feed.",
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text("Close"),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
