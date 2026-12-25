import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../game_controller.dart';
import '../levels.dart';
import '../ranking.dart';
import '../theme.dart';
import '../widgets/croc_hole.dart';
import '../widgets/key_guide.dart';
import '../widgets/panels.dart';
import '../widgets/tunnel_lane.dart';

/// 物理キーの位置 → 英字。日本語入力のオンオフに関係なく判定できる。
final letterKeys = <PhysicalKeyboardKey, String>{
  PhysicalKeyboardKey.keyA: 'A',
  PhysicalKeyboardKey.keyB: 'B',
  PhysicalKeyboardKey.keyC: 'C',
  PhysicalKeyboardKey.keyD: 'D',
  PhysicalKeyboardKey.keyE: 'E',
  PhysicalKeyboardKey.keyF: 'F',
  PhysicalKeyboardKey.keyG: 'G',
  PhysicalKeyboardKey.keyH: 'H',
  PhysicalKeyboardKey.keyI: 'I',
  PhysicalKeyboardKey.keyJ: 'J',
  PhysicalKeyboardKey.keyK: 'K',
  PhysicalKeyboardKey.keyL: 'L',
  PhysicalKeyboardKey.keyM: 'M',
  PhysicalKeyboardKey.keyN: 'N',
  PhysicalKeyboardKey.keyO: 'O',
  PhysicalKeyboardKey.keyP: 'P',
  PhysicalKeyboardKey.keyQ: 'Q',
  PhysicalKeyboardKey.keyR: 'R',
  PhysicalKeyboardKey.keyS: 'S',
  PhysicalKeyboardKey.keyT: 'T',
  PhysicalKeyboardKey.keyU: 'U',
  PhysicalKeyboardKey.keyV: 'V',
  PhysicalKeyboardKey.keyW: 'W',
  PhysicalKeyboardKey.keyX: 'X',
  PhysicalKeyboardKey.keyY: 'Y',
  PhysicalKeyboardKey.keyZ: 'Z',
};

/// 画面はこの大きさで組み、ウィンドウに合わせて拡大縮小する。
const designSize = Size(1200, 760);

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.level, required this.ranking});

  final Level level;
  final Ranking ranking;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  late final GameController _game = GameController(widget.level);
  late final Ticker _ticker = createTicker(_onTick);
  final _focusNode = FocusNode();
  final _nameController = TextEditingController();
  Duration _lastElapsed = Duration.zero;

  /// ランクインして名前の入力待ちのときの順位 (0始まり)。
  int? _pendingRank;

  /// 今回登録した順位 (0始まり)。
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
    _ticker.start();
    _focusNode.requestFocus();
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _lastElapsed).inMicroseconds / 1000;
    _lastElapsed = elapsed;
    // ウィンドウが隠れていた後などの大きな飛びは抑える
    _game.tick(dt.clamp(0, 100));
  }

  void _onGameChanged() {
    if (_game.phase == GamePhase.finished && _ticker.isActive) {
      _ticker.stop();
      _pendingRank = widget.ranking.rankFor(widget.level.id, _game.score);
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
        widget.level.id,
        name.isEmpty ? 'ななし' : name,
        _game.score,
      );
      _pendingRank = null;
    });
    _focusNode.requestFocus();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    // 名前の入力中は、スペースや変換の確定でゲームを動かさない
    if (_pendingRank != null) return KeyEventResult.ignored;

    if (event.logicalKey == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop();
      return KeyEventResult.handled;
    }

    if (_game.phase != GamePhase.playing) {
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
                    _TimeBar(game: _game),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(36, 8, 36, 0),
                        child: Stack(
                          children: [
                            Positioned.fill(child: _Field(game: _game)),
                            if (_game.phase == GamePhase.ready)
                              Positioned.fill(
                                child: _ReadyPanel(
                                  level: widget.level,
                                  top: widget.ranking
                                      .top(widget.level.id)
                                      .firstOrNull,
                                  onStart: _start,
                                ),
                              ),
                            if (_game.phase == GamePhase.finished)
                              Positioned.fill(
                                child: ResultPanel(
                                  score: _game.score,
                                  maxScore: _game.maxScore,
                                  stats:
                                      'たたいた ${_game.hits}  ・  ミス ${_game.misses}'
                                      '${widget.level.isWani ? ' (かまれた ${_game.bites})' : ''}\n'
                                      'さいだい ${_game.maxCombo} コンボ',
                                  ranking: widget.ranking.top(widget.level.id),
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
                    _HintBar(game: _game),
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

  final GameController game;

  @override
  Widget build(BuildContext context) {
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
                  'ステージ ${game.level.id}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  game.level.name,
                  style: const TextStyle(
                    color: AppColors.headerSub,
                    fontSize: 22,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 280,
            child: game.panic
                ? _PanicBadge(game: game)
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
                : null,
          ),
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

/// パニックタイム中に、ヘッダーの真ん中で点滅する札。コンボ数も小さく出す。
class _PanicBadge extends StatelessWidget {
  const _PanicBadge({required this.game});

  final GameController game;

  @override
  Widget build(BuildContext context) {
    final pulse = 0.5 + 0.5 * sin(game.elapsedMs / 120);
    return Container(
      height: 80,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Color.lerp(AppColors.panic, AppColors.orangeDark, pulse),
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: Colors.white, width: 3),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'パニックタイム!',
            style: TextStyle(
              color: Colors.white,
              fontSize: 30,
              height: 1.1,
              fontWeight: FontWeight.w900,
            ),
          ),
          if (game.combo >= 2)
            Text(
              '${game.combo} コンボ',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                height: 1.1,
              ),
            ),
        ],
      ),
    );
  }
}

class _TimeBar extends StatelessWidget {
  const _TimeBar({required this.game});

  final GameController game;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 20, 40, 12),
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: 1 - game.progress,
                minHeight: 20,
                color: game.panic ? AppColors.panic : AppColors.orange,
                backgroundColor: AppColors.track,
              ),
            ),
          ),
          SizedBox(
            width: 190,
            child: Text(
              'のこり ${game.secondsLeft}びょう',
              textAlign: TextAlign.right,
              style: const TextStyle(color: AppColors.text, fontSize: 24),
            ),
          ),
        ],
      ),
    );
  }
}

