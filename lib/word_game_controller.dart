import 'dart:math';

import 'package:flutter/foundation.dart';

import 'kana.dart';
import 'theme.dart' show characterColorCount;
import 'words.dart';

/// 1つの単語をローマ字で打つ。打ち方はひらがな1文字ごとに複数受け付ける
/// (し は SI でも SHI でも)。ん は NN でも、次の字が子音なら N 1回でもよい。
class WordTyper {
  WordTyper(this.word) : kana = word.split('');

  final String word;
  final List<String> kana;

  /// 今打っているひらがなの番号。
  int index = 0;

  /// 今のひらがなの、打ちかけのローマ字。
  String typed = '';

  /// 打ち終わったひらがなの、実際の打ち方。
  final List<String> done = [];

  bool get finished => index >= kana.length;

  /// キーを押す。合っていれば true。間違えたら何も変えずに false。
  bool press(String key) {
    if (finished) return false;
    final current = kana[index];

    // ん を N 1回で打ったあと: N なら NN、次の字の頭なら N 1回で決める
    if (current == 'ん' && typed == 'N') {
      if (key == 'N') {
        _complete('NN');
        return true;
      }
      if (index + 1 < kana.length &&
          _singleNOk(kana[index + 1]) &&
          spellingsFor(kana[index + 1]).any((s) => s.startsWith(key))) {
        _complete('N');
        return press(key);
      }
      return false;
    }

    final next = typed + key;
    final spellings = spellingsFor(current).where((s) => s.startsWith(next));
    if (spellings.isEmpty) return false;
    if (current == 'ん' && next == 'N') {
      // 単語の最後の ん は N 1回で決める
      if (index == kana.length - 1) {
        _complete('N');
      } else {
        typed = next;
      }
      return true;
    }
    if (spellings.contains(next)) {
      _complete(next);
    } else {
      typed = next;
    }
    return true;
  }

  /// [nextKana] の前の ん を N 1回で打ってよいか (な行、や行、母音の前はだめ)。
  static bool _singleNOk(String nextKana) =>
      !'AIUEOYN'.contains(spellingsFor(nextKana).first[0]);

  void _complete(String spelling) {
    done.add(spelling);
    typed = '';
    index++;
  }

  /// [i] 番目のひらがなのふりがな。打ち終わった字は打った通り、
  /// 打っている字は打ちかけに合う打ち方、まだの字は基本の打ち方。
  String spellingShown(int i) {
    if (i < done.length) return done[i];
    final spellings = spellingsFor(kana[i]);
    if (i == index && typed.isNotEmpty) {
      return spellings.firstWhere(
        (s) => s.startsWith(typed),
        orElse: () => spellings.first,
      );
    }
    return spellings.first;
  }

  /// 次に押すキー (補助キーボードで光らせる)。
  Set<String> get nextKeys {
    if (finished) return {};
    if (kana[index] == 'ん' && typed == 'N') {
      return {
        'N',
        if (index + 1 < kana.length && _singleNOk(kana[index + 1]))
          spellingShown(index + 1)[0],
      };
    }
    return {spellingShown(index)[typed.length]};
  }
}

/// 単語ステージ (レベル3、ジャンルモード) の決まり。
class WordStage {
  const WordStage({
    required this.id,
    required this.name,
    required this.hint,
    required this.pickWords,
    this.panicWords = 3,
  });

  /// ランキングの ID にも使う。
  final String id;
  final String name;
  final String hint;

  /// 1ラウンドの単語を選ぶ。毎回ランダム。
  final List<String> Function(Random random) pickWords;

  /// 最後の何語をパニックタイム (制限時間が短く、怒った顔) にするか。
  final int panicWords;
}

enum WordGamePhase { ready, playing, finished }

/// 単語を持った子の状態。
enum WordCrocState {
  /// 顔を出して迫ってくる。
  up,

  /// 打ち終わって叩かれた。
  hit,

  /// 間に合わずに噛みついた。
  bit,
}

/// 単語ステージの1ラウンドの進行と得点を管理する。
/// 単語を持った子が1匹ずつ出てきて、制限時間までに打てば叩ける。
/// 間に合わないと噛まれて減点。最後の数語はパニックタイム。
class WordGameController extends ChangeNotifier {
  WordGameController(this.stage, {Random? random})
    : _random = random ?? Random();

  final WordStage stage;
  final Random _random;

  static const missPenalty = 10;
  static const bitePenalty = 30;
  static const hitShowMs = 700.0;
  static const biteShowMs = 900.0;
  static const wrongFlashMs = 300.0;

  /// 1語の制限時間 = 基本 + 1文字ごと。
  static const baseLimitMs = 2500.0;
  static const perKanaLimitMs = 2500.0;
  static const panicLimitScale = 0.75;

  WordGamePhase phase = WordGamePhase.ready;
  List<String> words = [];
  int wordIndex = 0;
  WordTyper? typer;
  WordCrocState crocState = WordCrocState.up;

  /// 今の単語が出てからの時間 (ms)。
  double wordElapsedMs = 0;

  /// 叩かれた、噛みついたあとの表示の残り時間。
  double showRemainingMs = 0;

  int score = 0;
  int combo = 0;
  int maxCombo = 0;
  int hits = 0;
  int misses = 0;
  int bites = 0;
  int colorIndex = 0;
  int lastPoints = 0;
  String reaction = '';

  /// 噛まれた直後の画面の揺れの残り時間。
  double biteFlashMs = 0;

  String? wrongKey;
  double wrongRemainingMs = 0;

  String get currentWord => words[wordIndex];
  String? get nextWord =>
      wordIndex + 1 < words.length ? words[wordIndex + 1] : null;

