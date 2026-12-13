import 'dart:ui' show Path;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/material.dart' show Offset, Rect;

import '../../dictionary/domain/character_entry.dart';
import '../../dictionary/domain/stroke_path.dart';
import 'stroke_reveal.dart';

/// One character's parsed + measured stroke geometry.
///
/// The detail page renders one main canvas plus one thumbnail per stroke,
/// and each of those used to re-parse every SVG path and re-run the
/// width-profile ray casting for the whole glyph — O(N²) heavy work for a
/// 20-stroke character. Sharing one [StrokeGeometry] per glyph via
/// [StrokeGeometryCache.of] makes that happen exactly once.
class StrokeGeometry {
  const StrokeGeometry({
    required this.paths,
    required this.brushStamps,
    required this.closedFlags,
    required this.rawBounds,
  });

  final List<Path> paths;
  final List<List<BrushStamp>> brushStamps;

  /// Per path in [paths]: does it close on itself? Closed paths are filled,
  /// open ones stroked. `computeMetrics()` is not cheap, so it runs once
  /// here instead of on every frame of playback.
  final List<bool> closedFlags;

  /// Union of the paths' bounds in glyph coordinates, before the y-axis
  /// flip. Null when the glyph has no drawable path. Playback-independent,
  /// so the painter must not recompute it per frame either.
  final Rect? rawBounds;
}

/// Small static LRU of per-character geometry (main canvas + stroke table
/// + a neighbouring character's page typically fit comfortably).
class StrokeGeometryCache {
  const StrokeGeometryCache._();

  static const int _capacity = 16;
  static final Map<String, StrokeGeometry> _cache = <String, StrokeGeometry>{};

  /// Content-verified key: the same char arriving with different stroke
  /// payloads (hydration timing, test fakes) must not reuse stale
  /// geometry. Folds EVERY stroke's SVG into the digest — keying on just
  /// the first/last stroke let mid-glyph changes collide. String
  /// hashCodes are cached per instance, so repeat lookups stay cheap.
  static String keyOf(CharacterEntry entry) {
    final strokes = entry.strokes;
    var digest = strokes.length;
    for (final stroke in strokes) {
      digest = Object.hash(digest, stroke.svgPath);
    }
    return '${entry.char}|$digest';
  }

  static StrokeGeometry of(CharacterEntry entry) {
    final key = keyOf(entry);
    final cached = _cache.remove(key);
    if (cached != null) {
      // Re-insert so the key lands at the tail: eviction must drop the
      // least recently USED entry, not the least recently written one.
      _cache[key] = cached;
      return cached;
    }

    final geometry = _build(entry);
    if (_cache.length >= _capacity) {
      _cache.remove(_cache.keys.first);
    }
    _cache[key] = geometry;
    return geometry;
  }

  static StrokeGeometry _build(CharacterEntry entry) {
    final paths = <Path>[
      for (final stroke in entry.strokes) parseStrokeSvg(stroke.svgPath),
    ];
    final profiles = StrokeReveal.computeWidthProfiles(entry.strokes, paths);
    final brushStamps = <List<BrushStamp>>[
      for (var i = 0; i < entry.strokes.length; i += 1)
        StrokeReveal.buildBrushStamps(
          _medianOffsetsOf(entry.strokes[i]) ?? const <Offset>[],
          profiles[i],
        ),
    ];
    return StrokeGeometry(
      paths: paths,
      brushStamps: brushStamps,
      closedFlags: <bool>[for (final path in paths) _isClosed(path)],
      rawBounds: _unionBounds(paths),
    );
  }

  static bool _isClosed(Path path) {
    for (final metric in path.computeMetrics()) {
      if (metric.isClosed) {
        return true;
      }
    }
    return false;
  }

  static Rect? _unionBounds(List<Path> paths) {
    Rect? bounds;
    for (final path in paths) {
      final pathBounds = path.getBounds();
      if (pathBounds.isEmpty) {
        continue;
      }
      bounds = bounds == null ? pathBounds : bounds.expandToInclude(pathBounds);
    }
    return bounds;
  }

  static List<Offset>? _medianOffsetsOf(StrokePath stroke) {
    final offsets = stroke.medianPoints
        .where((p) => p.length >= 2)
        .map((p) => Offset(p[0], p[1]))
        .toList(growable: false);
    return offsets.length < 2 ? null : offsets;
  }

  @visibleForTesting
  static void debugClear() => _cache.clear();
}
