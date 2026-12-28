import 'dart:math';

import 'package:flutter/material.dart';

import '../game_controller.dart';
import '../levels.dart' show fingerFor, keyRows, rowOffsets;
import '../theme.dart';
import 'croc_painter.dart' show CrocMood;

/// トンネルの壁の色。
const _wall = Color(0xFF9C6B3C);
const _wallDark = Color(0xFF6E4524);
const _post = Color(0xFFD9B56E);
const _postDark = Color(0xFF9C7A35);
const _tunnel = Color(0xFF1E140C);
const _floor = Color(0xFFCFE3A0);

/// [TunnelField] のうち、どこを描くか。段を重ねるとき ([TunnelKeyboard]) に、
/// 上の段のワニが下の段の壁に隠れないよう、壁とワニを分けて描く。
enum TunnelLayer { all, scene, crocs }

/// 壁に並んだトンネルから、ワニがこちらに向かって前へ迫ってくる畑。
/// 上の大きな囲みは [GameScreen] 側で出すので、ここでは壁と床とワニだけを描く。
///
/// [top] から下が畑で、壁は [top] から [wallBottom] まで、その下が床。
class TunnelField extends StatelessWidget {
  const TunnelField({
    super.key,
    required this.game,
    required this.holeIds,
    required this.size,
    required this.top,
    this.keyPlates = false,
    this.margin,
    this.layer = TunnelLayer.all,
    this.compact = false,
  });

  /// 段が低いとき ([TunnelKeyboard])。キーの札が読めるように、壁と札の割合を大きくする。
  final bool compact;

  /// 左右の余白。null なら幅に合わせる。
  final double? margin;

  final TunnelLayer layer;

  /// トンネルの上に、キーの札を出すか (穴 = キーのレベル)。
  /// 穴の名前 ([holeIds]) がそのままキーになる。
  final bool keyPlates;

  final GameController game;
  final List<String> holeIds;
  final Size size;
  final double top;

