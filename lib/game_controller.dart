import 'dart:math';

import 'package:flutter/foundation.dart';

import 'kana.dart';
import 'levels.dart';
import 'theme.dart' show characterColorCount;

enum GamePhase { ready, playing, finished }

enum CrocState { hidden, up, hit, escaped }

/// 決まった時刻に、決まった穴からワニが出る予定。
class SpawnEvent {
  const SpawnEvent({
    required this.atMs,
    required this.key,
    required this.upMs,
    String? hole,
  }) : hole = hole ?? key;

  final double atMs;

  /// ワニが持っているキー。
  final String key;

  /// ワニが出る穴。穴 = キーのレベルでは [key] と同じ。
  final String hole;

  /// 叩かれなかったときに顔を出している時間。
  final double upMs;
}

class Hole {
  Hole(this.letter);

  CrocState state = CrocState.hidden;

  /// 今出ている (最後に出た) ワニが持っているキー。
  String letter;

  /// 叩いたときのワニのセリフ。
  String reaction = '';

  /// 今出ている子の色 ([AppColors.characters] の番号)。
  int colorIndex = 0;

  /// パニックタイム中に出たワニか (怒った顔になる)。
  bool angry = false;

  /// 今の状態が終わるまでの残り時間 (ms)。
  double remainingMs = 0;

  /// 最後に出てきたときの、顔を出している時間 (ms)。
  double upMs = 1;

  /// 最後に叩いたときの得点。
  int lastPoints = 0;

  /// 顔を出してから、どれだけ迫ってきたか。0 で出たばかり、1 で噛みつく。
  double get approach =>
      state == CrocState.up ? (1 - remainingMs / upMs).clamp(0.0, 1.0) : 0;
}

/// [HoleLayout.free] の穴の名前 (0, 1, 2, ...)。
List<String> freeHoleIds(Level level) => [
  for (var i = 0; i < level.holeCount; i++) '$i',
];

/// レベルごとの出現スケジュール。
/// 乱数の種をレベルIDから作るので、同じレベルは毎回同じパターンになる。
List<SpawnEvent> buildSchedule(Level level) =>
    level.isWani ? _buildWaniSchedule(level) : _buildKeyboardSchedule(level);

