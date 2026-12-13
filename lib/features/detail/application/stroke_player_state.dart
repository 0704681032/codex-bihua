import 'playback_speeds.dart';

class StrokePlayerState {
  const StrokePlayerState({
    required this.currentStrokeIndex,
    required this.isPlaying,
    required this.speed,
    required this.progress,
    required this.totalStrokes,
    this.strokeWeights = const <double>[],
  });

  factory StrokePlayerState.initial({
    required int totalStrokes,
    List<double> strokeWeights = const <double>[],
  }) {
    return StrokePlayerState(
      currentStrokeIndex: totalStrokes,
      isPlaying: false,
      speed: PlaybackSpeeds.defaultSpeed,
      progress: totalStrokes > 0 ? 1 : 0,
      totalStrokes: totalStrokes,
      strokeWeights: strokeWeights,
    );
  }

  final int currentStrokeIndex;
  final bool isPlaying;
  final double speed;
  final double progress;
  final int totalStrokes;

  /// Per-stroke duration factors anchored to the *average* stroke
  /// (mean = 1.0), softened toward the mean by the producer: typical
  /// strokes keep the uniform-timing pace, a 点 finishes visibly
  /// faster and a long 横/捺 a little slower, while adjacent strokes
  /// stay within a gentle pace ratio. An empty list means every stroke
  /// plays with the same duration.
  final List<double> strokeWeights;

  bool get completed => currentStrokeIndex >= totalStrokes;

  /// Value equality: painters and providers compare states with `!=`, so a
  /// rebuilt widget holding identical values must read as unchanged.
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is StrokePlayerState &&
        other.currentStrokeIndex == currentStrokeIndex &&
        other.isPlaying == isPlaying &&
        other.speed == speed &&
        other.progress == progress &&
        other.totalStrokes == totalStrokes &&
        _sameWeights(other.strokeWeights);
  }

  @override
  int get hashCode => Object.hash(
        currentStrokeIndex,
        isPlaying,
        speed,
        progress,
        totalStrokes,
        Object.hashAll(strokeWeights),
      );

  bool _sameWeights(List<double> other) {
    if (other.length != strokeWeights.length) {
      return false;
    }
    for (var i = 0; i < other.length; i += 1) {
      if (other[i] != strokeWeights[i]) {
        return false;
      }
    }
    return true;
  }

  double weightAt(int index) {
    if (index < 0 || index >= strokeWeights.length) {
      return 1;
    }
    return strokeWeights[index];
  }

  StrokePlayerState copyWith({
    int? currentStrokeIndex,
    bool? isPlaying,
    double? speed,
    double? progress,
    int? totalStrokes,
    List<double>? strokeWeights,
  }) {
    return StrokePlayerState(
      currentStrokeIndex: currentStrokeIndex ?? this.currentStrokeIndex,
      isPlaying: isPlaying ?? this.isPlaying,
      speed: speed ?? this.speed,
      progress: progress ?? this.progress,
      totalStrokes: totalStrokes ?? this.totalStrokes,
      strokeWeights: strokeWeights ?? this.strokeWeights,
    );
  }
}