  @override
  Widget build(BuildContext context) {
    final n = holeIds.length;
    final h = size.height - top;
    final margin = this.margin ?? size.width * 0.04;
    final scene = layer != TunnelLayer.crocs;
    final laneW = (size.width - margin * 2) / n;
    final wallBottom = top + h * (compact ? 0.6 : 0.48);
    final plateH = h * (compact ? 0.25 : 0.15);
    final tunnelW = laneW * 0.72;
    final tunnelTop = top + (keyPlates ? plateH + h * 0.05 : h * 0.08);
    final tunnelH = wallBottom - tunnelTop;
    // ワニの大きさ (迫りきったときの1倍)。床に収まるよう高さでも決める
    final crocW = min(laneW * 0.85, h * (compact ? 0.5 : 0.55));
    final focus = game.focus;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // 床
        if (scene)
          Positioned(
            left: 0,
            right: 0,
            top: wallBottom,
            bottom: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: _floor.withValues(alpha: 0.6),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(28),
                ),
              ),
            ),
          ),
        // 壁
        if (scene)
          Positioned(
            left: margin * 0.5,
            right: margin * 0.5,
            top: top,
            height: wallBottom - top,
            child: const CustomPaint(painter: _WallPainter()),
          ),
        if (scene)
          for (var i = 0; i < n; i++) ...[
            // トンネルの口
            Positioned(
              left: margin + laneW * i + (laneW - tunnelW) / 2,
              top: tunnelTop,
              width: tunnelW,
              height: tunnelH,
              child: CustomPaint(
                painter: _TunnelPainter(
                  focused: focus == game.holes[holeIds[i]],
                  danger: game.holes[holeIds[i]]!.approach,
                ),
              ),
            ),
            // 仕切りの柱
            if (i > 0)
              Positioned(
                left: margin + laneW * i - laneW * 0.07,
                width: laneW * 0.14,
                top: top - h * 0.03,
                height: wallBottom - top + h * 0.06,
                child: const CustomPaint(painter: _PostPainter()),
              ),
          ],
        // キーの札 (トンネルの上)
        if (scene && keyPlates)
          for (var i = 0; i < n; i++)
            Positioned(
              left: margin + laneW * i + laneW * 0.22,
              width: laneW * 0.56,
              top: top + h * 0.025,
              height: plateH,
              child: _KeyPlate(
                letter: holeIds[i],
                target: game.holes[holeIds[i]]!.state == CrocState.up,
                wrong: game.wrongKey == holeIds[i],
                height: plateH,
              ),
            ),
        // 囲みに出ているワニのトンネルの上の ▼
        for (var i = 0; i < n; i++)
          if (scene && focus == game.holes[holeIds[i]])
            Positioned(
              left: margin + laneW * i,
              width: laneW,
              top: top - h * 0.1,
              child: Text(
                '▼',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: h * 0.08,
                  height: 1,
                  color: AppColors.orangeDark,
                ),
              ),
            ),
        // ワニ (前にいるワニほど上に重ねる)
        if (layer != TunnelLayer.scene)
          for (final i in _byApproach(n))
            ..._croc(
              game.holes[holeIds[i]]!,
              i,
              centerX: margin + laneW * i + laneW / 2,
              startY: tunnelTop + tunnelH * 0.62,
              endY:
                  wallBottom +
                  (size.height - wallBottom) * (compact ? 0.25 : 0.36),
              crocW: crocW,
            ),
      ],
    );
  }

  List<int> _byApproach(int n) {
    double z(int i) {
      final hole = game.holes[holeIds[i]]!;
      return switch (hole.state) {
        CrocState.hidden => -1,
        CrocState.escaped => 2,
        _ => hole.approach,
      };
    }

    return List.generate(n, (i) => i)..sort((a, b) => z(a).compareTo(z(b)));
  }

  /// [hole] のワニ。トンネルの奥 ([startY]) で小さく出て、迫るほど大きく、
  /// 手前 ([endY]) に出てくる。
  List<Widget> _croc(
    Hole hole,
    int lane, {
    required double centerX,
    required double startY,
    required double endY,
    required double crocW,
  }) {
    if (hole.state == CrocState.hidden) return [];
    const riseMs = 160.0;
    var forward = 0.0; // 0 でトンネルの奥、1 で手前
    var mood = CrocMood.alert;
    var open = 0.55;
    var dx = 0.0;
    var angle = 0.0;
    var opacity = 1.0;
    var danger = 0.0;
    var t = 0.0;

    switch (hole.state) {
      case CrocState.up:
        final a = hole.approach;
        final rise = ((hole.upMs - hole.remainingMs) / riseMs).clamp(0.0, 1.0);
        forward = a;
        opacity = rise;
        danger = ((a - 0.5) / 0.5).clamp(0.0, 1.0);
        // 迫るほど口が大きく開き、パクパクする
        open = 0.45 + 0.4 * a + 0.12 * sin(hole.remainingMs / 90) * a;
        if (a > 0.7) {
          dx = sin(hole.remainingMs / 18) * crocW * 0.04 * (a - 0.7) / 0.3;
        }
        if (a > 0.75) mood = CrocMood.biting;
      case CrocState.hit:
        t = 1 - hole.remainingMs / GameController.reactShowMs;
        mood = CrocMood.bonked;
        open = 0;
        angle = sin(t * pi * 5) * 0.2 * (1 - t);
        // 叩かれたら、ぐらぐらしてからトンネルへ戻っていく
        final from = 1 - hole.remainingMs / hole.upMs;
        forward = t < 0.4 ? from : from * (1 - (t - 0.4) / 0.6);
        opacity = t < 0.7 ? 1 : (1 - t) / 0.3;
        forward = forward.clamp(0.0, 1.0);
      case CrocState.escaped:
        t = 1 - hole.remainingMs / GameController.biteShowMs;
        mood = CrocMood.biting;
        danger = 1;
        // ガブッと飛びかかって口を閉じ、トンネルへ戻る
        forward = 1 + 0.35 * sin((t / 0.3).clamp(0.0, 1.0) * pi / 2);
        open = t < 0.2 ? 1.0 : 0.0;
        if (t > 0.7) {
          forward *= 1 - (t - 0.7) / 0.3;
          opacity = (1 - t) / 0.3;
        }
      case CrocState.hidden:
        break;
    }

    final scale = 0.42 + 0.78 * forward;
    final w = crocW * scale;
    final hgt = w * 1.3;
    final cy = startY + (endY - startY) * forward.clamp(0.0, 1.35);

    return [
      Positioned(
        left: centerX - w / 2 + dx,
        top: cy - hgt / 2,
        width: w,
        height: hgt,
        child: Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: Transform.rotate(
            angle: angle,
            child: CustomPaint(
              painter: FrontCrocPainter(
                mood: mood,
                open: open.clamp(0.0, 1.0),
                angry: hole.angry,
                danger: danger,
                variant: lane,
              ),
            ),
          ),
        ),
      ),
      if (hole.state == CrocState.hit)
        ..._hitEffects(hole, t, centerX, cy - hgt / 2, w),
      if (hole.state == CrocState.escaped)
        Positioned(
          left: centerX - crocW,
          width: crocW * 2,
          top: cy - hgt / 2 - crocW * 0.45,
          child: Opacity(
            opacity: (t < 0.7 ? 1.0 : (1 - t) / 0.3).clamp(0.0, 1.0),
            child: Text(
              'ガブッ! -${GameController.bitePenalty}',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.miss,
                fontSize: crocW * 0.26,
                fontWeight: FontWeight.w900,
                shadows: const [Shadow(color: Colors.white, blurRadius: 6)],
              ),
            ),
          ),
        ),
    ];
  }

  List<Widget> _hitEffects(
    Hole hole,
    double t,
    double centerX,
    double top,
    double w,
  ) {
    final fade = (1 - t).clamp(0.0, 1.0);
    return [
      for (final (fx, fy) in [(-0.55, 0.1), (0.45, 0.0), (0.5, 0.45)])
        Positioned(
          left: centerX + w * fx - t * w * 0.1 * (fx < 0 ? 1 : -1),
          top: top + w * fy - t * w * 0.2,
          child: Opacity(
            opacity: fade,
            child: Icon(
              Icons.star_rounded,
              color: const Color(0xFFF5C518),
              size: w * 0.24,
            ),
          ),
        ),
      Positioned(
        left: centerX - w,
        width: w * 2,
        top: top - w * 0.42 - t * w * 0.2,
        child: Opacity(
          opacity: fade,
          child: Column(
            children: [
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: w * 0.1,
                  vertical: w * 0.03,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(w * 0.2),
                  border: Border.all(color: AppColors.crocDark, width: 2),
                ),
                child: Text(
                  hole.reaction,
                  style: TextStyle(
                    fontSize: w * 0.15,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                    color: AppColors.crocDark,
                  ),
                ),
              ),
              Text(
                '+${hole.lastPoints}',
                style: TextStyle(
                  color: AppColors.points,
                  fontSize: w * 0.2,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    ];
  }
}

/// キーボードと同じ並びのトンネル。段ごとに壁があり、JIS 配列と同じように横にずれる。
/// 穴の場所がそのままキーの場所になる。
class TunnelKeyboard extends StatelessWidget {
  const TunnelKeyboard({
    super.key,
    required this.game,
    required this.rows,
    required this.size,
  });

  final GameController game;

  /// 出す段 ([keyRows] のインデックス)。
  final List<int> rows;
  final Size size;

  @override
  Widget build(BuildContext context) {
    const side = 14.0; // 壁の左右の余白
    const edge = 8.0; // 畑の左右の余白
    final columns = rows
        .map((r) => keyRows[r].length + rowOffsets[r])
        .reduce(max);
    final laneW = (size.width - (side + edge) * 2) / columns;
    final rowH = size.height / rows.length;

    Widget row(int i, TunnelLayer layer) {
      final letters = keyRows[rows[i]].split('');
      final width = letters.length * laneW + side * 2;
      return Positioned(
        left: edge + rowOffsets[rows[i]] * laneW,
        top: rowH * i,
        width: width,
        height: rowH,
        child: TunnelField(
          game: game,
          holeIds: letters,
          size: Size(width, rowH),
          top: rowH * 0.05,
          margin: side,
          keyPlates: true,
          layer: layer,
          compact: true,
        ),
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final layer in [TunnelLayer.scene, TunnelLayer.crocs])
          for (var i = 0; i < rows.length; i++) row(i, layer),
      ],
    );
  }
}

class _WallPainter extends CustomPainter {
  const _WallPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndCorners(
      Offset.zero & size,
      topLeft: const Radius.circular(18),
      topRight: const Radius.circular(18),
    );
    canvas.drawRRect(r, Paint()..color = _wall);
    // 板の継ぎ目
    final line = Paint()
      ..color = _wallDark.withValues(alpha: 0.35)
      ..strokeWidth = 2;
    for (var y = size.height * 0.25; y < size.height; y += size.height * 0.25) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    // 下のふち (床との境目)
    canvas.drawRect(
      Rect.fromLTWH(0, size.height - 6, size.width, 6),
      Paint()..color = _wallDark,
    );
  }

  @override
  bool shouldRepaint(_WallPainter oldDelegate) => false;
}

class _PostPainter extends CustomPainter {
  const _PostPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.width * 0.3),
    );
    canvas
      ..drawRRect(r, Paint()..color = _post)
      ..drawRRect(
        r,
        Paint()
          ..color = _postDark
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    // 柱の頭の丸い飾り
    canvas..drawCircle(
      Offset(size.width / 2, size.width * 0.5),
      size.width * 0.32,
      Paint()..color = _postDark.withValues(alpha: 0.5),
    );
  }

  @override
  bool shouldRepaint(_PostPainter oldDelegate) => false;
}