/// 畑の色。パニックタイムは赤っぽく脈打ち、噛まれた直後は赤く光る。
Color _fieldColor(GameController game) {
  var color = AppColors.field;
  if (game.panic) {
    final pulse = 0.5 + 0.5 * sin(game.elapsedMs / 200);
    color = Color.lerp(color, AppColors.angry, 0.12 + 0.08 * pulse)!;
  }
  final bite = game.biteFlashMs / 400;
  if (bite > 0) color = Color.lerp(color, AppColors.miss, 0.45 * bite)!;
  return color;
}

/// 噛まれた直後の畑の揺れ。
Offset _biteShake(GameController game) =>
    Offset(sin(game.biteFlashMs / 25) * 10 * game.biteFlashMs / 400, 0);

class _Field extends StatelessWidget {
  const _Field({required this.game});

  final GameController game;

  @override
  Widget build(BuildContext context) {
    if (game.level.layout == HoleLayout.free) return _WaniField(game: game);
    final rows = game.level.rows;
    final multiRow = rows.length > 1;
    // ワニワニらしい1段のレベルは、壁のトンネルからワニが迫ってくる形にする
    if (game.level.isWani && !multiRow) {
      return Transform.translate(
        offset: _biteShake(game),
        child: Container(
          decoration: BoxDecoration(
            color: _fieldColor(game),
            borderRadius: BorderRadius.circular(28),
          ),
          child: LayoutBuilder(
            builder: (context, c) => TunnelField(
              game: game,
              holeIds: keyRows[rows.single].split(''),
              size: c.biggest,
              top: c.maxHeight * 0.06,
              keyPlates: true,
            ),
          ),
        ),
      );
    }

    return Transform.translate(
      offset: _biteShake(game),
      child: Container(
        decoration: BoxDecoration(
          color: _fieldColor(game),
          borderRadius: BorderRadius.circular(28),
        ),
        alignment: Alignment.center,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // 一番長い段 (ずれ込み) と段の数が収まる穴の大きさ
            final columns = [
              for (final row in rows)
                keyRows[row].length + (multiRow ? rowOffsets[row] : 0),
            ].reduce((a, b) => a > b ? a : b);
            final unit = [
              (constraints.maxWidth - 48) / columns,
              (constraints.maxHeight - 24) / (rows.length * 1.95),
              120.0,
            ].reduce((a, b) => a < b ? a : b);
            return _rows(rows, multiRow, unit);
          },
        ),
      ),
    );
  }

  Widget _rows(List<int> rows, bool multiRow, double unit) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final row in rows)
            Padding(
              // 複数の段を出すときは、JIS配列と同じように段をずらす
              padding: EdgeInsets.only(
                left: multiRow ? rowOffsets[row] * unit : 0,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final letter in keyRows[row].split(''))
                    CrocHole(
                      letter: letter,
                      hole: game.holes[letter]!,
                      active: game.usesKey(letter),
                      wrong: game.wrongKey == letter,
                      unit: unit,
                      wani: game.level.isWani,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 穴とキーが関係ないレベルの畑。穴が [_singleRowMax] 個までなら横一列に、
/// それより多いときは奥と手前の2列に、互い違いに並べる。
/// 噛まれると畑が揺れて赤く光り、パニックタイムは畑が赤っぽくなる。
class _WaniField extends StatelessWidget {
  const _WaniField({required this.game});

  /// 横一列に並べる穴の数の上限。
  static const _singleRowMax = 6;

  final GameController game;

  @override
  Widget build(BuildContext context) {
    final ids = freeHoleIds(game.level);
    final oneRow = ids.length <= _singleRowMax;
    final back = oneRow ? <String>[] : ids.sublist(0, (ids.length / 2).ceil());
    final front = oneRow ? ids : ids.sublist(back.length);
    return Transform.translate(
      offset: _biteShake(game),
      child: Container(
        decoration: BoxDecoration(
          color: _fieldColor(game),
          borderRadius: BorderRadius.circular(28),
        ),
        child: LayoutBuilder(
          builder: (context, c) {
            final columns = max(back.length, front.length) + (oneRow ? 0 : 0.5);
            final oneWord = game.level.oneWord;
            // 上に大きな囲みを出すときは、その分ワニを小さくする
            final unit = min(
              c.maxWidth / (columns * 1.3),
              oneWord ? min(c.maxHeight * 0.28, 150.0) : 140.0,
            );
            final step = unit * 1.3;

            Widget row(
              List<String> holes,
              double y,
              double scale,
              double shift,
            ) {
              final u = unit * scale;
              final width = (holes.length - 1) * step + u;
              final left = (c.maxWidth - width) / 2 + shift;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  for (var i = 0; i < holes.length; i++)
                    Positioned(
                      left: left + i * step,
                      // 穴の上端が y に来るように置く (ワニの分だけ上に余白がある)
                      top: y - u,
                      child: CrocHole(
                        letter: game.holes[holes[i]]!.letter,
                        hole: game.holes[holes[i]]!,
                        active: true,
                        wrong: false,
                        unit: u,
                        wani: true,
                        showKeyLabel: false,
                        furigana: game.level.kana
                            ? game.spellingShownFor(game.holes[holes[i]]!)
                            : null,
                        typedCount: game.typedCountFor(game.holes[holes[i]]!),
                        noSign: oneWord,
                        focused: oneWord && game.focus == game.holes[holes[i]],
                      ),
                    ),
                ],
              );
            }

            if (oneRow) {
              final focus = game.focus;
              final cardH = c.maxHeight * 0.3;
              // ひらがなの囲みは真ん中に置いたまま。英字の札は、狙うワニの真上に出す
              final cardX = focus == null || game.level.kana
                  ? null
                  : TunnelField.laneCenter(
                      c.maxWidth,
                      front.length,
                      front.indexWhere((id) => game.holes[id] == focus),
                    );
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  if (oneWord && (cardX != null || game.level.kana))
                    Positioned(
                      top: c.maxHeight * 0.04,
                      height: cardH,
                      left: cardX == null ? 0 : cardX - cardH,
                      right: cardX == null ? 0 : null,
                      width: cardX == null ? null : cardH * 2,
                      child: Center(
                        child: _WordCard(
                          height: cardH,
                          letter: focus?.letter,
                          furigana: focus == null || !game.level.kana
                              ? null
                              : game.spellingShownFor(focus),
                          typedCount: focus == null
                              ? 0
                              : game.typedCountFor(focus),
                          danger: focus?.approach ?? 0,
                        ),
                      ),
                    ),
                  if (oneWord)
                    // 壁のトンネルから、ワニがこちらへ迫ってくる
                    Positioned.fill(
                      child: TunnelField(
                        game: game,
                        holeIds: front,
                        size: c.biggest,
                        top: c.maxHeight * 0.4,
                      ),
                    )
                  else
                    Positioned.fill(
                      child: row(front, c.maxHeight * 0.5 + unit * 0.3, 1.0, 0),
                    ),
                ],
              );
            }
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: row(back, c.maxHeight * 0.4, 0.88, -step * 0.25),
                ),
                Positioned.fill(
                  child: row(front, c.maxHeight * 0.78, 1.0, step * 0.25),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 畑の上の大きな囲み。いま叩くワニの文字を1つだけ、大きく出す。
/// ひらがなには上にふりがなを付ける (打ったところはオレンジ)。ワニが迫ってくるほど、ふちが赤くなる。
class _WordCard extends StatelessWidget {
  const _WordCard({
    required this.height,
    required this.letter,
    required this.furigana,
    required this.typedCount,
    required this.danger,
  });

  final double height;

  /// 出す文字。null ならワニがいないので空の囲み。
  final String? letter;
  final String? furigana;
  final int typedCount;

  /// 0 で出たばかり、1 で噛みつく。
  final double danger;

  @override
  Widget build(BuildContext context) {
    final letter = this.letter;
    final furigana = this.furigana;
    final hot = ((danger - 0.5) / 0.5).clamp(0.0, 1.0);
    return Container(
      width: height * (letter != null && furigana == null ? 1.3 : 1.9),
      height: height,
      decoration: BoxDecoration(
        color: letter == null
            ? Colors.white.withValues(alpha: 0.35)
            : Colors.white,
        borderRadius: BorderRadius.circular(height * 0.14),
        border: Border.all(
          color: letter == null
              ? AppColors.dashed
              : Color.lerp(AppColors.holeRim, AppColors.miss, hot)!,
          width: letter == null ? 2 : 4 + hot * 3,
        ),
      ),
      child: letter == null
          ? null
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (furigana != null) ...[
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: furigana.substring(0, typedCount),
                          style: const TextStyle(color: AppColors.orangeDark),
                        ),
                        TextSpan(text: furigana.substring(typedCount)),
                      ],
                    ),
                    style: TextStyle(
                      fontSize: height * 0.2,
                      height: 1,
                      fontWeight: FontWeight.w700,
                      letterSpacing: height * 0.02,
                      color: AppColors.text,
                    ),
                  ),
                  SizedBox(height: height * 0.04),
                ],
                Text(
                  letter,
                  style: TextStyle(
                    // ふりがなが無いときは、その分も大きく出す
                    fontSize: height * (furigana == null ? 0.78 : 0.52),
                    height: 1,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF333333),
                  ),
                ),
              ],
            ),
    );
  }
}