List<SpawnEvent> _buildKeyboardSchedule(Level level) {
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

/// ワニワニらしいレベルのスケジュール。ワニが迫ってくる分、顔を出している時間が長い。
/// 同じ穴には重ならず、同じキーのワニが同時に2匹出ないようにする。
/// 穴 = キーのレベルでは、穴とキーが同じになる。
/// パニックタイムに入ると、出る間隔と迫ってくる時間が短くなる。
/// 穴とキーが関係ない英字のレベル (1-2) では、全部のキーがひととおり出てから2周目に入る。
List<SpawnEvent> _buildWaniSchedule(Level level) {
  final random = Random(level.id.codeUnits.fold<int>(17, (a, c) => a * 31 + c));
  final keys = level.keys.split('');
  final keyboard = level.layout == HoleLayout.keyboard;
  final holes = keyboard ? keys : freeHoleIds(level);
  final holeBusyUntil = <String, double>{};
  final keyBusyUntil = <String, double>{};
  final events = <SpawnEvent>[];
  final coverAll = !keyboard && !level.kana;
  final notYet = <String>{};
  String? lastKey;
  String? lastHole;

  var t = 1000.0;
  while (true) {
    final p = t / level.durationMs;
    final panic = level.panicAtMs != null && t >= level.panicAtMs!;
    final upMs = _lerp(3200, 2400, p) * (panic ? 0.75 : 1) / level.speed;
    if (t + upMs > level.durationMs - 300) break;

    final freeHoles = [
      for (final h in holes)
        if ((holeBusyUntil[h] ?? 0) <= t && h != lastHole) h,
    ];
    if (notYet.isEmpty) notYet.addAll(keys);
    final freeKeys = [
      for (final k in keys)
        if ((keyBusyUntil[k] ?? 0) <= t &&
            k != lastKey &&
            (!coverAll || notYet.contains(k)) &&
            (!keyboard || freeHoles.contains(k)))
          k,
    ];
    if (freeHoles.isNotEmpty && freeKeys.isNotEmpty) {
      final key = freeKeys[random.nextInt(freeKeys.length)];
      final hole = keyboard ? key : freeHoles[random.nextInt(freeHoles.length)];
      events.add(SpawnEvent(atMs: t, key: key, upMs: upMs, hole: hole));
      holeBusyUntil[hole] = t + upMs + GameController.biteShowMs + 200;
      keyBusyUntil[key] = t + upMs + 100;
      notYet.remove(key);
      lastKey = key;
      lastHole = hole;
    }
    t += _lerp(1300, 800, p) * (panic ? 0.55 : 1) / level.speed;
  }
  return events;
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

/// 叩かれたワニのセリフ。順番に使う。
const crocReactions = ['いてっ!', 'ひえ〜', 'まいった!', 'ぎゃふん', 'おぼえてろ〜', 'くやしい!'];

/// 1回のラウンドの進行と得点を管理する。
/// UI からは [tick] で時間を進め、[pressKey] で押されたキーを渡す。
class GameController extends ChangeNotifier {
  GameController(this.level) : schedule = buildSchedule(level) {
    if (level.layout == HoleLayout.free) {
      for (final id in freeHoleIds(level)) {
        holes[id] = Hole('');
      }
    } else {
      for (final row in level.rows) {
        for (final key in keyRows[row].split('')) {
          holes[key] = Hole(key);
        }
      }
    }
  }

  static const hitShowMs = 450.0;
  static const escapeShowMs = 600.0;

  /// ワニワニらしいレベルで、叩かれたワニがリアクションして引っ込むまで。
  static const reactShowMs = 800.0;

  /// ワニワニらしいレベルで、噛みついてから引っ込むまで。
  static const biteShowMs = 800.0;
  static const wrongFlashMs = 300.0;
  static const missPenalty = 10;

  /// 噛まれたときの減点。
  static const bitePenalty = 30;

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

  /// 噛まれた回数 (ワニワニらしいレベルだけ)。
  int bites = 0;

  /// 噛まれた直後の画面の揺れの残り時間。
  double biteFlashMs = 0;

  /// 直前に間違えて押したキーと、その表示の残り時間。
  String? wrongKey;
  double wrongRemainingMs = 0;

  int _nextEvent = 0;

  /// ひらがなのレベルで、途中まで打ったローマ字 (大文字)。
  String typed = '';

  /// 直前に N 1回で ん を叩いたか (続けて押した N はミスにしない)。
  bool _afterSingleN = false;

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

  /// パニックタイム中か。
  bool get panic =>
      level.panicAtMs != null &&
      elapsedMs >= level.panicAtMs! &&
      phase == GamePhase.playing;

  /// パニックタイムまでの残り秒。パニックタイムがない、または始まった後は null。
  int? get secondsToPanic {
    final at = level.panicAtMs;
    if (at == null || elapsedMs >= at) return null;
    return ((at - elapsedMs) / 1000).ceil();
  }

  double get _hitShowMs => level.isWani ? reactShowMs : hitShowMs;
  double get _escapeShowMs => level.isWani ? biteShowMs : escapeShowMs;

  /// 基本点 100 + 速さ (最大 50) + コンボ (最大 100)。
  static int pointsFor({required double speedRatio, required int combo}) =>
      100 + (50 * speedRatio.clamp(0, 1)).round() + min(combo - 1, 10) * 10;

  /// 出てくる子の色を選ぶ。見た目だけなので、スケジュールとは別の乱数を使う。
  /// 直前に出た子や、いま顔を出している子と同じ色はなるべく避ける。
  int _pickColor() {
    final showing = {
      for (final h in holes.values)
        if (h.state != CrocState.hidden) h.colorIndex,
      _lastColor,
    };
    final choices = [
      for (var i = 0; i < characterColorCount; i++)
        if (!showing.contains(i)) i,
    ];
    if (choices.isEmpty) {
      return (_lastColor + 1 + _colorRandom.nextInt(characterColorCount - 1)) %
          characterColorCount;
    }
    return choices[_colorRandom.nextInt(choices.length)];
  }

  final _colorRandom = Random();
  int _lastColor = -1;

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
    bites = 0;
    biteFlashMs = 0;
    typed = '';
    _afterSingleN = false;
    _focus = null;
    wrongKey = null;
    wrongRemainingMs = 0;
    _nextEvent = 0;
    phase = GamePhase.playing;
    notifyListeners();
  }

  void tick(double dtMs) {
    if (phase != GamePhase.playing) return;
    elapsedMs += dtMs;
    if (biteFlashMs > 0) biteFlashMs = max(0, biteFlashMs - dtMs);

    for (final hole in holes.values) {
      if (hole.state == CrocState.hidden) continue;
      hole.remainingMs -= dtMs;
      if (hole.remainingMs > 0) continue;
      if (hole.state == CrocState.up) {
        // 叩かれずに時間切れ。ワニワニらしいレベルでは噛まれる
        hole
          ..state = CrocState.escaped
          ..remainingMs = _escapeShowMs;
        if (level.isWani) {
          bites++;
          biteFlashMs = 400;
          _miss(penalty: bitePenalty);
        } else {
          _miss();
        }
      } else {
        hole.state = CrocState.hidden;
      }
    }

    while (_nextEvent < schedule.length &&
        schedule[_nextEvent].atMs <= elapsedMs) {
      final event = schedule[_nextEvent++];
      _lastColor = _pickColor();
      holes[event.hole]!
        ..state = CrocState.up
        ..colorIndex = _lastColor
        ..letter = event.key
        ..angry = level.panicAtMs != null && event.atMs >= level.panicAtMs!
        ..upMs = event.upMs
        ..remainingMs = event.upMs - (elapsedMs - event.atMs);
    }

    // 打っている途中のワニがいなくなったら、打ちかけは消す
    if (typed.isNotEmpty && _matches(typed).isEmpty) typed = '';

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
    if (level.kana) return _pressKana(key);
    final hole = _holeFor(key);
    // 叩いた直後の連打は数えない
    if (hole?.state == CrocState.hit) return false;

    if (hole == null || hole.state != CrocState.up) {
      wrongKey = key;
      wrongRemainingMs = wrongFlashMs;
      _miss();
      notifyListeners();
      return false;
    }

    _hit(hole);
    return true;
  }

  Hole? _focus;

  /// [Level.oneWord] のレベルで、上の大きな囲みに出しているワニ。
  /// 今のワニが叩かれるか噛みつくまでは変わらず、変わるときは
  /// 一番あぶない (噛みつきそうな) ワニになる。ほかのレベルでは null。
  Hole? get focus {
    if (!level.oneWord) return null;
    if (_focus?.state != CrocState.up) {
      final up = [
        for (final h in holes.values)
          if (h.state == CrocState.up) h,
      ]..sort((a, b) => a.remainingMs.compareTo(b.remainingMs));
      _focus = up.firstOrNull;
    }
    return _focus?.state == CrocState.up ? _focus : null;
  }

  /// 顔を出しているワニのうち、打ち方が [prefix] で始まるもの (ワニ → 打ち方)。
  /// [Level.oneWord] のレベルでは、上の囲みに出ているワニだけ。
  Map<Hole, List<String>> _matches(String prefix) => {
    for (final hole in holes.values)
      if (hole.state == CrocState.up && (!level.oneWord || hole == focus))
        if (spellingsFor(
              hole.letter,
            ).where((s) => s.startsWith(prefix)).toList()
            case final list when list.isNotEmpty)
          hole: list,
  };

  /// ひらがなのレベルのキー入力。
  /// 打ちかけ [typed] に続けて、どれかのワニの打ち方の頭に合っていれば受け付ける。
  /// 打ち方が全部そろったら叩く。ほかのワニの、もっと長い打ち方の途中でもあるとき
  /// (ん の N と な の NA など) は、次のキーを待ってから決める。
  bool _pressKana(String key) {
    final afterSingleN = _afterSingleN;
    _afterSingleN = false;
    final next = typed + key;
    final matches = _matches(next);

    if (matches.isEmpty) {
      // 待っていた ん (N 1回) は、ここで叩いて、押したキーは打ち直す
      if (typed.isNotEmpty) {
        final pending = _matches(
          typed,
        ).entries.where((e) => e.value.contains(typed)).firstOrNull;
        if (pending != null) {
          final singleN = typed == 'N';
          typed = '';
          _hit(pending.key);
          _afterSingleN = singleN;
          _pressKana(key);
          return true;
        }
      }
      // ん を N 1回で叩いた直後の N は、NN と打ったつもりなので数えない
      if (afterSingleN && key == 'N') {
        notifyListeners();
        return false;
      }
      typed = '';
      wrongKey = key;
      wrongRemainingMs = wrongFlashMs;
      _miss();
      notifyListeners();
      return false;
    }

    typed = next;
    final done = matches.entries
        .where((e) => e.value.contains(next))
        .firstOrNull;
    // ほかのワニに、まだ続きのある打ち方があれば待つ
    final othersLonger = matches.entries.any(
      (e) => e.key != done?.key && e.value.any((s) => s.length > next.length),
    );
    if (done != null && !othersLonger) {
      typed = '';
      _hit(done.key);
      _afterSingleN = next == 'N';
      return true;
    }
    notifyListeners();
    return false;
  }

  /// ひらがなのレベルで、[hole] のワニのふりがなとして出す打ち方。
  /// 打ちかけに合う打ち方があればそれ (SI と打ったら SI)、なければ基本の打ち方。
  String spellingShownFor(Hole hole) {
    final spellings = spellingsFor(hole.letter);
    if (typed.isNotEmpty && hole.state == CrocState.up) {
      for (final s in spellings) {
        if (s.startsWith(typed)) return s;
      }
    }
    return spellings.first;
  }

  /// [hole] のワニについて、打ちかけのうち何文字が合っているか。
  int typedCountFor(Hole hole) {
    if (typed.isEmpty || hole.state != CrocState.up) return 0;
    return spellingShownFor(hole).startsWith(typed) ? typed.length : 0;
  }

  /// 次に押すキー (補助キーボードで光らせる)。
  /// 打ちかけがあればその続き、なければ一番あぶない (噛みつきそうな) ワニの最初のキー。
  Set<String> get nextKeys {
    final up = [
      for (final h in holes.values)
        if (h.state == CrocState.up) h,
    ];
    if (up.isEmpty) return {};
    final focus = this.focus;
    if (focus != null && typed.isEmpty) {
      return {spellingsFor(focus.letter).first[0]};
    }
    if (typed.isNotEmpty) {
      return {
        for (final h in up)
          if (typedCountFor(h) > 0 && spellingShownFor(h).length > typed.length)
            spellingShownFor(h)[typed.length],
      };
    }
    up.sort((a, b) => a.remainingMs.compareTo(b.remainingMs));
    return {spellingsFor(up.first.letter).first[0]};
  }

  void _hit(Hole hole) {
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
      ..remainingMs = _hitShowMs
      ..lastPoints = points
      ..reaction = crocReactions[(hits - 1) % crocReactions.length];
    notifyListeners();
  }

  /// [key] で叩ける穴。顔を出しているワニを優先し、なければ叩いた直後のワニ。
  /// [Level.oneWord] のレベルでは、上の囲みに出ているワニだけを叩ける。
  Hole? _holeFor(String key) {
    if (level.layout == HoleLayout.keyboard) return holes[key];
    final focus = this.focus;
    Hole? recentHit;
    for (final hole in holes.values) {
      if (hole.letter != key) continue;
      if (hole.state == CrocState.up && (!level.oneWord || hole == focus)) {
        return hole;
      }
      if (hole.state == CrocState.hit) recentHit = hole;
    }
    return recentHit;
  }

  void _miss({int penalty = missPenalty}) {
    misses++;
    combo = 0;
    score = max(0, score - penalty);
  }
}