/// トンネルの口。上が丸いアーチで、奥は暗い。
/// 囲みに出ているワニのトンネルはふちがオレンジ、迫ってくると赤くなる。
class _TunnelPainter extends CustomPainter {
  const _TunnelPainter({required this.focused, required this.danger});

  final bool focused;
  final double danger;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final arch = Path()
      ..moveTo(0, h)
      ..lineTo(0, w * 0.5)
      ..arcToPoint(Offset(w, w * 0.5), radius: Radius.circular(w * 0.5))
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(arch, Paint()..color = _tunnel);
    // 奥ほど暗い、内側の輪
    canvas.drawPath(
      arch.shift(Offset.zero),
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, 0.2),
          radius: 0.8,
          colors: [Colors.black, _tunnel, const Color(0xFF3A2614)],
          stops: const [0, 0.6, 1],
        ).createShader(Offset.zero & size),
    );
    final hot = ((danger - 0.5) / 0.5).clamp(0.0, 1.0);
    final rim = focused
        ? Color.lerp(AppColors.orange, AppColors.miss, hot)!
        : Color.lerp(_wallDark, AppColors.miss, hot)!;
    canvas.drawPath(
      arch,
      Paint()
        ..color = rim
        ..style = PaintingStyle.stroke
        ..strokeWidth = focused ? 6 : 4,
    );
  }

  @override
  bool shouldRepaint(_TunnelPainter oldDelegate) =>
      oldDelegate.focused != focused || oldDelegate.danger != danger;
}

