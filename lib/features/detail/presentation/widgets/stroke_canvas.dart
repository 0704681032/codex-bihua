import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/application/app_settings_controller.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/dashed_line.dart' as dashed;
import '../../../dictionary/domain/character_entry.dart';
import '../../application/stroke_geometry.dart';
import '../../application/stroke_player_state.dart';
import '../../application/stroke_reveal.dart';

class StrokeCanvas extends StatefulWidget {
  const StrokeCanvas({
    super.key,
    required this.entry,
    required this.playerState,
    this.guideMode = GridGuideMode.tian,
  });

  final CharacterEntry entry;
  final StrokePlayerState playerState;
  final GridGuideMode guideMode;

  @override
  State<StrokeCanvas> createState() => _StrokeCanvasState();
}

class _StrokeCanvasState extends State<StrokeCanvas> {
  late StrokeGeometry _geometry;

  @override
  void initState() {
    super.initState();
    _geometry = StrokeGeometryCache.of(widget.entry);
  }

  @override
  void didUpdateWidget(covariant StrokeCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 按内容校验键取缓存：同字不同笔画数据不会复用旧几何，命中则零开销。
    final geometry = StrokeGeometryCache.of(widget.entry);
    if (!identical(geometry, _geometry)) {
      _geometry = geometry;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: AppPalette.guideRed, width: 3),
          color: const Color(0xFFF1F2F4),
        ),
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _StrokeCanvasPainter(
              geometry: _geometry,
              flipYAxis: widget.entry.flipYAxis,
              state: widget.playerState,
              guideMode: widget.guideMode,
            ),
          ),
        ),
      ),
    );
  }
}

class _StrokeCanvasPainter extends CustomPainter {
  const _StrokeCanvasPainter({
    required this.geometry,
    required this.flipYAxis,
    required this.state,
    required this.guideMode,
  });

  static const double _viewBoxSize = 1024;

  final StrokeGeometry geometry;
  final bool flipYAxis;
  final StrokePlayerState state;
  final GridGuideMode guideMode;

  @override
  void paint(Canvas canvas, Size size) {
    _drawGuide(canvas, size);

    final paths = geometry.paths;
    final brushStamps = geometry.brushStamps;
    final closedFlags = geometry.closedFlags;

    final sourceBounds = _sourceBounds();
    if (sourceBounds == null) {
      return;
    }

    const padding = 34.0;
    final maxWidth = size.width - padding * 2;
    final maxHeight = size.height - padding * 2;
    if (maxWidth <= 0 || maxHeight <= 0) {
      return;
    }

    final scaleX = maxWidth / sourceBounds.width;
    final scaleY = maxHeight / sourceBounds.height;
    final scale = math.min(scaleX, scaleY);

    final dx = (size.width - sourceBounds.width * scale) / 2 -
        sourceBounds.left * scale;
    final dy = (size.height - sourceBounds.height * scale) / 2 -
        sourceBounds.top * scale;

    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale, scale);
    if (flipYAxis) {
      canvas.translate(0, _viewBoxSize);
      canvas.scale(1, -1);
    }