class _HintBar extends StatelessWidget {
  const _HintBar({required this.game});

  final GameController game;

  @override
  Widget build(BuildContext context) {
    final wrong = game.wrongKey;
    // 文字を1つずつ出すレベルでは、補助キーボードも出す
    final guide = game.level.kana || game.level.oneWord;
    // 画面に無いキーを押したときは、何を押したかを出す。
    // 穴の下にキーの札が無いレベルでは、間違えたらいつも出す
    final showWrong =
        wrong != null &&
        (game.level.layout == HoleLayout.free ||
            !game.holes.containsKey(wrong));
    final toPanic = game.secondsToPanic;
    final panicSoon =
        !showWrong &&
        game.phase == GamePhase.playing &&
        toPanic != null &&
        toPanic <= 3;

    final (String text, Color bg, Color border, Color color) = panicSoon
        ? (
            'あと $toPanic びょうで パニックタイム! みんなが おこるよ',
            const Color(0xFFFFE3DF),
            AppColors.panic,
            AppColors.panic,
          )
        : showWrong
        ? (
            '$wrong を おしたよ。ゆびの いちを たしかめよう',
            const Color(0xFFFFE3DF),
            AppColors.miss,
            AppColors.miss,
          )
        : (
            game.level.hint,
            AppColors.hintBg,
            AppColors.hintBorder,
            AppColors.text,
          );

    final message = Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: color,
        fontSize: guide ? 22 : 26,
        fontWeight: panicSoon ? FontWeight.w700 : FontWeight.w400,
      ),
    );

    return Container(
      height: guide ? 150 : 84,
      margin: EdgeInsets.fromLTRB(36, guide ? 10 : 16, 36, 20),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border, width: 2),
      ),
      child: guide
          ? Row(
              children: [
                KeyGuide(
                  next: game.phase == GamePhase.playing ? game.nextKeys : {},
                  typed: game.typed,
                  wrong: showWrong ? wrong : null,
                ),
                const SizedBox(width: 16),
                Expanded(child: message),
              ],
            )
          : message,
    );
  }
}

class _ReadyPanel extends StatelessWidget {
  const _ReadyPanel({
    required this.level,
    required this.top,
    required this.onStart,
  });

  final Level level;
  final RankEntry? top;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return GamePanel(
      children: [
        Text(
          level.name,
          style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Text(
          level.kana
              ? 'でてくる もじ: あ〜ん の ${level.keys.length}もじ'
              : level.keys.length > 10
              ? 'つかう キー: A〜Z ぜんぶ'
              : 'つかう キー: ${level.keys.split('').join(' ')}',
          style: const TextStyle(fontSize: 22, color: AppColors.text),
        ),
        if (level.isWani) ...[
          const SizedBox(height: 8),
          Text(
            '${level.kana
                ? 'うえに でた もじを ローマじで'
                : level.oneWord
                ? 'うえに でた もじの キーを'
                : 'でてきた こが もっている キーを'} うって たたこう。\n'
            'おそいと せまってきて ガブッ! と かまれるよ',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 20, color: AppColors.text),
          ),
        ],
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
