import 'dart:math';

import 'package:flutter/material.dart';

import '../game_controller.dart';
import '../levels.dart';
import '../theme.dart';
import 'croc_painter.dart';

/// 穴と、そこから出るワニ、キーの札。
/// 見た目はすべて [hole] の状態と残り時間から決まるので、毎フレーム作り直す。
///
/// [wani] が true のときはワニワニらしい動きになる:
/// 穴の下にキーの札を出さず、ワニは顔を出したまま迫ってきて、
/// 間に合わないと大きく噛みつく。叩くとセリフを言ってひっくり返る。
class CrocHole extends StatelessWidget {
  const CrocHole({
    super.key,
    required this.letter,
    required this.hole,
    required this.active,
    required this.wrong,
    required this.unit,
    this.wani = false,
    this.showKeyLabel = true,
    this.furigana,
    this.typedCount = 0,
    this.noSign = false,
    this.focused = false,
  });

  /// ワニに札を持たせない (ひらがなは畑の上の大きな囲みに出す)。
  final bool noSign;

  /// 上の囲みに出ているのがこの穴のワニか (穴の下に ▲ を出す)。
  final bool focused;

  /// 穴の下にキーの札を出すか (穴 = キーのレベル)。[wani] のときだけ使う。
  final bool showKeyLabel;

  /// ひらがなのワニのふりがな (ローマ字)。英字のレベルでは null。
  final String? furigana;

  /// ふりがなのうち、打ち終わった文字数。
  final int typedCount;

  final String letter;
  final Hole hole;

  /// ワニワニらしい動きにするか。
  final bool wani;

  /// このレベルで使うキーか。
  final bool active;

  /// 間違えて押された直後か。
  final bool wrong;

  /// 穴1つ分の幅。
  final double unit;

  static const _riseMs = 120.0;

  double get _holeTop => unit * 1.0;
  double get _clipBottom => _holeTop + unit * 0.12;
  double get _upTop => unit * 0.3;
  double get _crocWidth => unit * 0.78;

