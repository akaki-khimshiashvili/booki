// lib/core/providers/haptics_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/haptics_service.dart';

const _hapticsKey = 'app_haptics_enabled';

class HapticsController extends StateNotifier<bool> {
  HapticsController() : super(true) {
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getBool(_hapticsKey);
    if (saved != null) {
      state = saved;
      HapticsService.enabled = saved;
    }
  }

  Future<void> setEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hapticsKey, value);
    state = value;
    HapticsService.enabled = value;
    if (value) HapticsService.tap();
  }
}

final hapticsControllerProvider =
    StateNotifierProvider<HapticsController, bool>((ref) {
      return HapticsController();
    });
