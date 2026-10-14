import 'dart:math';

import 'package:flutter/foundation.dart';

import 'levels.dart';

enum GamePhase { ready, playing, finished }

enum CrocState { hidden, up, hit, escaped }

/// 決まった時刻に、決まった穴からワニが出る予定。
class SpawnEvent {
  const SpawnEvent({required this.atMs, required this.key, required this.upMs});

  final double atMs;
  final String key;

  /// 叩かれなかったときに顔を出している時間。
  final double upMs;
}

class Hole {
  CrocState state = CrocState.hidden;

  /// 今の状態が終わるまでの残り時間 (ms)。
  double remainingMs = 0;

  /// 最後に出てきたときの、顔を出している時間 (ms)。
  double upMs = 1;

  /// 最後に叩いたときの得点。
  int lastPoints = 0;
}

/// レベルごとの出現スケジュール。
/// 乱数の種をレベルIDから作るので、同じレベルは毎回同じパターンになる。
List<SpawnEvent> buildSchedule(Level level) {
  final random = Random(level.id.codeUnits.fold<int>(17, (a, c) => a * 31 + c));
  final keys = level.keys.split('');
  final busyUntil = <String, double>{};
  final events = <SpawnEvent>[];
  String? last;

  var t = 1000.0;
  while (true) {
    final p = t / level.durationMs;
    final upMs = _lerp(2000, 1100, p) / level.speed;
    if (t + upMs > level.durationMs - 300) break;

    final candidates = [
      for (final k in keys)
        // キーが3つ以上あるときは、同じキーが続かないようにする
        if ((busyUntil[k] ?? 0) <= t && (keys.length < 3 || k != last)) k,
    ];
    if (candidates.isNotEmpty) {
      final key = candidates[random.nextInt(candidates.length)];
      events.add(SpawnEvent(atMs: t, key: key, upMs: upMs));
      busyUntil[key] = t + upMs + 600;
      last = key;
    }
    t += _lerp(1200, 550, p) / level.speed;
  }
  return events;
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

/// 1回のラウンドの進行と得点を管理する。
/// UI からは [tick] で時間を進め、[pressKey] で押されたキーを渡す。
class GameController extends ChangeNotifier {
  GameController(this.level) : schedule = buildSchedule(level) {
    for (final row in level.rows) {
      for (final key in keyRows[row].split('')) {
        holes[key] = Hole();
      }
    }
  }

  static const hitShowMs = 450.0;
  static const escapeShowMs = 600.0;
  static const wrongFlashMs = 300.0;
  static const missPenalty = 10;

  final Level level;
  final List<SpawnEvent> schedule;

  /// 画面に出す穴すべて (使わない穴も含む)。
  final Map<String, Hole> holes = {};

  GamePhase phase = GamePhase.ready;
  double elapsedMs = 0;
  int score = 0;
  int combo = 0;
  int maxCombo = 0;
  int hits = 0;
  int misses = 0;

  /// 直前に間違えて押したキーと、その表示の残り時間。
  String? wrongKey;
  double wrongRemainingMs = 0;

  int _nextEvent = 0;

  double get timeLeftMs => max(0, level.durationMs - elapsedMs);
  int get secondsLeft => (timeLeftMs / 1000).ceil();
  double get progress => (elapsedMs / level.durationMs).clamp(0, 1);

  /// 全部のワニを出た瞬間に叩いたときの得点。
  int get maxScore {
    var total = 0;
    for (var i = 0; i < schedule.length; i++) {
      total += pointsFor(speedRatio: 1, combo: i + 1);
    }
    return total;
  }

  bool usesKey(String key) => level.keys.contains(key);

  /// 基本点 100 + 速さ (最大 50) + コンボ (最大 100)。
  static int pointsFor({required double speedRatio, required int combo}) =>
      100 + (50 * speedRatio.clamp(0, 1)).round() + min(combo - 1, 10) * 10;

  void start() {
    for (final hole in holes.values) {
      hole
        ..state = CrocState.hidden
        ..remainingMs = 0;
    }
    elapsedMs = 0;
    score = 0;
    combo = 0;
    maxCombo = 0;
    hits = 0;
    misses = 0;
    wrongKey = null;
    wrongRemainingMs = 0;
    _nextEvent = 0;
    phase = GamePhase.playing;
    notifyListeners();
  }

  void tick(double dtMs) {
    if (phase != GamePhase.playing) return;
    elapsedMs += dtMs;

    for (final hole in holes.values) {
      if (hole.state == CrocState.hidden) continue;
      hole.remainingMs -= dtMs;
      if (hole.remainingMs > 0) continue;
      if (hole.state == CrocState.up) {
        // 叩かれずに時間切れ
        hole
          ..state = CrocState.escaped
          ..remainingMs = escapeShowMs;
        _miss();
      } else {
        hole.state = CrocState.hidden;
      }
    }

    while (_nextEvent < schedule.length &&
        schedule[_nextEvent].atMs <= elapsedMs) {
      final event = schedule[_nextEvent++];
      holes[event.key]!
        ..state = CrocState.up
        ..upMs = event.upMs
        ..remainingMs = event.upMs - (elapsedMs - event.atMs);
    }

    if (wrongRemainingMs > 0) {
      wrongRemainingMs -= dtMs;
      if (wrongRemainingMs <= 0) wrongKey = null;
    }

    if (elapsedMs >= level.durationMs) {
      phase = GamePhase.finished;
      for (final hole in holes.values) {
        hole.state = CrocState.hidden;
      }
    }
    notifyListeners();
  }

  /// キーが押された。ワニに当たったら true。
  bool pressKey(String key) {
    if (phase != GamePhase.playing) return false;
    final hole = holes[key];
    // 叩いた直後の連打は数えない
    if (hole?.state == CrocState.hit) return false;

    if (hole == null || hole.state != CrocState.up) {
      wrongKey = key;
      wrongRemainingMs = wrongFlashMs;
      _miss();
      notifyListeners();
      return false;
    }

    combo++;
    maxCombo = max(maxCombo, combo);
    hits++;
    final points = pointsFor(
      speedRatio: hole.remainingMs / hole.upMs,
      combo: combo,
    );
    score += points;
    hole
      ..state = CrocState.hit
      ..remainingMs = hitShowMs
      ..lastPoints = points;
    notifyListeners();
    return true;
  }

  void _miss() {
    misses++;
    combo = 0;
    score = max(0, score - missPenalty);
  }
}