/// 正面を向いたワニ。頭のてっぺんに目が2つ、こちらへ伸びた長い口先、
/// 開いた口から歯と赤い口の中が見える。
/// みんな同じ緑で、こちらをまっすぐ見る。[variant] (トンネルの番号) で、まぶたを少しずつ変える。
class FrontCrocPainter extends CustomPainter {
  const FrontCrocPainter({
    required this.mood,
    required this.open,
    this.angry = false,
    this.danger = 0,
    this.variant = 0,
    this.toothCount = 6,
  });

  final CrocMood mood;

  /// 口の開き。0 で閉じる、1 で大きく開く。
  final double open;
  final bool angry;
  final double danger;
  final int variant;

  /// 上と下、それぞれの歯の数。
  final int toothCount;

  static const _body = Color(0xFF5FAE3E);
  static const _bodyLight = Color(0xFF8ACF5E);
  static const _dark = Color(0xFF2B5E1A);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final outline = Paint()
      ..color = Color.lerp(_dark, AppColors.miss, danger)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.03
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final body = Paint()..color = _body;

    // 口の開きに合わせた上あご・下あごの位置
    final jawTop = h * 0.6; // 上あごの下のふち
    final gap = h * 0.24 * open; // 口の中の高さ
    final lowerTop = jawTop + gap;

    // 下あご (手前に伸びる口先の下側)
    final lower = Path()
      ..moveTo(w * 0.1, lowerTop)
      ..lineTo(w * 0.9, lowerTop)
      ..quadraticBezierTo(
        w * 0.94,
        lowerTop + h * 0.15,
        w * 0.72,
        lowerTop + h * 0.19,
      )
      ..lineTo(w * 0.28, lowerTop + h * 0.19)
      ..quadraticBezierTo(w * 0.06, lowerTop + h * 0.15, w * 0.1, lowerTop)
      ..close();

