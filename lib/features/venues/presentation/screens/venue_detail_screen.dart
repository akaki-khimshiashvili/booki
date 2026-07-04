// lib/features/venues/presentation/screens/venue_detail_screen.dart
import 'package:flutter/material.dart';
import '../../data/venue_model.dart';

class VenueDetailScreen extends StatelessWidget {
  final Venue venue;

  const VenueDetailScreen({super.key, required this.venue});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(venue.title)),
      body: Center(
        child: Text('Detail screen for ${venue.title} — coming next'),
      ),
    );
  }
}
