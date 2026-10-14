import 'package:flutter/material.dart';

import '../game_controller.dart';
import '../levels.dart';
import '../theme.dart';
import 'croc_painter.dart';

/// 1つのキーに対応する穴と、そこから出るワニ、キーの札。
/// 見た目はすべて [hole] の状態と残り時間から決まるので、毎フレーム作り直す。
class CrocHole extends StatelessWidget {
  const CrocHole({
    super.key,
    required this.letter,
    required this.hole,
    required this.active,
    required this.wrong,
    required this.unit,
  });

  final String letter;
  final Hole hole;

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
                child: _Croc(letter: letter, mood: mood, unit: unit),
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

  List<Widget> _hitEffects(double t) {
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

class _Croc extends StatelessWidget {
  const _Croc({required this.letter, required this.mood, required this.unit});

  final String letter;
  final CrocMood mood;
  final double unit;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(child: CustomPaint(painter: CrocPainter(mood))),
        // ワニが持つキーの札
        Positioned(
          left: unit * 0.22,
          right: unit * 0.22,
          top: unit * 0.58,
          height: unit * 0.26,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(unit * 0.06),
              border: Border.all(color: AppColors.holeRim, width: 2),
            ),
            child: Text(
              letter,
              style: TextStyle(
                fontSize: unit * 0.18,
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
