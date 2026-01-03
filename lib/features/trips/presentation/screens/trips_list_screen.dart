import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart'; // Pentru formatarea datei
import '../../../../core/constants/app_colors.dart';
import '../bloc/trip_bloc.dart';
import '../bloc/trip_event.dart';
import '../bloc/trip_state.dart';
import '../widgets/trip_card.dart';
import 'trip_detail_screen.dart'; // Asigură-te că ai fișierul ăsta, chiar și gol

class TripsListScreen extends StatelessWidget {
  const TripsListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'My Journeys',
          style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false, // Fără săgeată înapoi dacă e în tab bar
      ),
      // 👇 AICI ESTE BLoC-ul ÎN ACȚIUNE
      body: BlocBuilder<TripBloc, TripState>(
        builder: (context, state) {
          // CAZ 1: Se încarcă
          if (state is TripLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          
          // CAZ 2: Eroare
          if (state is TripError) {
            return Center(child: Text('Error: ${state.message}'));
          }

          // CAZ 3: Avem date (sau lista e goală)
          if (state is TripLoaded) {
            if (state.trips.isEmpty) {
              return _buildEmptyState();
            }
            
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: state.trips.length,
              itemBuilder: (context, index) {
                final trip = state.trips[index];
                return TripCard(
                  title: trip.title,
                  // Formatăm data (ex: 12 Oct 2023)
                  date: DateFormat('d MMM yyyy').format(trip.startDate),
                  budget: "€${trip.budget.toStringAsFixed(0)}",
                  imageUrl: trip.imageUrl,
                  onTap: () {
                    // Navigare către detalii (o vom face mai târziu completă)
                     Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => TripDetailScreen(trip: trip), // Dacă ai eroare aici, comentează linia temporar
                      ),
                    );
                  },
                  onDelete: () {
                    // Ștergere reală din Firebase
                    context.read<TripBloc>().add(DeleteTripPressed(trip.id));
                  },
                );
              },
            );
          }

          return const SizedBox.shrink();
        },
      ),
      
      // Butonul plutitor (+)
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.secondary,
        child: const Icon(Icons.add, color: Colors.white),
        onPressed: () => _showAddTripDialog(context),
      ),
    );
  }

  // Widget pentru când nu ai nicio excursie
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.flight_takeoff, size: 80, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          const Text(
            "Ready for takeoff?",
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text("Add your first trip to start planning."),
        ],
      ),
    );
  }

  // Formularul de adăugare (Bottom Sheet)
  void _showAddTripDialog(BuildContext context) {
    final titleController = TextEditingController();
    final budgetController = TextEditingController();
    DateTime selectedDate = DateTime.now();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true, // Ca să nu fie acoperit de tastatură
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          left: 20,
          right: 20,
          top: 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'New Adventure',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            TextField(
              controller: titleController,
              decoration: const InputDecoration(
                labelText: 'Destination / Title',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.place),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: budgetController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Total Budget (€)',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.euro),
              ),
            ),
            const SizedBox(height: 16),
            // Selector de Dată Simplu
            StatefulBuilder(
              builder: (context, setState) => ListTile(
                title: Text("Start Date: ${DateFormat('d MMM yyyy').format(selectedDate)}"),
                trailing: const Icon(Icons.calendar_today),
                shape: RoundedRectangleBorder(
                    side: const BorderSide(color: Colors.grey),
                    borderRadius: BorderRadius.circular(4)),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: selectedDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) {
                    setState(() => selectedDate = picked);
                  }
                },
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.secondary,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              onPressed: () {
                if (titleController.text.isNotEmpty) {
                  // 🔥 TRIMITERE EVENIMENT CĂTRE BLOC
                  // Observă cum folosim contextul PĂRINTE (context, nu ctx) pentru a găsi BLoC-ul
                  context.read<TripBloc>().add(
                    AddTripPressed(
                      titleController.text,
                      selectedDate,
                      double.tryParse(budgetController.text) ?? 0.0,
                    ),
                  );
                  Navigator.pop(ctx); // Închide fereastra
                }
              },
              child: const Text('Create Trip', style: TextStyle(fontSize: 16, color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}