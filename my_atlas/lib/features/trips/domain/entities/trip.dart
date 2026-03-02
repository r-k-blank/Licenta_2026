import 'package:equatable/equatable.dart';

class Trip extends Equatable {
  final String id;
  final String title;
  final DateTime startDate;
  final String imageUrl; // Vom folosi URL-uri random pentru început
  final double budget;

  const Trip({
    required this.id,
    required this.title,
    required this.startDate,
    required this.imageUrl,
    required this.budget,
  });

  @override
  List<Object?> get props => [id, title, startDate, imageUrl, budget];
}