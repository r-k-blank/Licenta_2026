import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import 'create_post_screen.dart';   // Ecranul vechi (Single)
import 'create_journey_screen.dart'; // Ecranul nou (Journey) - îl facem imediat

class CreatePostSelector extends StatelessWidget {
  const CreatePostSelector({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      height: 250, // Înălțimea BottomSheet-ului
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          Container(width: 40, height: 4, color: Colors.grey[300]),
          const SizedBox(height: 20),
          const Text(
            "What do you want to share?",
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              // BUTON 1: SINGLE PHOTO
              Expanded(
                child: _buildOptionCard(
                  context,
                  icon: Icons.camera_alt,
                  title: "Single Spot",
                  subtitle: "One photo, one location.",
                  color: Colors.blue.shade100,
                  onTap: () {
                    Navigator.pop(context); // Închidem selectorul
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const CreatePostScreen()),
                    );
                  },
                ),
              ),
              const SizedBox(width: 15),
              
              // BUTON 2: JOURNEY
              Expanded(
                child: _buildOptionCard(
                  context,
                  icon: Icons.map,
                  title: "Full Journey",
                  subtitle: "Share your trip itinerary.",
                  color: AppColors.secondary.withOpacity(0.2),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const CreateJourneyScreen()),
                    );
                  },
                ),
              ),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildOptionCard(BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          children: [
            Icon(icon, size: 30, color: Colors.black87),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: Colors.grey[800]),
            ),
          ],
        ),
      ),
    );
  }
}