  @override
  Widget build(BuildContext context) {
    if (wani) return _waniBuild();
    return SizedBox(
      width: unit,
      height: unit * 1.95,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: unit * 0.02,
            top: _holeTop,
            width: unit * 0.96,
            height: unit * 0.34,
            child: CustomPaint(painter: HolePainter(active: active)),
          ),
          if (hole.state != CrocState.hidden) ..._croc(),
          Positioned(
            left: unit * 0.24,
            top: unit * 1.42,
            width: unit * 0.52,
            height: unit * 0.52,
            child: _KeyLabel(
              letter: letter,
              active: active,
              target: hole.state == CrocState.up,
              wrong: wrong,
              unit: unit,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _croc() {
    final (rise, mood, t) = switch (hole.state) {
      CrocState.up => (
        ((hole.upMs - hole.remainingMs) / _riseMs).clamp(0.0, 1.0),
        CrocMood.alert,
        0.0,
      ),
      CrocState.hit => () {
        final t = 1 - hole.remainingMs / GameController.hitShowMs;
        return (1 - t * 0.75, CrocMood.bonked, t);
      }(),
      CrocState.escaped => () {
        final t = 1 - hole.remainingMs / GameController.escapeShowMs;
        return (t < 0.7 ? 1.0 : (1 - t) / 0.3, CrocMood.biting, t);
      }(),
      CrocState.hidden => (0.0, CrocMood.alert, 0.0),
    };
    final top = _clipBottom + (_upTop - _clipBottom) * rise;

    return [
      // 穴の線より下は隠す
      Positioned(
        left: 0,
        top: -unit * 0.5,
        width: unit,
        height: _clipBottom + unit * 0.5,
        child: ClipRect(
          child: Stack(
            children: [
              Positioned(
                left: (unit - _crocWidth) / 2,
                top: top + unit * 0.5,
                width: _crocWidth,
                height: unit * 0.86,
                child: _Croc(
                  letter: letter,
                  mood: mood,
                  unit: unit,
                  colorIndex: hole.colorIndex,
                ),
              ),
            ],
          ),
        ),
      ),
      if (hole.state == CrocState.hit) ..._hitEffects(t),
      if (hole.state == CrocState.escaped)
        Positioned(
          left: -unit * 0.3,
          width: unit * 1.6,
          top: unit * 0.0 - t * unit * 0.15,
          child: Text(
            'ガブッ!',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.miss,
              fontSize: unit * 0.24,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
    ];
  }

  // ---- ワニワニらしい動き ----

  Widget _waniBuild() {
    return SizedBox(
      width: unit,
      height: unit * (showKeyLabel ? 1.95 : 1.4),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: unit * 0.02,
            top: _holeTop,
            width: unit * 0.96,
            height: unit * 0.34,
            child: CustomPaint(
              painter: HolePainter(active: true, danger: hole.approach),
            ),
          ),
          if (hole.state != CrocState.hidden) ..._waniCroc(),
          if (focused)
            Positioned(
              left: 0,
              right: 0,
              top: unit * 1.4,
              child: Text(
                '▲',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: unit * 0.26,
                  height: 1,
                  color: AppColors.orangeDark,
                ),
              ),
            ),
          if (showKeyLabel)
            Positioned(
              left: unit * 0.24,
              top: unit * 1.42,
              width: unit * 0.52,
              height: unit * 0.52,
              child: _KeyLabel(
                letter: letter,
                active: active,
                target: hole.state == CrocState.up,
                wrong: wrong,
                unit: unit,
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _waniCroc() {
    var rise = 1.0;
    var scale = 1.0;
    var dx = 0.0;
    var angle = 0.0;
    var squash = 1.0;
    var mood = CrocMood.alert;
    var danger = 0.0;
    var t = 0.0;

    switch (hole.state) {
      case CrocState.up:
        final a = hole.approach;
        rise = ((hole.upMs - hole.remainingMs) / _riseMs).clamp(0.0, 1.0);
        // 顔を出したまま、少しずつ前に迫ってくる (大きくなる)
        scale = 1 + 0.55 * a;
        danger = ((a - 0.5) / 0.5).clamp(0.0, 1.0);
        // 噛みつく寸前はガタガタ震える
        if (a > 0.7) {
          dx = sin(hole.remainingMs / 18) * unit * 0.04 * (a - 0.7) / 0.3;
        }
        if (a > 0.75) mood = CrocMood.biting;
      case CrocState.hit:
        t = 1 - hole.remainingMs / GameController.reactShowMs;
        mood = CrocMood.bonked;
        // ぐらぐら揺れて、つぶれて、引っ込む
        angle = sin(t * pi * 5) * 0.25 * (1 - t);
        squash = t < 0.15 ? 1 - t * 1.5 : 0.78 + 0.22 * ((t - 0.15) / 0.85);
        rise = t < 0.55 ? 1.0 : 1 - (t - 0.55) / 0.45;
      case CrocState.escaped:
        t = 1 - hole.remainingMs / GameController.biteShowMs;
        mood = CrocMood.biting;
        danger = 1;
        // ガブッと飛びかかってから、引っ込む
        scale = 1.55 + 0.45 * sin((t / 0.35).clamp(0.0, 1.0) * pi / 2);
        rise = t < 0.7 ? 1.0 : 1 - (t - 0.7) / 0.3;
      case CrocState.hidden:
        break;
    }

    final crocH = unit * 0.86;
    final top = _clipBottom + (_upTop - _clipBottom) * rise;
    const room = 2.5; // 大きくなったワニが収まるよう、上に広く取る

    return [
      Positioned(
        left: -unit * 0.6,
        top: -unit * room,
        width: unit * 2.2,
        height: _clipBottom + unit * room,
        child: ClipRect(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: unit * 0.6 + (unit - _crocWidth) / 2 + dx,
                top: top + unit * room,
                width: _crocWidth,
                height: crocH,
                child: Transform(
                  // 穴のふちを支点に大きくする
                  alignment: const Alignment(0, 0.6),
                  transform: Matrix4.identity()
                    ..rotateZ(angle)
                    ..scaleByDouble(scale, scale * squash, 1, 1),
                  child: _Croc(
                    letter: hole.letter,
                    mood: mood,
                    unit: unit,
                    colorIndex: hole.colorIndex,
                    angry: hole.angry,
                    danger: danger,
                    bigSign: true,
                    noSign: noSign,
                    furigana: furigana,
                    typedCount: typedCount,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      if (hole.state == CrocState.hit) ..._hitEffects(t, wani: true),
      if (hole.state == CrocState.escaped) ..._biteEffects(t),
    ];
  }

  List<Widget> _biteEffects(double t) {
    final fade = t < 0.7 ? 1.0 : (1 - t) / 0.3;
    return [
      Positioned(
        left: -unit * 0.6,
        width: unit * 2.2,
        top: -unit * 0.9 - t * unit * 0.2,
        child: Opacity(
          opacity: fade.clamp(0.0, 1.0),
          child: Column(
            children: [
              Text(
                'ガブッ!',
                style: TextStyle(
                  color: AppColors.miss,
                  fontSize: unit * 0.36,
                  fontWeight: FontWeight.w900,
                  shadows: const [Shadow(color: Colors.white, blurRadius: 6)],
                ),
              ),
              Text(
                '-${GameController.bitePenalty}',
                style: TextStyle(
                  color: AppColors.miss,
                  fontSize: unit * 0.22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    ];
  }

  List<Widget> _hitEffects(double t, {bool wani = false}) {
    final swing = (t / 0.2).clamp(0.0, 1.0);
    final fade = (1 - t).clamp(0.0, 1.0);
    return [
      if (t < 0.7)
        Positioned(
          left: unit * 0.18,
          top: unit * 0.05,
          width: unit * 0.8,
          height: unit * 0.62,
          child: Transform.rotate(
            alignment: Alignment.topRight,
            angle: -0.9 * (1 - swing),
            child: const CustomPaint(painter: _HammerPainter()),
          ),
        ),
      for (final (dx, dy) in [(-0.05, 0.25), (0.08, 0.45), (0.95, 0.5)])
        Positioned(
          left: unit * dx - t * unit * 0.1 * (dx < 0.5 ? 1 : -1),
          top: unit * dy - t * unit * 0.2,
          child: Opacity(
            opacity: fade,
            child: Icon(
              Icons.star_rounded,
              color: const Color(0xFFF5C518),
              size: unit * 0.24,
            ),
          ),
        ),
      if (wani)
        Positioned(
          left: -unit * 0.5,
          width: unit * 2.0,
          top: -unit * 0.75,
          child: Opacity(
            opacity: t < 0.75 ? 1.0 : (1 - t) / 0.25,
            child: Center(child: _SpeechBubble(hole.reaction, unit: unit)),
          ),
        ),
      Positioned(
        left: -unit * 0.4,
        width: unit * 1.8,
        top: -unit * 0.15 - t * unit * 0.3,
        child: Opacity(
          opacity: fade,
          child: Text(
            '+${hole.lastPoints}',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.points,
              fontSize: unit * 0.26,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    ];
  }
}

class _SpeechBubble extends StatelessWidget {
  const _SpeechBubble(this.text, {required this.unit});

  final String text;
  final double unit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: unit * 0.12,
        vertical: unit * 0.05,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(unit * 0.2),
        border: Border.all(color: AppColors.crocDark, width: 2),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: unit * 0.17,
          height: 1.1,
          fontWeight: FontWeight.w800,
          color: AppColors.crocDark,
        ),
      ),
    );
  }
}

class _Croc extends StatelessWidget {
  const _Croc({
    required this.letter,
    required this.mood,
    required this.unit,
    this.colorIndex = 0,
    this.angry = false,
    this.danger = 0,
    this.bigSign = false,
    this.noSign = false,
    this.furigana,
    this.typedCount = 0,
  });

  /// 札を持たない (札は穴の上の囲みに出す)。
  final bool noSign;

  final String? furigana;
  final int typedCount;

  final String letter;
  final CrocMood mood;
  final double unit;
  final int colorIndex;
  final bool angry;
  final double danger;

  /// 穴の下にキーの札が無いレベルでは、ワニの札を大きく、指の色にする。
  final bool bigSign;

  @override
  Widget build(BuildContext context) {
    final (fingerBg, fingerBorder) = fingerColors(fingerFor(letter));
    final furigana = this.furigana;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: CrocPainter(
              mood,
              colorIndex: colorIndex,
              angry: angry,
              danger: danger,
            ),
          ),
        ),
        if (noSign)
          const SizedBox.shrink()
        // ひらがなの札 (上にふりがな、打ったところはオレンジ)
        else if (furigana != null)
          Positioned(
            left: unit * 0.1,
            right: unit * 0.1,
            // 穴のふちで切れないよう、英字の札より上に置く
            top: unit * 0.32,
            height: unit * 0.44,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(unit * 0.06),
                border: Border.all(color: AppColors.holeRim, width: 3),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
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
                      fontSize: unit * 0.13,
                      height: 1,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                    ),
                  ),
                  SizedBox(height: unit * 0.02),
                  Text(
                    letter,
                    style: TextStyle(
                      fontSize: unit * 0.24,
                      height: 1,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF333333),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          // ワニが持つキーの札
          Positioned(
            left: unit * (bigSign ? 0.16 : 0.22),
            right: unit * (bigSign ? 0.16 : 0.22),
            top: unit * (bigSign ? 0.52 : 0.58),
            height: unit * (bigSign ? 0.34 : 0.26),
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: bigSign ? fingerBg : Colors.white,
                borderRadius: BorderRadius.circular(unit * 0.06),
                border: Border.all(
                  color: bigSign ? fingerBorder : AppColors.holeRim,
                  width: bigSign ? 3 : 2,
                ),
              ),
              child: Text(
                letter,
                style: TextStyle(
                  fontSize: unit * (bigSign ? 0.26 : 0.18),
                  height: 1,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF333333),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _KeyLabel extends StatelessWidget {
  const _KeyLabel({
    required this.letter,
    required this.active,
    required this.target,
    required this.wrong,
    required this.unit,
  });

  final String letter;
  final bool active;
  final bool target;
  final bool wrong;
  final double unit;

  @override
  Widget build(BuildContext context) {
    final (bg, border) = fingerColors(fingerFor(letter));
    final Color background;
    final Color borderColor;
    final double borderWidth;
    if (wrong) {
      background = const Color(0xFFFFD6D1);
      borderColor = AppColors.miss;
      borderWidth = 4;
    } else if (target) {
      background = const Color(0xFFFFE08A);
      borderColor = AppColors.orangeDark;
      borderWidth = 4;
    } else if (active) {
      background = bg;
      borderColor = border;
      borderWidth = 2;
    } else {
      background = Colors.transparent;
      borderColor = AppColors.dashed;
      borderWidth = 1.5;
    }

    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(unit * 0.08),
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      child: Text(
        letter,
        style: TextStyle(
          fontSize: unit * 0.24,
          height: 1,
          fontWeight: FontWeight.w600,
          color: active ? const Color(0xFF333333) : AppColors.dashed,
        ),
      ),
    );
  }
}

class _HammerPainter extends CustomPainter {
  const _HammerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // 柄 (右上を持って振り下ろす)
    canvas.drawLine(
      Offset(w * 0.32, h * 0.72),
      Offset(w * 0.95, h * 0.02),
      Paint()
        ..color = const Color(0xFF8A5A2B)
        ..strokeWidth = w * 0.07
        ..strokeCap = StrokeCap.round,
    );
    // 頭
    canvas.save();
    canvas.translate(w * 0.3, h * 0.75);
    canvas.rotate(-0.85);
    final head = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: w * 0.3, height: w * 0.5),
      Radius.circular(w * 0.05),
    );
    canvas
      ..drawRRect(head, Paint()..color = const Color(0xFFE8A33D))
      ..drawRRect(
        head,
        Paint()
          ..color = const Color(0xFFB0711C)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.025,
      );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HammerPainter oldDelegate) => false;
}
