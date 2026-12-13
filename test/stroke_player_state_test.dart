import 'package:bihua/features/detail/application/playback_speeds.dart';
import 'package:bihua/features/detail/application/stroke_player_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  StrokePlayerState state({
    int currentStrokeIndex = 2,
    bool isPlaying = true,
    double speed = PlaybackSpeeds.defaultSpeed,
    double progress = 0.5,
    int totalStrokes = 6,
    List<double> strokeWeights = const <double>[1, 0.8, 1.2],
  }) {
    return StrokePlayerState(
      currentStrokeIndex: currentStrokeIndex,
      isPlaying: isPlaying,
      speed: speed,
      progress: progress,
      totalStrokes: totalStrokes,
      strokeWeights: strokeWeights,
    );
  }

  test('states with equal fields are equal and hash alike', () {
    expect(state(), state());
    expect(state().hashCode, state().hashCode);
    expect(state().copyWith(), state());
    expect(state(), isNot(state(progress: 0.6)));
    expect(state(), isNot('not a state'));
  });

  test('every field takes part in the comparison', () {
    expect(state(), isNot(state(currentStrokeIndex: 3)));
    expect(state(), isNot(state(isPlaying: false)));
    expect(state(), isNot(state(speed: PlaybackSpeeds.fast)));
    expect(state(), isNot(state(progress: 0.75)));
    expect(state(), isNot(state(totalStrokes: 7)));
  });

  test('stroke weights are compared item by item', () {
    expect(state(), isNot(state(strokeWeights: <double>[1, 0.8, 1.3])));
    expect(state(), isNot(state(strokeWeights: <double>[1, 0.8])));
    expect(
      state(strokeWeights: const <double>[]),
      state(strokeWeights: const <double>[]),
    );
    expect(
      state(strokeWeights: const <double>[1, 0.8, 1.2]).hashCode,
      state(strokeWeights: const <double>[1, 0.8, 1.2]).hashCode,
    );
  });

  test('two states describing the same thumbnail are equal', () {
    // The stroke table builds its preview state per tile; the painter skips
    // a rebuilt tile only if the old and new states compare equal.
    const preview = StrokePlayerState(
      currentStrokeIndex: 4,
      isPlaying: false,
      speed: 1,
      progress: 1,
      totalStrokes: 10,
    );

    expect(preview, preview.copyWith());
  });
}