    // 口の中
    if (gap > 0.5) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          w * 0.12,
          jawTop - h * 0.04,
          w * 0.88,
          lowerTop + h * 0.04,
          Radius.circular(w * 0.08),
        ),
        Paint()..color = const Color(0xFFC0303A),
      );
      // 奥の暗いところと舌
      canvas
        ..drawOval(
          Rect.fromLTRB(w * 0.3, jawTop, w * 0.7, jawTop + gap * 0.7),
          Paint()..color = AppColors.mouth,
        )
        ..drawOval(
          Rect.fromLTRB(
            w * 0.34,
            lowerTop - gap * 0.45,
            w * 0.66,
            lowerTop + h * 0.02,
          ),
          Paint()..color = const Color(0xFFE86A7A),
        );
    }

    canvas
      ..drawPath(lower, body)
      ..drawPath(lower, outline);
    // 下の歯 (上向き)
    if (gap > 0.5) _teeth(canvas, w, lowerTop, up: true, size: gap);

    // 頭と上あご (奥が細く、手前ほど広い)
    final upper = Path()
      ..moveTo(w * 0.24, h * 0.2)
      ..quadraticBezierTo(w * 0.5, h * 0.1, w * 0.76, h * 0.2)
      ..lineTo(w * 0.9, jawTop - h * 0.06)
      ..quadraticBezierTo(w * 0.92, jawTop, w * 0.84, jawTop)
      ..lineTo(w * 0.16, jawTop)
      ..quadraticBezierTo(w * 0.08, jawTop, w * 0.1, jawTop - h * 0.06)
      ..close();
    canvas
      ..drawPath(upper, body)
      ..drawPath(
        Path()
          ..moveTo(w * 0.36, h * 0.2)
          ..quadraticBezierTo(w * 0.5, h * 0.16, w * 0.64, h * 0.2)
          ..lineTo(w * 0.7, jawTop - h * 0.1)
          ..lineTo(w * 0.3, jawTop - h * 0.1)
          ..close(),
        Paint()..color = _bodyLight.withValues(alpha: 0.5),
      )
      ..drawPath(upper, outline);
    // うろこのでこぼこ
    for (final (fx, fy) in [(0.4, 0.3), (0.6, 0.3), (0.5, 0.38)]) {
      canvas.drawCircle(
        Offset(w * fx, h * fy),
        w * 0.025,
        Paint()..color = _dark.withValues(alpha: 0.35),
      );
    }
    // 鼻の穴 (口先の手前)
    for (final fx in [0.4, 0.6]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w * fx, jawTop - h * 0.1),
          width: w * 0.07,
          height: w * 0.04,
        ),
        Paint()..color = _dark,
      );
    }
    // 上の歯 (下向き)
    if (gap > 0.5) {
      _teeth(canvas, w, jawTop, up: false, size: gap);
    } else {
      // 口を閉じたときは、左右の牙が2本だけ下あごにかかって見える
      canvas.drawLine(
        Offset(w * 0.14, jawTop),
        Offset(w * 0.86, jawTop),
        outline,
      );
      final edge = Paint()
        ..color = const Color(0xFFBDB6A6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      for (final fx in [0.22, 0.78]) {
        final fang = _toothPath(w * fx, jawTop, 1, w * 0.05, h * 0.07);
        canvas
          ..drawPath(fang, Paint()..color = Colors.white)
          ..drawPath(fang, edge);
      }
    }

    // 頭のてっぺんの目
    _eyes(canvas, w, h, outline);
  }

  /// 歯の形 (中まで白く塗る)。[y] が根元、[dir] の向きに [len] 伸びる。
  /// ふくらんだ両わきから、先を丸くした三角 (とがった三角としずく形の間)。
  Path _toothPath(double x, double y, double dir, double half, double len) {
    final tipY = y + dir * len;
    return Path()
      ..moveTo(x - half, y)
      ..cubicTo(x - half, y + dir * len * 0.6, x - half * 0.4, tipY, x, tipY)
      ..cubicTo(
        x + half * 0.4,
        tipY,
        x + half,
        y + dir * len * 0.6,
        x + half,
        y,
      )
      ..close();
  }

  void _teeth(
    Canvas canvas,
    double w,
    double y, {
    required bool up,
    required double size,
  }) {
    final paint = Paint()..color = Colors.white;
    final edge = Paint()
      ..color = const Color(0xFFBDB6A6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    // 口のはばいっぱいに、すきまなく並べる
    final count = toothCount;
    final half = w * 0.76 / count / 2;
    final len = max(min(size * 0.38, half * 2.0), half * 1.4);
    for (var i = 0; i < count; i++) {
      final x = w * 0.12 + half * (2 * i + 1);
      final dir = up ? -1 : 1;
      final tooth = _toothPath(x, y, dir.toDouble(), half, len);
      canvas
        ..drawPath(tooth, paint)
        ..drawPath(tooth, edge);
    }
  }

  void _eyes(Canvas canvas, double w, double h, Paint outline) {
    // 黒目はみんな正面 (こちら) を見る。表情のちがいは、まぶたで出す
    final lid = [0.0, 0.25, 0.4, 0.15, 0.3][variant % 5];

    for (final x in [0.33, 0.67]) {
      final c = Offset(w * x, h * 0.13);
      final r = w * 0.13;
      // 目の出っぱり
      canvas
        ..drawCircle(c, r, Paint()..color = _body)
        ..drawCircle(c, r, outline);
      if (mood == CrocMood.bonked) {
        final dir = x < 0.5 ? 1 : -1;
        canvas.drawPath(
          Path()
            ..moveTo(c.dx - dir * r * 0.5, c.dy - r * 0.45)
            ..lineTo(c.dx + dir * r * 0.4, c.dy)
            ..lineTo(c.dx - dir * r * 0.5, c.dy + r * 0.45),
          outline,
        );
        continue;
      }
      final eye = Rect.fromCircle(center: c, radius: r * 0.72);
      canvas.drawOval(eye, Paint()..color = Colors.white);
      canvas.drawOval(
        Rect.fromCenter(center: c, width: r * 0.42, height: r * 0.78),
        Paint()..color = const Color(0xFF1C1C1C),
      );
      // まぶた (噛みつきそうなときや怒ったときは、きつい目)
      final lidAmount = mood == CrocMood.biting || angry ? max(lid, 0.45) : lid;
      if (lidAmount > 0) {
        final dir = x < 0.5 ? 1 : -1;
        final tilt = angry || mood == CrocMood.biting ? r * 0.35 : 0;
        final p = Path()
          ..moveTo(c.dx - r, c.dy - r)
          ..lineTo(c.dx + r, c.dy - r)
          ..lineTo(c.dx + r, c.dy - r + r * 2 * lidAmount * 0.6 + dir * tilt)
          ..lineTo(c.dx - r, c.dy - r + r * 2 * lidAmount * 0.6 - dir * tilt)
          ..close();
        canvas.save();
        canvas.clipPath(Path()..addOval(eye.inflate(1)));
        canvas.drawPath(p, Paint()..color = _body);
        canvas.restore();
        canvas.drawOval(eye, outline..strokeWidth = w * 0.02);
        outline.strokeWidth = w * 0.03;
      }
    }

    // 怒りマーク
    if (angry && mood != CrocMood.bonked) {
      final c = Offset(w * 0.95, h * 0.02);
      final r = w * 0.07;
      final mark = Paint()
        ..color = AppColors.miss
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.03
        ..strokeCap = StrokeCap.round;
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
  }

  @override
  bool shouldRepaint(FrontCrocPainter oldDelegate) =>
      oldDelegate.mood != mood ||
      oldDelegate.open != open ||
      oldDelegate.angry != angry ||
      oldDelegate.danger != danger ||
      oldDelegate.variant != variant ||
      oldDelegate.toothCount != toothCount;
}

/// トンネルの上のキーの札。指ごとの色で、ワニがいるときは黄色く光る。
class _KeyPlate extends StatelessWidget {
  const _KeyPlate({
    required this.letter,
    required this.target,
    required this.wrong,
    required this.height,
  });

  final String letter;
  final bool target;
  final bool wrong;
  final double height;

  @override
  Widget build(BuildContext context) {
    final (bg, border) = fingerColors(fingerFor(letter));
    final (Color fill, Color edge, double width) = wrong
        ? (const Color(0xFFFFD6D1), AppColors.miss, 4.0)
        : target
        ? (const Color(0xFFFFE08A), AppColors.orangeDark, 4.0)
        : (bg, border, 2.0);
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(height * 0.18),
        border: Border.all(color: edge, width: width),
      ),
      child: Text(
        letter,
        style: TextStyle(
          fontSize: height * (height < 50 ? 0.75 : 0.6),
          height: 1,
          fontWeight: FontWeight.w800,
          color: AppColors.text,
        ),
      ),
    );
  }
}
