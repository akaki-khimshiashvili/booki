// lib/core/cache/disk_cache.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Server responses saved on the device as JSON files, so screens can show
/// the last known data instantly (even offline, even right after a cold
/// start) while a fresh copy loads — see [cachedQuery].
///
/// One file per key, under the app's private support directory. Keys
/// starting with [userPrefix] hold the signed-in diner's own data and are
/// wiped on sign-out ([clearUserData]).
class DiskCache {
  DiskCache._();

  /// Bump when a cached response's shape changes in a way old parsing code
  /// can't read — every file from an older version is ignored and deleted.
  static const _version = 1;

  static const userPrefix = 'user_';

  // Venue detail/menu/photos are saved per venue; keep only the most
  // recently used ones so the folder can't grow without bound.
  static const _perVenuePrefix = 'venue_';
  static const _maxPerVenueFiles = 90; // ~30 venues x (detail, media, menu)

  static Future<Directory>? _dir;

  static Future<Directory> _root() => _dir ??= () async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/booki_cache');
    await dir.create(recursive: true);
    // Drop files written by an older cache version.
    await for (final f in dir.list()) {
      if (f is File && !_name(f).startsWith('v${_version}_')) {
        await _tryDelete(f);
      }
    }
    return dir;
  }();

  static String _name(File f) => f.uri.pathSegments.last;

  static String _fileName(String key) =>
      'v${_version}_${key.replaceAll(RegExp(r'[^A-Za-z0-9_\-]'), '_')}.json';

  static Future<File> _file(String key) async =>
      File('${(await _root()).path}/${_fileName(key)}');

  static Future<String?> read(String key) async {
    try {
      final f = await _file(key);
      if (!await f.exists()) return null;
      // Touch it, so per-venue pruning keeps recently viewed venues.
      unawaited(f.setLastModified(DateTime.now()).catchError((_) {}));
      return await f.readAsString();
    } catch (e) {
      debugPrint('DiskCache.read($key) failed: $e');
      return null;
    }
  }

  static Future<void> write(String key, String json) async {
    try {
      final f = await _file(key);
      // Write-then-rename, so a crash mid-write never leaves a half file.
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(json, flush: true);
      await tmp.rename(f.path);
      if (key.startsWith(_perVenuePrefix)) await _prunePerVenue();
    } catch (e) {
      debugPrint('DiskCache.write($key) failed: $e');
    }
  }

  static Future<void> remove(String key) async {
    try {
      await _tryDelete(await _file(key));
    } catch (_) {}
  }

  /// Removes every saved response whose key starts with [prefix], other
  /// than the keys in [except].
  static Future<void> removePrefix(
    String prefix, {
    Iterable<String> except = const [],
  }) {
    final keep = except.map(_fileName).toSet();
    final start = _fileName(prefix).replaceAll('.json', '');
    return _removeWhere(
      (name) => name.startsWith(start) && !keep.contains(name),
    );
  }

  /// Wipes everything saved for the signed-in diner (profile, chats).
  static Future<void> clearUserData() =>
      _removeWhere((name) => name.startsWith('v${_version}_$userPrefix'));

  static Future<void> _prunePerVenue() async {
    final dir = await _root();
    final files = <File>[];
    await for (final f in dir.list()) {
      if (f is File &&
          _name(f).startsWith('v${_version}_$_perVenuePrefix') &&
          _name(f).endsWith('.json')) {
        files.add(f);
      }
    }
    if (files.length <= _maxPerVenueFiles) return;
    final stamped = [
      for (final f in files) (file: f, at: await f.lastModified()),
    ]..sort((a, b) => a.at.compareTo(b.at));
    for (final s in stamped.take(files.length - _maxPerVenueFiles)) {
      await _tryDelete(s.file);
    }
  }

  static Future<void> _removeWhere(bool Function(String name) test) async {
    try {
      final dir = await _root();
      await for (final f in dir.list()) {
        if (f is File && test(_name(f))) await _tryDelete(f);
      }
    } catch (e) {
      debugPrint('DiskCache clear failed: $e');
    }
  }

  static Future<void> _tryDelete(File f) async {
    try {
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }
}

/// Stale-while-revalidate over [DiskCache]: emits the saved copy of [key]
/// right away (if there is one), then fetches a fresh copy, saves it, and
/// emits it too — unless it's identical to what was saved, in which case
/// nothing changes on screen.
///
/// [fetch] returns the raw, JSON-encodable server response; [parse] turns
/// it into app models. Both the saved and the fresh copy go through the
/// same [parse], so they can never disagree in shape.
///
/// If the fetch fails but a saved copy was shown, the error is swallowed
/// (the screen keeps working offline); with nothing saved, it's rethrown.
///
/// [refresh] false trusts the saved copy outright: it's emitted and the
/// server isn't asked at all. Only fetches when nothing usable is saved —
/// for data the caller itself drops from the cache whenever it changes.
Stream<T> cachedQuery<T>({
  required String key,
  required Future<Object?> Function() fetch,
  required T Function(Object? raw) parse,
  bool refresh = true,
}) async* {
  final saved = await DiskCache.read(key);
  var showedSaved = false;
  if (saved != null) {
    T? value;
    try {
      value = parse(jsonDecode(saved));
    } catch (e) {
      // Unreadable (corrupt or an incompatible shape): drop it.
      debugPrint('cachedQuery($key): discarding saved copy: $e');
      await DiskCache.remove(key);
    }
    if (value != null) {
      showedSaved = true;
      yield value;
    }
  }
  if (showedSaved && !refresh) return;

  final Object? raw;
  try {
    raw = await fetch();
  } catch (e) {
    if (showedSaved) {
      debugPrint('cachedQuery($key): refresh failed, keeping saved copy: $e');
      return;
    }
    rethrow;
  }

  final fresh = jsonEncode(raw);
  if (fresh == saved) return;
  unawaited(DiskCache.write(key, fresh));
  yield parse(raw);
}
