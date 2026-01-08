import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:my_atlas/features/social/data/repositories/post_repository.dart';

import '../../../../core/constants/app_colors.dart';
import '../../presentation/bloc/discover_bloc.dart';
import '../../presentation/bloc/discover_event.dart';
import '../../presentation/bloc/discover_state.dart';
import '../../../trips/domain/entities/activity.dart';
import '../../../trips/domain/repositories/trip_repository.dart';
import '../../../social/data/models/post_model.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  
  LatLng? _myLocation; 

  List<Activity> _places = [];
  List<LatLng> _countryBorder = [];
  String? _selectedCountry;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 1), () {
      _determinePosition();
    });
  }

  Future<void> _determinePosition() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }
    
    if (permission == LocationPermission.deniedForever) return;

    final position = await Geolocator.getCurrentPosition();
    
    if (mounted) {
      setState(() {
        _myLocation = LatLng(position.latitude, position.longitude);
      });
    }
  }

  void _onPositionChanged(MapCamera camera, bool hasGesture) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    
    _debounce = Timer(const Duration(milliseconds: 600), () {
      context.read<DiscoverBloc>().add(DiscoverMapMoved(
        lat: camera.center.latitude,
        lon: camera.center.longitude,
        zoom: camera.zoom,
      ));
    });
  }

  void _onMapTap(TapPosition tapPos, LatLng point) {
    context.read<DiscoverBloc>().add(DiscoverMapClicked(
      lat: point.latitude,
      lon: point.longitude,
      zoom: _mapController.camera.zoom,
    ));
  }

  void _performSearch() {
    if (_searchController.text.isNotEmpty) {
      FocusScope.of(context).unfocus();
      context.read<DiscoverBloc>().add(DiscoverSearchRequested(_searchController.text));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BlocListener<DiscoverBloc, DiscoverState>(
        listener: (context, state) {
          if (state is DiscoverLoaded) {
            setState(() {
              _places = state.places;
              
              if (state.selectedCountryName != null && state.selectedCountryName != _selectedCountry) {
                _selectedCountry = state.selectedCountryName;
                _countryBorder = state.countryBorderPoints;
                
                if (state.countryBounds != null) {
                  _mapController.fitCamera(
                    CameraFit.bounds(
                      bounds: state.countryBounds!,
                      padding: const EdgeInsets.all(50),
                    ),
                  );
                }
              }

              if (state.moveToLocation != null) {
                _mapController.move(state.moveToLocation!, state.moveToZoom ?? 13.0);
              }
            });
          }
          if (state is DiscoverError) {
             ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.message)));
          }
        },
        child: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: const LatLng(48.0, 15.0),
                initialZoom: 4.0,
                minZoom: 2.0,
                maxZoom: 18.0,
                onPositionChanged: _onPositionChanged,
                onTap: _onMapTap,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png',
                  subdomains: const ['a', 'b', 'c', 'd'],
                  userAgentPackageName: 'com.atlas.app',
                ),

                if (_countryBorder.isNotEmpty)
                  PolygonLayer(
                    polygons: [
                      Polygon(
                        points: _countryBorder,
                        color: AppColors.secondary.withOpacity(0.2),
                        borderColor: AppColors.secondary,
                        borderStrokeWidth: 3,
                      ),
                    ],
                  ),

                MarkerLayer(
                  markers: [
                    if (_myLocation != null)
                      Marker(
                        point: _myLocation!,
                        width: 24,
                        height: 24,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.blueAccent,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: const [BoxShadow(blurRadius: 5, color: Colors.black26)],
                          ),
                        ),
                      ),

                    ..._places.map((place) {
                      return Marker(
                        point: LatLng(place.latitude, place.longitude),
                        width: 40,
                        height: 40,
                        child: GestureDetector(
                          onTap: () => _showPlaceDetails(context, place),
                          child: Container(
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [BoxShadow(blurRadius: 5, color: Colors.black26)],
                            ),
                            child: Icon(_getIconForType(place.type), color: AppColors.primary, size: 24),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ],
            ),

            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: const [BoxShadow(blurRadius: 10, color: Colors.black12)],
                  ),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: "Search...",
                      prefixIcon: const Icon(Icons.search, color: AppColors.primary),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.arrow_forward, color: AppColors.secondary),
                        onPressed: _performSearch,
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                    onSubmitted: (_) => _performSearch(),
                  ),
                ),
              ),
            ),

            if (_selectedCountry != null)
              Positioned(
                top: 80,
                left: 20,
                right: 20,
                child: Card(
                  color: Colors.white.withOpacity(0.95),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Exploring",
                              style: TextStyle(color: Colors.grey[600], fontSize: 12),
                            ),
                            Text(
                              _selectedCountry!,
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            setState(() {
                              _selectedCountry = null;
                              _countryBorder = [];
                              _mapController.move(const LatLng(48.0, 15.0), 4.0);
                            });
                          },
                        )
                      ],
                    ),
                  ),
                ),
              ),

            Positioned(
              bottom: 100,
              right: 20,
              child: FloatingActionButton(
                heroTag: 'gps_fab',
                backgroundColor: Colors.white,
                child: const Icon(Icons.my_location, color: Colors.blue),
                onPressed: () {
                  if (_myLocation != null) {
                    _mapController.move(_myLocation!, 14.0);
                    context.read<DiscoverBloc>().add(DiscoverMapMoved(
                      lat: _myLocation!.latitude,
                      lon: _myLocation!.longitude,
                      zoom: 14.0,
                    ));
                  } else {
                     _determinePosition();
                  }
                },
              ),
            ),

            BlocBuilder<DiscoverBloc, DiscoverState>(
              builder: (context, state) {
                if (state is DiscoverLoading) {
                  return const Center(child: CircularProgressIndicator());
                }
                return const SizedBox.shrink();
              },
            ),
          ],
        ),
      ),
    );
  }

  IconData _getIconForType(String type) {
    if (type.contains('museum')) return Icons.museum;
    if (type.contains('food')) return Icons.restaurant;
    if (type.contains('park')) return Icons.park;
    return Icons.camera_alt;
  }
  
  void _showPlaceDetails(BuildContext context, Activity place) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.5,
          maxChildSize: 0.9,
          builder: (_, scrollController) {
            final tripRepo = context.read<TripRepository>();

            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.all(20),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(place.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                            Text(place.type.toUpperCase(), style: const TextStyle(color: Colors.grey)),
                          ],
                        ),
                      ),
                      
                      // 🔥 TOGGLE WISHLIST ÎN DISCOVER
                      StreamBuilder<List<Activity>>(
                        stream: tripRepo.getWishlist(),
                        builder: (context, snapshot) {
                          final wishlist = snapshot.data ?? [];
                          final isSaved = wishlist.any((act) => act.title == place.title);

                          return IconButton(
                            icon: Icon(
                              isSaved ? Icons.favorite : Icons.favorite_border,
                              size: 30,
                              color: Colors.red,
                            ),
                            onPressed: () {
                              if (isSaved) {
                                (tripRepo as dynamic).removeFromWishlist(place.title);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text("Removed from Wishlist")),
                                );
                              } else {
                                tripRepo.addToWishlist(place);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text("Added to Wishlist! ❤️")),
                                );
                              }
                            },
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  
                  const Text("Community Photos", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 150,
                    child: StreamBuilder<List<PostModel>>(
                      stream: context.read<PostRepository>().getPostsForLocation(place.title),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                        
                        final posts = snapshot.data ?? [];
                        if (posts.isEmpty) {
                          return Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(10)),
                            child: const Text("No photos yet. Visit & upload!"),
                          );
                        }

                        return ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: posts.length,
                          itemBuilder: (context, index) {
                            final post = posts[index];
                            // 👇 FIX: Luăm prima poză din lista de items a postării
                            final imageUrl = post.items.isNotEmpty ? post.items.first.imageUrl : '';

                            if (imageUrl.isEmpty) return const SizedBox.shrink();

                            return Container(
                              width: 150,
                              margin: const EdgeInsets.only(right: 10),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                image: DecorationImage(
                                  image: NetworkImage(imageUrl),
                                  fit: BoxFit.cover,
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 50),
                    ),
                    child: const Text("Close"),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}