    final maxSide = math.max(sourceBounds.width, sourceBounds.height);
    final lineStrokeWidth = (maxSide / 28).clamp(22, 42).toDouble();
    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = lineStrokeWidth;
    final fillPaint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < paths.length; i += 1) {
      if (!(state.completed || i < state.currentStrokeIndex)) {
        continue;
      }
      _paintStrokeShape(
        canvas: canvas,
        path: paths[i],
        closed: closedFlags[i],
        color: AppPalette.strokeBlack,
        linePaint: linePaint,
        fillPaint: fillPaint,
      );
    }

    // 待写笔画画进一层「幽灵墨」：层内用不透明墨色保证重叠处颜色均匀，
    // 整层低透明度合成后叠在黑笔上还原成墨色本身——圆头端帽不再从黑底
    // 里显形（读作笔画「突然加粗」）。勿改回不透明浅灰；勿用 Path.combine
    // 合并多笔轮廓（web CanvasKit 的 union 会吞字腔），取证记录见
    // AGENTS.md 2026-08-25 待办。
    final hasGhost =
        !state.completed && state.currentStrokeIndex < paths.length;
    if (hasGhost) {
      canvas.saveLayer(null, Paint()..color = AppPalette.strokeGhost);
      for (var i = 0; i < paths.length; i += 1) {
        if (state.completed || i < state.currentStrokeIndex) {
          continue;
        }
        _paintStrokeShape(
          canvas: canvas,
          path: paths[i],
          closed: closedFlags[i],
          color: AppPalette.strokeBlack,
          linePaint: linePaint,
          fillPaint: fillPaint,
        );
      }
      canvas.restore();
    }

    if (!state.completed &&
        state.currentStrokeIndex >= 0 &&
        state.currentStrokeIndex < paths.length) {
      final current = paths[state.currentStrokeIndex];
      final progress = state.progress.clamp(0.0, 1.0).toDouble();

      if (progress >= 1) {
        final redFill = Paint()
          ..style = PaintingStyle.fill
          ..color = Colors.red;
        canvas.drawPath(current, redFill);
      } else if (state.currentStrokeIndex < brushStamps.length &&
          brushStamps[state.currentStrokeIndex].isNotEmpty) {
        // Clip the real outline by the swept reveal brush: the red is
        // bounded by the glyph itself while following the pen exactly.
        final sweep = StrokeReveal.sweptCapsule(
            brushStamps[state.currentStrokeIndex], progress);
        canvas.save();
        canvas.clipPath(sweep);
        final redFill = Paint()
          ..style = PaintingStyle.fill
          ..color = Colors.red;
        canvas.drawPath(current, redFill);
        canvas.restore();
      } else {
        // Fallback for open/synthetic paths without median data.
        final redPaint = Paint()
          ..style = closedFlags[state.currentStrokeIndex]
              ? PaintingStyle.fill
              : PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = lineStrokeWidth
          ..color = Colors.red;
        final partial = _extractPartialPath(current, progress);
        canvas.drawPath(partial, redPaint);
      }
    }

    canvas.restore();
  }

  void _paintStrokeShape({
    required Canvas canvas,
    required Path path,
    required bool closed,
    required Color color,
    required Paint linePaint,
    required Paint fillPaint,
  }) {
    if (closed) {
      fillPaint.color = color;
      canvas.drawPath(path, fillPaint);
      return;
    }
    linePaint.color = color;
    canvas.drawPath(path, linePaint);
  }

  /// Glyph-space bounds mapped through the optional y flip, with the same
  /// degenerate-axis guard the fit math has always had. A flip is a
  /// reflection, so flipping the union equals the union of flipped bounds.
  Rect? _sourceBounds() {
    final raw = geometry.rawBounds;
    if (raw == null) {
      return null;
    }
    final bounds = flipYAxis
        ? Rect.fromLTWH(
            raw.left,
            _viewBoxSize - raw.bottom,
            raw.width,
            raw.height,
          )
        : raw;

    final safeWidth = (bounds.width <= 0 ? 1 : bounds.width).toDouble();
    final safeHeight = (bounds.height <= 0 ? 1 : bounds.height).toDouble();
    return Rect.fromLTWH(bounds.left, bounds.top, safeWidth, safeHeight);
  }

  Path _extractPartialPath(Path source, double progress) {
    if (progress <= 0) {
      return Path();
    }
    if (progress >= 1) {
      return source;
    }

    final result = Path();
    for (final metric in source.computeMetrics()) {
      final segment = metric.extractPath(0, metric.length * progress);
      result.addPath(segment, Offset.zero);
    }
    return result;
  }

  void _drawGuide(Canvas canvas, Size size) {
    if (guideMode == GridGuideMode.none) {
      return;
    }

    final guidePaint = Paint()
      ..color = AppPalette.guideRed.withValues(alpha: 0.8)
      ..strokeWidth = 3;

    final midX = size.width / 2;
    final midY = size.height / 2;

    dashed.drawDashedLine(
        canvas, Offset(midX, 0), Offset(midX, size.height), guidePaint);
    dashed.drawDashedLine(
        canvas, Offset(0, midY), Offset(size.width, midY), guidePaint);

    if (guideMode == GridGuideMode.mi) {
      final diagPaint = Paint()
        ..color = AppPalette.guideRed.withValues(alpha: 0.45)
        ..strokeWidth = 2;
      dashed.drawDashedLine(
          canvas, Offset.zero, Offset(size.width, size.height), diagPaint);
      dashed.drawDashedLine(
          canvas, Offset(size.width, 0), Offset(0, size.height), diagPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _StrokeCanvasPainter oldDelegate) {
    // Geometry comes from a cache keyed by content, so identity means
    // "same glyph". State is compared by value: a thumbnail rebuilt with
    // an equal state must not repaint.
    return !identical(oldDelegate.geometry, geometry) ||
        oldDelegate.flipYAxis != flipYAxis ||
        oldDelegate.guideMode != guideMode ||
        oldDelegate.state != state;
  }
}
