// lib/core/utils/cuisine_visuals.dart
import 'package:flutter/material.dart';

/// Maps a cuisine name (public.cuisines.name) to an icon and a soft tint —
/// purely decorative, keeps cuisine pickers/badges feeling deliberate
/// without resorting to emoji-as-icons. Shared by the onboarding
/// cuisine-interest picker and the restaurant filter sheet so the same
/// cuisine gets the same icon everywhere it's shown.
class CuisineVisual {
  final IconData icon;
  final Color tint;
  const CuisineVisual(this.icon, this.tint);
}

const cuisineVisuals = <String, CuisineVisual>{
  'asian': CuisineVisual(Icons.ramen_dining, Color(0xFFE07A5F)),
  'bakery_desserts': CuisineVisual(Icons.bakery_dining, Color(0xFFD88AA8)),
  'bbq': CuisineVisual(Icons.outdoor_grill, Color(0xFFB3541E)),
  'burgers': CuisineVisual(Icons.lunch_dining, Color(0xFFC97A3D)),
  'fast_food': CuisineVisual(Icons.fastfood, Color(0xFFD9A441)),
  'fusion': CuisineVisual(Icons.soup_kitchen, Color(0xFF7C9885)),
  'georgian': CuisineVisual(Icons.local_dining, Color(0xFFA9542F)),
  'italian': CuisineVisual(Icons.dinner_dining, Color(0xFF7A9E7E)),
  'mediterranean': CuisineVisual(Icons.tapas, Color(0xFF5B8A9A)),
  'pizza': CuisineVisual(Icons.local_pizza, Color(0xFFCB5A45)),
  'seafood': CuisineVisual(Icons.set_meal, Color(0xFF4E8CA6)),
  'sushi': CuisineVisual(Icons.rice_bowl, Color(0xFF6B7FA3)),
  'vegan': CuisineVisual(Icons.eco, Color(0xFF6F9B57)),
};

CuisineVisual cuisineVisualFor(String cuisine) =>
    cuisineVisuals[cuisine] ??
    const CuisineVisual(Icons.restaurant, Color(0xFF9A9A9A));
