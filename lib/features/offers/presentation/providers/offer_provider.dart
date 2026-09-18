// lib/features/offers/presentation/providers/offer_provider.dart
import 'dart:math';

import 'package:flutter/material.dart'; // for Locale
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/locale_provider.dart';
import '../../data/offer_model.dart';
import '../../data/offer_repository.dart';

final offerRepositoryProvider = Provider<OfferRepository>((ref) {
  return OfferRepository();
});

/// Offers in a stable random order — shuffled once per fetch (not on every
/// rebuild), so the list doesn't visibly reshuffle itself while a diner is
/// scrolling it. A fresh shuffle only happens on a genuine refetch (locale
/// switch, pull-to-refresh via [offersProvider] invalidation).
final offersProvider = FutureProvider.autoDispose<List<Offer>>((ref) async {
  final locale = ref.watch(localeControllerProvider) ?? const Locale('en');
  final repo = ref.watch(offerRepositoryProvider);
  final offers = await repo.fetchOffers(languageCode: locale.languageCode);
  return offers..shuffle(Random());
});
