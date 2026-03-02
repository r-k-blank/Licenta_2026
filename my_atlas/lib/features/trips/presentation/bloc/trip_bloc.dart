import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_atlas/features/trips/domain/repositories/trip_repository.dart';
import 'trip_event.dart';
import 'trip_state.dart';

class TripBloc extends Bloc<TripEvent, TripState> {
  final TripRepository _tripRepository;

  TripBloc({required TripRepository tripRepository})
      : _tripRepository = tripRepository,
        super(TripInitial()) {
    
    // 1. Încărcarea Excursiilor (Realtime)
    on<LoadTrips>((event, emit) async {
      emit(TripLoading());
      
      await emit.forEach(
        _tripRepository.getTrips(),
        onData: (trips) => TripLoaded(trips),
        onError: (error, stack) => TripError(error.toString()),
      );
    });

    // 2. Adăugarea unei excursii
    on<AddTripPressed>((event, emit) async {
      try {
        await _tripRepository.addTrip(event.title, event.date, event.budget);
        // Nu trebuie să emitem nimic, stream-ul de sus se actualizează singur!
      } catch (e) {
        emit(TripError("Failed to add trip: $e"));
      }
    });

    // 3. Ștergerea
    on<DeleteTripPressed>((event, emit) async {
      await _tripRepository.deleteTrip(event.tripId);
    });
  }
}