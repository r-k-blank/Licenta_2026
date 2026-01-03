import 'package:flutter/material.dart';

class TripCard extends StatelessWidget {
  final String title;
  final String date;
  final String budget;
  final String imageUrl;
  final VoidCallback onTap;     // Funcția de navigare
  final VoidCallback onDelete;  // Funcția de ștergere

  const TripCard({
    super.key,
    required this.title,
    required this.date,
    required this.budget,
    required this.imageUrl,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 180,
      margin: const EdgeInsets.only(bottom: 16),
      child: Card(
        elevation: 4,
        // Clip.antiAlias este necesar pentru ca efectul de click să nu iasă din colțuri
        clipBehavior: Clip.antiAlias, 
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: InkWell( // 👈 AICI ERA LIPSA! Acest widget detectează apăsarea
          onTap: onTap, // 👈 Aici apelăm funcția primită
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 1. Imaginea de fundal
              Image.network(
                imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => 
                    Container(color: Colors.grey, child: const Icon(Icons.error)),
              ),
              // 2. Gradient negru
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black.withValues(alpha: 0.8)],
                  ),
                ),
              ),
              // 3. Textul și Butonul de Ștergere
              Positioned(
                left: 16,
                bottom: 16,
                right: 16,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded( // Folosim Expanded ca textul lung să nu iasă din ecran
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            "$date • $budget",
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                    // Buton de ștergere
                    // Îl punem într-un IconButton ca să aibă propria zonă de click
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.white70),
                      onPressed: onDelete, 
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}