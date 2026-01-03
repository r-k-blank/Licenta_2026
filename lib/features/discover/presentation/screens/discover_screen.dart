import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart'; // Pachetul de hărți
import 'package:latlong2/latlong.dart'; // Coordonate
import 'package:geolocator/geolocator.dart'; // GPS
import '../../../../core/constants/app_colors.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  // Coordonate default (Centrul Europei/României)
  LatLng _currentLocation = const LatLng(45.9432, 24.9668);
  bool _isLoading = true;
  final MapController _mapController = MapController();

  @override
  void initState() {
    super.initState();
    _determinePosition();
  }

  // Funcția care cere permisiunea și ia locația
  Future<void> _determinePosition() async {
    bool serviceEnabled;
    LocationPermission permission;

    // 1. Verificăm dacă GPS-ul e pornit
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      setState(() => _isLoading = false);
      return;
    }

    // 2. Cerem permisiunea
    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        setState(() => _isLoading = false);
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      setState(() => _isLoading = false);
      return;
    }

    // 3. Obținem poziția curentă
    final position = await Geolocator.getCurrentPosition();
    setState(() {
      _currentLocation = LatLng(position.latitude, position.longitude);
      _isLoading = false;
    });
    
    // Mutăm harta pe poziția utilizatorului
    _mapController.move(_currentLocation, 13.0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // ---------------- STRATUL 1: HARTA ----------------
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _currentLocation,
              initialZoom: 6.0,
              minZoom: 3.0,
              maxZoom: 18.0,
            ),
            children: [
              // Harta de fundal (OpenStreetMap standard)
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.r_k_blank.my_atlas',
              ),
              
              // Marker pentru locația ta
              MarkerLayer(
                markers: [
                  if (!_isLoading)
                    Marker(
                      point: _currentLocation,
                      width: 80,
                      height: 80,
                      child: const Icon(
                        Icons.location_pin,
                        color: AppColors.secondary,
                        size: 40,
                      ),
                    ),
                ],
              ),
            ],
          ),

          // ---------------- STRATUL 2: UI (Search & Categories) ----------------
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Where to next?',
                        prefixIcon: const Icon(Icons.search, color: AppColors.primary),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                      ),
                    ),
                  ),
                ),
                // Aici poți adăuga înapoi lista de categorii (Chips) dacă vrei
              ],
            ),
          ),

          // ---------------- STRATUL 3: Buton de recentrare ----------------
          Positioned(
            right: 16,
            bottom: 100, // Mai sus de BottomBar
            child: FloatingActionButton(
              heroTag: 'gps_btn',
              backgroundColor: Colors.white,
              child: const Icon(Icons.my_location, color: AppColors.primary),
              onPressed: () {
                _mapController.move(_currentLocation, 15.0);
              },
            ),
          ),
        ],
      ),
    );
  }
}