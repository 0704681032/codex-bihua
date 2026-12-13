import 'dart:ui' show Path;

import 'package:bihua/features/detail/application/stroke_geometry.dart';
import 'package:bihua/features/dictionary/domain/character_entry.dart';
import 'package:bihua/features/dictionary/domain/stroke_path.dart';
import 'package:flutter/painting.dart' show Rect;
import 'package:flutter_test/flutter_test.dart';

CharacterEntry _glyph(
  List<String> svgs, {
  bool flipYAxis = false,
  String char = '测',
}) {
  return CharacterEntry(
    char: char,
    pinyin: 'ce4',
    radical: '氵',
    strokeCount: svgs.length,
    flipYAxis: flipYAxis,
    strokes: <StrokePath>[
      for (var i = 0; i < svgs.length; i += 1)
        StrokePath(order: i + 1, svgPath: svgs[i]),
    ],
  );
}

/// The per-frame math the painter used to run, kept here as the oracle.
bool _isClosed(Path path) {
  for (final metric in path.computeMetrics()) {
    if (metric.isClosed) {
      return true;
    }
  }
  return false;
}

Rect? _unionBounds(List<Path> paths) {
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

const List<String> _lines = <String>[
  'M100 100 L300 100 L200 300 Z', // closed polygon
  'M50 400 L350 420', // open line: widest and lowest
  'M900 900', // a lone point: no drawable area
];

// Curves are included only in the oracle comparison: Skia bounds a quad by
// points on its control polygon, which is neither the hull nor the curve.
const List<String> _curves = <String>['M600 100 Q700 50 800 100 Z'];

void main() {
  setUp(StrokeGeometryCache.debugClear);

  test('closed flags and bounds are precomputed and match the old per-frame math',
      () {
    final geometry =
        StrokeGeometryCache.of(_glyph(<String>[..._lines, ..._curves]));

    expect(geometry.closedFlags, <bool>[true, false, false, true]);
    expect(
      geometry.closedFlags,
      geometry.paths.map(_isClosed).toList(growable: false),
    );
    expect(geometry.rawBounds, _unionBounds(geometry.paths));
  });

  test('straight-line bounds are exact and skip lone points', () {
    final geometry = StrokeGeometryCache.of(_glyph(_lines));

    expect(geometry.rawBounds, const Rect.fromLTRB(50, 100, 350, 420));
  });

  test('a glyph without any drawable path has null bounds', () {
    final geometry = StrokeGeometryCache.of(_glyph(<String>['M10 10']));

    expect(geometry.rawBounds, isNull);
    expect(geometry.closedFlags, <bool>[false]);
  });

  test('bounds are stored before the y flip, so either orientation shares them',
      () {
    final upright = StrokeGeometryCache.of(_glyph(_lines));
    final flipped = StrokeGeometryCache.of(_glyph(_lines, flipYAxis: true));

    expect(flipped.rawBounds, upright.rawBounds);
    expect(flipped.closedFlags, upright.closedFlags);
  });

  test('a cache hit hands back the same instance', () {
    // The painter treats identity as "same glyph", so a rebuilt widget must
    // keep the very same geometry object.
    final entry = _glyph(_lines);

    expect(identical(StrokeGeometryCache.of(entry), StrokeGeometryCache.of(entry)),
        isTrue);
  });
}
