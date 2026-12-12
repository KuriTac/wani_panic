import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../ranking.dart';
import '../theme.dart';
import '../word_game_controller.dart';
import '../widgets/croc_painter.dart';
import '../widgets/key_guide.dart';
import '../widgets/panels.dart';
import 'game_screen.dart' show designSize, letterKeys;

/// 単語ステージ (レベル3、ジャンルモード) の画面。
/// 単語の札を持った子が1匹ずつ出てきて、ふりがなの通りに打つと叩ける。
class WordGameScreen extends StatefulWidget {
  const WordGameScreen({
    super.key,
    required this.stage,
    required this.ranking,
    this.random,
  });

  final WordStage stage;
  final Ranking ranking;

  /// テスト用。単語の選び方を決める。
  final Random? random;

  @override
  State<WordGameScreen> createState() => _WordGameScreenState();
}

class _WordGameScreenState extends State<WordGameScreen>
    with SingleTickerProviderStateMixin {
  late final WordGameController _game = WordGameController(
    widget.stage,
    random: widget.random,
  );
  late final Ticker _ticker = createTicker(_onTick);
  final _focusNode = FocusNode();
  final _nameController = TextEditingController();
  Duration _lastElapsed = Duration.zero;
  int? _pendingRank;
  int? _registeredRank;

  @override
  void initState() {
    super.initState();
    _game.addListener(_onGameChanged);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _game.dispose();
    _focusNode.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _start() {
    _pendingRank = null;
    _registeredRank = null;
    _game.start();
    _lastElapsed = Duration.zero;
    if (_ticker.isActive) _ticker.stop();
    if (_game.phase == WordGamePhase.playing) _ticker.start();
    _focusNode.requestFocus();
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _lastElapsed).inMicroseconds / 1000;
    _lastElapsed = elapsed;
    _game.tick(dt.clamp(0, 100));
  }

  void _onGameChanged() {
    if (_game.phase == WordGamePhase.finished && _ticker.isActive) {
      _ticker.stop();
      _pendingRank = widget.ranking.rankFor(widget.stage.id, _game.score);
      _nameController
        ..text = widget.ranking.lastName
        ..selection = TextSelection(
          baseOffset: 0,
          extentOffset: widget.ranking.lastName.length,
        );
    }
    setState(() {});
  }

  void _registerName() {
    if (_pendingRank == null) return;
    final name = _nameController.text.trim();
    setState(() {
      _registeredRank = widget.ranking.add(
        widget.stage.id,
        name.isEmpty ? 'ななし' : name,
        _game.score,
      );
      _pendingRank = null;
    });
    _focusNode.requestFocus();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (_pendingRank != null) return KeyEventResult.ignored;

    if (event.logicalKey == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop();
      return KeyEventResult.handled;
    }

    if (_game.phase != WordGamePhase.playing) {
      if (event.logicalKey == LogicalKeyboardKey.space ||
          event.logicalKey == LogicalKeyboardKey.enter) {
        _start();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    final letter = letterKeys[event.physicalKey];
    if (letter == null) return KeyEventResult.ignored;
    _game.pressKey(letter);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final playing = _game.phase == WordGamePhase.playing;
    final finished = _game.phase == WordGamePhase.finished;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Focus(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: _onKey,
        child: GestureDetector(
          onTap: _focusNode.requestFocus,
          child: Center(
            child: FittedBox(
              child: SizedBox.fromSize(
                size: designSize,
                child: Column(
                  children: [
                    _Header(game: _game),
                    _WordProgress(game: _game),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(36, 8, 36, 0),
                        child: Stack(
                          children: [
                            Positioned.fill(child: _WordField(game: _game)),
                            if (_game.phase == WordGamePhase.ready)
                              Positioned.fill(
                                child: _ReadyPanel(
                                  stage: widget.stage,
                                  top: widget.ranking
                                      .top(widget.stage.id)
                                      .firstOrNull,
                                  onStart: _start,
                                ),
                              ),
                            if (finished && _game.words.isEmpty)
                              Positioned.fill(
                                child: GamePanel(
                                  children: [
                                    const Text(
                                      'ことばが まだ ないよ',
                                      style: TextStyle(
                                        fontSize: 34,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'ステージを えらぶ がめんの\n「ことばを ふやす」で ふやしてね',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 22,
                                        color: AppColors.text,
                                      ),
                                    ),
                                    const SizedBox(height: 20),
                                    OutlinedButton(
                                      onPressed: () =>
                                          Navigator.of(context).pop(),
                                      child: const Text(
                                        'もどる',
                                        style: TextStyle(fontSize: 20),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else if (finished)
                              Positioned.fill(
                                child: ResultPanel(
                                  score: _game.score,
                                  maxScore: _game.maxScore,
                                  stats:
                                      'うてた ${_game.hits} / ${_game.words.length}ご  ・  '
                                      'ミス ${_game.misses} (かまれた ${_game.bites})\n'
                                      'さいだい ${_game.maxCombo} コンボ',
                                  ranking: widget.ranking.top(widget.stage.id),
                                  pendingRank: _pendingRank,
                                  registeredRank: _registeredRank,
                                  nameController: _nameController,
                                  onRegister: _registerName,
                                  onRetry: _start,
                                  onBack: () => Navigator.of(context).pop(),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    _HintBar(game: _game, playing: playing),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.game});

  final WordGameController game;

  @override
  Widget build(BuildContext context) {
    final Widget? badge = game.panic
        ? Container(
            height: 72,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.panic,
              borderRadius: BorderRadius.circular(36),
              border: Border.all(color: Colors.white, width: 3),
            ),
            child: const Text(
              'パニックタイム!',
              style: TextStyle(
                color: Colors.white,
                fontSize: 30,
                fontWeight: FontWeight.w900,
              ),
            ),
          )
        : game.combo >= 2
        ? Container(
            height: 72,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.orange,
              borderRadius: BorderRadius.circular(36),
            ),
            child: Text(
              '${game.combo} コンボ!',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 30,
                fontWeight: FontWeight.w700,
              ),
            ),
          )
        : null;
    return Container(
      height: 120,
      color: AppColors.header,
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  game.stage.id.startsWith('genre')
                      ? 'ジャンル'
                      : 'ステージ ${game.stage.id}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  game.stage.name,
                  style: const TextStyle(
                    color: AppColors.headerSub,
                    fontSize: 22,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 280, child: badge),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const Text(
                  'スコア',
                  style: TextStyle(color: AppColors.headerSub, fontSize: 22),
                ),
                Text(
                  formatScore(game.score),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 52,
                    height: 1.1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 何語目かのバー (例: 5 / 12 ご)。
class _WordProgress extends StatelessWidget {
  const _WordProgress({required this.game});

  final WordGameController game;

  @override
  Widget build(BuildContext context) {
    final total = game.words.length;
    final doneCount = switch (game.phase) {
      WordGamePhase.ready => 0,
      WordGamePhase.finished => total,
      WordGamePhase.playing =>
        game.wordIndex + (game.crocState == WordCrocState.up ? 0 : 1),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 20, 40, 12),
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : doneCount / total,
                minHeight: 20,
                color: game.panic ? AppColors.panic : AppColors.orange,
                backgroundColor: AppColors.track,
              ),
            ),
          ),
          SizedBox(
            width: 190,
            child: Text(
              total == 0 ? '' : '$doneCount / $total ご',
              textAlign: TextAlign.right,
              style: const TextStyle(color: AppColors.text, fontSize: 24),
            ),
          ),
        ],
      ),
    );
  }
}

/// 畑。真ん中の大きな穴から、単語の札を持った子が出てくる。
class _WordField extends StatelessWidget {
  const _WordField({required this.game});

  final WordGameController game;

  @override
  Widget build(BuildContext context) {
    var color = AppColors.field;
    if (game.panic) color = Color.lerp(color, AppColors.angry, 0.15)!;
    final bite = game.biteFlashMs / 400;
    if (bite > 0) color = Color.lerp(color, AppColors.miss, 0.45 * bite)!;
    final shake = sin(game.biteFlashMs / 25) * 10 * bite;
    final playing = game.phase == WordGamePhase.playing;

    return Transform.translate(
      offset: Offset(shake, 0),
      child: Container(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (playing && game.nextWord != null)
              Positioned(
                left: 24,
                top: 24,
                child: _NextCard(word: game.nextWord!),
              ),
            Positioned.fill(
              child: playing ? _WordCroc(game: game) : const _EmptyHole(),
            ),
          ],
        ),
      ),
    );
  }
}

const _holeWidth = 700.0;
const _holeHeight = 70.0;

/// 穴の上端の位置 (畑の上から)。
const _holeTop = 300.0;

class _EmptyHole extends StatelessWidget {
  const _EmptyHole({this.danger = 0});

  final double danger;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: _holeTop,
          height: _holeHeight,
          child: Center(
            child: SizedBox(
              width: _holeWidth,
              height: _holeHeight,
              child: CustomPaint(
                painter: HolePainter(active: true, danger: danger),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 単語の札を持った子。迫ってくるほど大きくなり、時間切れで噛みつく。
class _WordCroc extends StatelessWidget {
  const _WordCroc({required this.game});

  final WordGameController game;

  static const _riseMs = 180.0;
  static const _crocSize = 230.0;
  static const _room = 150.0;

  @override
  Widget build(BuildContext context) {
    var rise = 1.0;
    var scale = 1.0;
    var angle = 0.0;
    var dx = 0.0;
    var mood = CrocMood.alert;
    var danger = 0.0;
    var t = 0.0;

    switch (game.crocState) {
      case WordCrocState.up:
        final a = game.approach;
        rise = (game.wordElapsedMs / _riseMs).clamp(0.0, 1.0);
        scale = 1 + 0.3 * a;
        danger = ((a - 0.5) / 0.5).clamp(0.0, 1.0);
        if (a > 0.75) {
          mood = CrocMood.biting;
          dx = sin(game.wordElapsedMs / 18) * 6 * (a - 0.75) / 0.25;
        }
      case WordCrocState.hit:
        t = 1 - game.showRemainingMs / WordGameController.hitShowMs;
        mood = CrocMood.bonked;
        angle = sin(t * pi * 5) * 0.2 * (1 - t);
        rise = t < 0.5 ? 1.0 : 1 - (t - 0.5) / 0.5;
      case WordCrocState.bit:
        t = 1 - game.showRemainingMs / WordGameController.biteShowMs;
        mood = CrocMood.biting;
        danger = 1;
        scale = 1.3 + 0.3 * sin((t / 0.3).clamp(0.0, 1.0) * pi / 2);
        rise = t < 0.7 ? 1.0 : 1 - (t - 0.7) / 0.3;
    }

    // 子の頭は穴の上に出し、札は穴のふちに立てる
    final crocTop = _holeTop + 30 - (_crocSize * 1.45) * rise;
    final cardTop = _holeTop + 20 - 150 * rise;
    final typer = game.typer!;

    return LayoutBuilder(
      builder: (context, c) {
        final cx = c.maxWidth / 2;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            _EmptyHole(danger: game.approach),
            // 穴の線より下は隠す
            // 迫ってきて大きくなった子は、畑の上にはみ出してよい
            Positioned(
              left: 0,
              right: 0,
              top: -_room,
              height: _room + _holeTop + _holeHeight * 0.45,
              child: ClipRect(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: cx - _crocSize / 2 + dx,
                      top: crocTop + _room,
                      width: _crocSize,
                      height: _crocSize,
                      child: Transform(
                        alignment: const Alignment(0, 0.6),
                        transform: Matrix4.identity()
                          ..rotateZ(angle)
                          ..scaleByDouble(scale, scale, 1, 1),
                        child: CustomPaint(
                          painter: CrocPainter(
                            mood,
                            colorIndex: game.colorIndex,
                            angry: game.panic,
                            danger: danger,
                          ),
                        ),
                      ),
                    ),
                    if (game.crocState != WordCrocState.bit || t < 0.7)
                      Positioned(
                        left: cx - _WordCard.width / 2,
                        top: cardTop + _room,
                        child: Transform.rotate(
                          angle: angle * 0.5,
                          child: _WordCard(
                            typer: typer,
                            timeLeft: game.crocState == WordCrocState.up
                                ? 1 - game.approach
                                : 0,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (game.crocState == WordCrocState.hit)
              Positioned(
                left: 0,
                right: 0,
                top: 20 - t * 30,
                child: Opacity(
                  opacity: (1 - t).clamp(0.0, 1.0),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.holeRim),
                        ),
                        child: Text(
                          game.reaction,
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        '+${game.lastPoints}',
                        style: const TextStyle(
                          color: AppColors.points,
                          fontSize: 40,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (game.crocState == WordCrocState.bit)
              Positioned(
                left: 0,
                right: 0,
                top: 10 - t * 20,
                child: Opacity(
                  opacity: t < 0.7 ? 1.0 : ((1 - t) / 0.3).clamp(0.0, 1.0),
                  child: const Column(
                    children: [
                      Text(
                        'ガブッ!',
                        style: TextStyle(
                          color: AppColors.miss,
                          fontSize: 64,
                          fontWeight: FontWeight.w900,
                          shadows: [Shadow(color: Colors.white, blurRadius: 6)],
                        ),
                      ),
                      Text(
                        '-${WordGameController.bitePenalty}',
                        style: TextStyle(
                          color: AppColors.miss,
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// 子が持っている単語の札。ひらがなの上にふりがな、上の端に残り時間のバー。
/// 打ち終わった字は緑、打っている字は打ちかけのローマ字をオレンジにする。
class _WordCard extends StatelessWidget {
  const _WordCard({required this.typer, required this.timeLeft});

  final WordTyper typer;

  /// 残り時間の割合 (1 で出たばかり)。
  final double timeLeft;

  static const width = 640.0;

  @override
  Widget build(BuildContext context) {
    const done = Color(0xFF2E9E44);
    const todo = Color(0xFF333333);
    return Container(
      width: width,
      padding: const EdgeInsets.fromLTRB(32, 12, 32, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.holeRim, width: 5),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 8)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: timeLeft,
              minHeight: 12,
              color: timeLeft < 0.3 ? AppColors.miss : AppColors.orange,
              backgroundColor: AppColors.track,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < typer.kana.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Column(
                    children: [
                      _furigana(i, done),
                      Text(
                        typer.kana[i],
                        style: TextStyle(
                          fontSize: typer.kana.length > 4 ? 60 : 72,
                          height: 1.1,
                          fontWeight: FontWeight.w700,
                          color: i < typer.index ? done : todo,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _furigana(int i, Color done) {
    final spelling = typer.spellingShown(i);
    const style = TextStyle(
      fontSize: 26,
      fontWeight: FontWeight.w700,
      letterSpacing: 2,
    );
    if (i < typer.index) {
      return Text(spelling, style: style.copyWith(color: done));
    }
    if (i > typer.index) {
      return Text(spelling, style: style.copyWith(color: AppColors.dashed));
    }
    final typed = typer.typed.length;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var j = 0; j < spelling.length; j++)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            decoration: j == typed
                ? BoxDecoration(
                    color: AppColors.orange,
                    borderRadius: BorderRadius.circular(6),
                  )
                : null,
            child: Text(
              spelling[j],
              style: style.copyWith(
                color: j < typed
                    ? done
                    : j == typed
                    ? Colors.white
                    : const Color(0xFF333333),
                letterSpacing: 0,
              ),
            ),
          ),
      ],
    );
  }
}

class _NextCard extends StatelessWidget {
  const _NextCard({required this.word});

  final String word;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 200,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.holeRim, width: 3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'つぎ',
            style: TextStyle(fontSize: 18, color: AppColors.text),
          ),
          Text(
            word,
            style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _HintBar extends StatelessWidget {
  const _HintBar({required this.game, required this.playing});

  final WordGameController game;
  final bool playing;

  @override
  Widget build(BuildContext context) {
    final wrong = game.wrongKey;
    final panicSoon =
        playing &&
        !game.panic &&
        game.isPanicWord(game.wordIndex + 1) &&
        wrong == null;
    final (String text, Color bg, Color border, Color color) = panicSoon
        ? (
            'つぎから パニックタイム! みんなが おこるよ',
            const Color(0xFFFFE3DF),
            AppColors.panic,
            AppColors.panic,
          )
        : wrong != null
        ? (
            '$wrong を おしたよ。ゆびの いちを たしかめよう',
            const Color(0xFFFFE3DF),
            AppColors.miss,
            AppColors.miss,
          )
        : (
            game.stage.hint,
            AppColors.hintBg,
            AppColors.hintBorder,
            AppColors.text,
          );

    return Container(
      height: 150,
      margin: const EdgeInsets.fromLTRB(36, 10, 36, 20),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border, width: 2),
      ),
      child: Row(
        children: [
          KeyGuide(
            next: game.nextKeys,
            typed: game.typer?.typed ?? '',
            wrong: wrong,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: color,
                fontSize: 22,
                fontWeight: panicSoon ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadyPanel extends StatelessWidget {
  const _ReadyPanel({
    required this.stage,
    required this.top,
    required this.onStart,
  });

  final WordStage stage;
  final RankEntry? top;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return GamePanel(
      children: [
        Text(
          stage.name,
          style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        const Text(
          'でてきた こが もっている ことばを ローマじで\n'
          'うって たたこう。おそいと ガブッ! と かまれるよ',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 20, color: AppColors.text),
        ),
        if (top case final top?) ...[
          const SizedBox(height: 8),
          Text(
            '1い ${top.name}  ${formatScore(top.score)} てん',
            style: const TextStyle(fontSize: 22, color: AppColors.text),
          ),
        ],
        const SizedBox(height: 28),
        FilledButton(
          onPressed: onStart,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.orange,
            padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 18),
          ),
          child: const Text('スタート', style: TextStyle(fontSize: 28)),
        ),
        const SizedBox(height: 12),
        const Text(
          'スペースキーでも はじまるよ  ・  Esc で もどる',
          style: TextStyle(fontSize: 18, color: AppColors.text),
        ),
      ],
    );
  }
}
