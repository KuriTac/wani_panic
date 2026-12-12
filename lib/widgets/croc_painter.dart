import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';

enum CrocMood { alert, bonked, biting }

/// 穴から顔を出す子。下の方は穴に隠れる前提で、はみ出して描く。
class CrocPainter extends CustomPainter {
  const CrocPainter(
    this.mood, {
    this.colorIndex = 0,
    this.angry = false,
    this.danger = 0,
  });

  final CrocMood mood;

  /// 体の色 ([AppColors.characters] の番号)。
  final int colorIndex;

  /// パニックタイムの怒った顔 (まゆげと怒りマーク)。
  final bool angry;

  /// 噛みつく寸前ほど 1 に近づき、まわりの赤いふちが濃くなる。
  /// 体の色はどの子でも変えず、合図は赤いふちと穴のふちで出す。
  final double danger;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final (body, dark) =
        AppColors.characters[colorIndex % AppColors.characters.length];
    final stroke = Paint()
      ..color = dark
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.035
      ..strokeCap = StrokeCap.round;

    // 頭
    final head = RRect.fromLTRBR(
      w * 0.12,
      h * 0.24,
      w * 0.88,
      h * 1.3,
      Radius.circular(w * 0.32),
    );
    if (danger > 0) {
      canvas.drawRRect(
        head.inflate(w * 0.06),
        Paint()
          ..color = AppColors.miss.withValues(alpha: 0.35 + 0.55 * danger)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.06,
      );
    }
    canvas
      ..drawRRect(head, Paint()..color = body)
      ..drawRRect(head, stroke);

    // 目
    for (final x in [0.32, 0.68]) {
      final center = Offset(w * x, h * 0.22);
      if (mood == CrocMood.bonked) {
        // 叩かれて > < の目
        final dir = x < 0.5 ? 1 : -1;
        final eye = Path()
          ..moveTo(center.dx - dir * w * 0.08, center.dy - w * 0.07)
          ..lineTo(center.dx + dir * w * 0.06, center.dy)
          ..lineTo(center.dx - dir * w * 0.08, center.dy + w * 0.07);
        canvas.drawPath(eye, stroke);
      } else {
        canvas
          ..drawCircle(center, w * 0.15, Paint()..color = Colors.white)
          ..drawCircle(center, w * 0.15, stroke)
          ..drawCircle(
            center + Offset(0, w * 0.02),
            w * 0.065,
            Paint()..color = const Color(0xFF1C1C1C),
          );
      }
    }

    // 怒ったまゆげ
    if (angry && mood != CrocMood.bonked) {
      for (final x in [0.32, 0.68]) {
        final dir = x < 0.5 ? 1 : -1;
        canvas.drawLine(
          Offset(w * x - dir * w * 0.14, h * 0.02),
          Offset(w * x + dir * w * 0.1, h * 0.1),
          Paint()
            ..color = dark
            ..strokeWidth = w * 0.06
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    // 怒りマーク (右上)
    if (angry && mood != CrocMood.bonked) {
      final c = Offset(w * 0.98, -h * 0.02);
      final r = w * 0.09;
      final mark = Paint()
        ..color = AppColors.miss
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.035
        ..strokeCap = StrokeCap.round;
      // 上下左右に、外向きにへこんだ弧を4つ並べる (💢 のかたち)
      for (var i = 0; i < 4; i++) {
        final a = i * pi / 2;
        final center = c + Offset(cos(a), sin(a)) * r * 1.75;
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: r),
          a + pi - pi / 5,
          pi * 2 / 5,
          false,
          mark,
        );
      }
    }

    // 口
    final mouthPaint = Paint()..color = AppColors.mouth;
    if (mood == CrocMood.bonked) {
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(w * 0.5, h * 0.56),
          width: w * 0.3,
          height: h * 0.12,
        ),
        pi,
        pi,
        false,
        stroke,
      );
    } else {
      final biting = mood == CrocMood.biting;
      final mouth = Rect.fromCenter(
        center: Offset(w * 0.5, h * (biting ? 0.56 : 0.5)),
        width: w * (biting ? 0.62 : 0.5),
        height: h * (biting ? 0.34 : 0.2),
      );
      canvas.drawOval(mouth, mouthPaint);
      // 歯
      final teeth = Paint()..color = Colors.white;
      for (final fx in [0.25, 0.5, 0.75]) {
        final x = mouth.left + mouth.width * fx;
        final top = mouth.top + mouth.height * (fx == 0.5 ? 0.0 : 0.08);
        canvas.drawPath(
          Path()
            ..moveTo(x - w * 0.045, top)
            ..lineTo(x + w * 0.045, top)
            ..lineTo(x, top + mouth.height * 0.32)
            ..close(),
          teeth,
        );
      }
    }

    // びっくりマーク (顔を出したばかりのとき)
    if (mood == CrocMood.alert && !angry && danger == 0) {
      final marks = Paint()
        ..color = dark
        ..strokeWidth = w * 0.03
        ..strokeCap = StrokeCap.round;
      canvas
        ..drawLine(
          Offset(w * 0.5, -h * 0.12),
          Offset(w * 0.5, -h * 0.01),
          marks,
        )
        ..drawLine(Offset(w * 0.3, -h * 0.08), Offset(w * 0.36, h * 0.0), marks)
        ..drawLine(
          Offset(w * 0.7, -h * 0.08),
          Offset(w * 0.64, h * 0.0),
          marks,
        );
    }
  }

  @override
  bool shouldRepaint(CrocPainter oldDelegate) =>
      oldDelegate.mood != mood ||
      oldDelegate.colorIndex != colorIndex ||
      oldDelegate.angry != angry ||
      oldDelegate.danger != danger;
}

/// 穴。使わない穴は点線だけで描く。
class HolePainter extends CustomPainter {
  const HolePainter({required this.active, this.danger = 0});

  final bool active;

  /// ワニが迫ってくるほど 1 に近づき、穴のふちが赤くなる。
  final double danger;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (active) {
      final rim = danger > 0.5
          ? Color.lerp(AppColors.holeRim, AppColors.miss, (danger - 0.5) * 2)!
          : AppColors.holeRim;
      canvas
        ..drawOval(rect, Paint()..color = rim)
        ..drawOval(
          Rect.fromLTRB(
            size.width * 0.06,
            size.height * 0.08,
            size.width * 0.94,
            size.height * 0.62,
          ),
          Paint()..color = AppColors.holeInside,
        );
      return;
    }

    final paint = Paint()
      ..color = AppColors.dashed
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    final path = Path()..addOval(rect.deflate(1.5));
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 14) {
        canvas.drawPath(metric.extractPath(d, d + 8), paint);
      }
    }
  }

  @override
  bool shouldRepaint(HolePainter oldDelegate) =>
      oldDelegate.active != active || oldDelegate.danger != danger;
}