  /// 単語が少ないラウンド (じぶんの ことば など) はパニックタイムなし。
  bool isPanicWord(int i) =>
      words.length > stage.panicWords * 2 &&
      i >= words.length - stage.panicWords;

  bool get panic => phase == WordGamePhase.playing && isPanicWord(wordIndex);

  /// [i] 番目の単語の制限時間。
  double limitMsFor(int i) =>
      (baseLimitMs + perKanaLimitMs * words[i].length) *
      (isPanicWord(i) ? panicLimitScale : 1);

  double get limitMs => limitMsFor(wordIndex);

  /// 顔を出してから、どれだけ迫ってきたか。0 で出たばかり、1 で噛みつく。
  double get approach => crocState == WordCrocState.up
      ? (wordElapsedMs / limitMs).clamp(0.0, 1.0)
      : 0;

  /// 叩いた点数 = 1文字 50 + 速さ (最大 50) + コンボ (最大 100)。
  static int pointsFor({
    required int length,
    required double speedRatio,
    required int combo,
  }) =>
      50 * length +
      (50 * speedRatio.clamp(0, 1)).round() +
      min(combo - 1, 10) * 10;

  /// 全部の単語を出た瞬間に打ったときの得点。
  int get maxScore {
    var total = 0;
    for (var i = 0; i < words.length; i++) {
      total += pointsFor(length: words[i].length, speedRatio: 1, combo: i + 1);
    }
    return total;
  }

  /// 次に押すキー。
  Set<String> get nextKeys =>
      phase == WordGamePhase.playing && crocState == WordCrocState.up
      ? typer?.nextKeys ?? {}
      : {};

  void start() {
    words = stage.pickWords(_random);
    wordIndex = 0;
    score = 0;
    combo = 0;
    maxCombo = 0;
    hits = 0;
    misses = 0;
    bites = 0;
    biteFlashMs = 0;
    wrongKey = null;
    wrongRemainingMs = 0;
    colorIndex = -1;
    phase = words.isEmpty ? WordGamePhase.finished : WordGamePhase.playing;
    if (words.isNotEmpty) _showWord();
    notifyListeners();
  }

  void _showWord() {
    typer = WordTyper(currentWord);
    crocState = WordCrocState.up;
    wordElapsedMs = 0;
    // 前の子と違う色にする
    colorIndex = colorIndex < 0
        ? _random.nextInt(characterColorCount)
        : (colorIndex + 1 + _random.nextInt(characterColorCount - 1)) %
              characterColorCount;
  }

  void tick(double dtMs) {
    if (phase != WordGamePhase.playing) return;
    if (biteFlashMs > 0) biteFlashMs = max(0, biteFlashMs - dtMs);
    if (wrongRemainingMs > 0) {
      wrongRemainingMs -= dtMs;
      if (wrongRemainingMs <= 0) wrongKey = null;
    }

    switch (crocState) {
      case WordCrocState.up:
        wordElapsedMs += dtMs;
        if (wordElapsedMs >= limitMs) {
          // 間に合わなかった。噛まれる
          bites++;
          biteFlashMs = 400;
          _miss(bitePenalty);
          crocState = WordCrocState.bit;
          showRemainingMs = biteShowMs;
        }
      case WordCrocState.hit || WordCrocState.bit:
        showRemainingMs -= dtMs;
        if (showRemainingMs <= 0) _nextWord();
    }
    notifyListeners();
  }

  void _nextWord() {
    wordIndex++;
    if (wordIndex >= words.length) {
      phase = WordGamePhase.finished;
      return;
    }
    _showWord();
  }

  /// キーが押された。合っていたら true。
  /// 叩いた、噛みついたあとの表示中のキーは数えない。
  bool pressKey(String key) {
    if (phase != WordGamePhase.playing || crocState != WordCrocState.up) {
      return false;
    }
    final typer = this.typer!;
    if (!typer.press(key)) {
      wrongKey = key;
      wrongRemainingMs = wrongFlashMs;
      _miss(missPenalty);
      notifyListeners();
      return false;
    }
    if (typer.finished) _hit();
    notifyListeners();
    return true;
  }

  void _hit() {
    combo++;
    maxCombo = max(maxCombo, combo);
    hits++;
    lastPoints = pointsFor(
      length: currentWord.length,
      speedRatio: 1 - wordElapsedMs / limitMs,
      combo: combo,
    );
    score += lastPoints;
    reaction = _reactions[(hits - 1) % _reactions.length];
    crocState = WordCrocState.hit;
    showRemainingMs = hitShowMs;
  }

  static const _reactions = ['いてっ!', 'ひえ〜', 'まいった!', 'ぎゃふん', 'おぼえてろ〜', 'くやしい!'];

  void _miss(int penalty) {
    misses++;
    combo = 0;
    score = max(0, score - penalty);
  }
}

/// レベル3 (短い単語)。
final level3Stage = WordStage(
  id: '3-1',
  name: 'みじかい たんご',
  hint: 'ふりがなの とおりに うとう。さいしょは 2もじ',
  pickWords: pickLevel3Words,
);

/// ジャンルモードのステージ。
WordStage genreStage(WordGenre genre) => WordStage(
  id: 'genre-${genre.id}',
  name: genre.name,
  hint: 'えらんだ ジャンルの ことばが でるよ',
  pickWords: (random) => pickGenreWords(genre.words, random),
);

/// じぶんの ことば (足した単語) のステージ。
WordStage customWordsStage(CustomWords custom) => WordStage(
  id: 'genre-custom',
  name: 'じぶんの ことば',
  hint: 'じぶんで ふやした ことばが でるよ',
  pickWords: (random) => pickGenreWords(custom.words, random),
);
