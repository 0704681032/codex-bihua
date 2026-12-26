import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/detail/application/playback_speeds.dart';

/// 书写格辅助线样式。
enum GridGuideMode {
  tian('田字格'),
  mi('米字格'),
  none('无辅助线');

  const GridGuideMode(this.label);

  final String label;

  GridGuideMode get next {
    const values = GridGuideMode.values;
    return values[(index + 1) % values.length];
  }
}

class AppSettings {
  const AppSettings({
    this.guideMode = GridGuideMode.tian,
    this.autoPlay = true,
    this.loopPlay = false,
    this.defaultSpeed = PlaybackSpeeds.defaultSpeed,
  });

  final GridGuideMode guideMode;
  final bool autoPlay;
  final bool loopPlay;
  final double defaultSpeed;

  AppSettings copyWith({
    GridGuideMode? guideMode,
    bool? autoPlay,
    bool? loopPlay,
    double? defaultSpeed,
  }) {
    return AppSettings(
      guideMode: guideMode ?? this.guideMode,
      autoPlay: autoPlay ?? this.autoPlay,
      loopPlay: loopPlay ?? this.loopPlay,
      defaultSpeed: defaultSpeed ?? this.defaultSpeed,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is AppSettings &&
        other.guideMode == guideMode &&
        other.autoPlay == autoPlay &&
        other.loopPlay == loopPlay &&
        other.defaultSpeed == defaultSpeed;
  }

  @override
  int get hashCode =>
      Object.hash(guideMode, autoPlay, loopPlay, defaultSpeed);
}

class AppSettingsController extends StateNotifier<AppSettings> {
  AppSettingsController() : super(const AppSettings());

  void setGuideMode(GridGuideMode mode) {
    state = state.copyWith(guideMode: mode);
  }

  void cycleGuideMode() {
    state = state.copyWith(guideMode: state.guideMode.next);
  }

  void setAutoPlay(bool enabled) {
    state = state.copyWith(autoPlay: enabled);
  }

  void setLoopPlay(bool enabled) {
    state = state.copyWith(loopPlay: enabled);
  }

  void setDefaultSpeed(double speed) {
    state = state.copyWith(defaultSpeed: speed.clamp(0.3, 3.2).toDouble());
  }
}

final appSettingsProvider =
    StateNotifierProvider<AppSettingsController, AppSettings>(
        (ref) => AppSettingsController());
