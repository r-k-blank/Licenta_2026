abstract class TripEvent {}

class LoadTrips extends TripEvent {}

class AddTripPressed extends TripEvent {
  final String title;
  final DateTime date;
  final double budget;

  AddTripPressed(this.title, this.date, this.budget);
}

class DeleteTripPressed extends TripEvent {
  final String tripId;
  DeleteTripPressed(this.tripId);
}
