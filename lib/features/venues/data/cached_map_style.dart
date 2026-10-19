// lib/features/venues/data/cached_map_style.dart
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:vector_map_tiles/vector_map_tiles.dart' as vmt;
import 'package:vector_tile_renderer/vector_tile_renderer.dart';

import '../../../core/cache/disk_cache.dart';

/// Loads a map style the way `vmt.StyleReader` does — the style itself,
/// each source's tile description and the icon sprites — but saves every
/// file it downloads on the device. The map then opens instantly and still
/// draws offline: the tiles themselves are already kept on the device by
/// `VectorTileLayer`'s own file cache, but without the style there was
/// nothing to draw them with.
///
/// Saved-first: a saved file is used as-is and refreshed in the background
/// for next time; only a file never saved before waits on the network.
/// Handles plain https styles (like OpenFreeMap's), not `mapbox://` ones.
Future<vmt.Style> readCachedMapStyle(String styleUrl) async {
  final style = jsonDecode(await _getText(styleUrl));
  if (style is! Map<String, dynamic> || style['sources'] is! Map) {
    throw 'Not a valid map style: $styleUrl';
  }

  final providers = <String, vmt.VectorTileProvider>{};
  for (final entry in (style['sources'] as Map).entries) {
    final type = vmt.TileProviderType.values
        .where((t) => t.name == entry.value['type'])
        .firstOrNull;
    if (type == null) continue;
    final sourceUrl = entry.value['url'] as String?;
    final source = sourceUrl != null
        ? jsonDecode(await _getText(sourceUrl))
        : entry.value;
    final tiles = source['tiles'];
    if (tiles is! List || tiles.isEmpty) continue;
    providers[entry.key as String] = vmt.NetworkVectorTileProvider(
      type: type,
      urlTemplate: tiles.first as String,
      maximumZoom: source['maxzoom'] as int? ?? 14,
      minimumZoom: source['minzoom'] as int? ?? 1,
    );
  }
  if (providers.isEmpty) throw 'Map style has no tile sources: $styleUrl';

  vmt.SpriteStyle? sprites;
  final sprite = style['sprite'];
  if (sprite is String && sprite.trim().isNotEmpty) {
    // Sharper @2x icons first, plain ones as the fallback.
    for (final suffix in const ['@2x', '']) {
      try {
        final index = jsonDecode(await _getText('$sprite$suffix.json'));
        final imageUrl = '$sprite$suffix.png';
        sprites = vmt.SpriteStyle(
          atlasProvider: () => _getBytes(imageUrl),
          index: SpriteIndexReader().read(index),
        );
        break;
      } catch (e) {
        debugPrint('Map sprites $sprite$suffix unavailable: $e');
      }
    }
  }

  return vmt.Style(
    name: style['name'] as String?,
    theme: ThemeReader().read(style),
    providers: vmt.TileProviders(providers),
    sprites: sprites,
  );
}

String _key(String url) => 'map_$url';

Future<String> _getText(String url) async {
  final saved = await DiskCache.read(_key(url));
  if (saved != null) {
    unawaited(_refresh(url, (r) => r.body));
    return saved;
  }
  final body = (await _download(url)).body;
  await DiskCache.write(_key(url), body);
  return body;
}

/// Binary files (the sprite atlas image) are saved as base64 text.
Future<Uint8List> _getBytes(String url) async {
  final saved = await DiskCache.read(_key(url));
  if (saved != null) {
    unawaited(_refresh(url, (r) => base64Encode(r.bodyBytes)));
    return base64Decode(saved);
  }
  final bytes = (await _download(url)).bodyBytes;
  await DiskCache.write(_key(url), base64Encode(bytes));
  return bytes;
}

Future<http.Response> _download(String url) async {
  final response = await http.get(Uri.parse(url));
  if (response.statusCode != 200) {
    throw 'HTTP ${response.statusCode} for $url';
  }
  return response;
}

// Background re-download, so a style that changes upstream is picked up on
// the next launch. Failures (offline) are ignored — the saved copy stays.
Future<void> _refresh(String url, String Function(http.Response) encode) async {
  try {
    await DiskCache.write(_key(url), encode(await _download(url)));
  } catch (_) {}
}
