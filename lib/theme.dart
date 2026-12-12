import 'package:flutter/material.dart';

import 'levels.dart';

/// 要件ドラフトのモックに合わせた色。
abstract final class AppColors {
  static const header = Color(0xFF2E5C2A);
  static const headerSub = Color(0xFFB9DB8E);
  static const background = Color(0xFFD2E8A9);
  static const field = Color(0xFFB8DA8B);
  static const orange = Color(0xFFF08A24);
  static const orangeDark = Color(0xFFD9480F);
  static const track = Color(0xFFEAF3D6);
  static const text = Color(0xFF4A4A2E);
  static const holeRim = Color(0xFF8C6A3F);
  static const holeInside = Color(0xFF2B1D12);
  static const dashed = Color(0xFF8FAF73);
  static const hintBg = Color(0xFFFFF5D6);
  static const hintBorder = Color(0xFFEBD580);
  static const croc = Color(0xFF6CBF45);
  static const crocDark = Color(0xFF2F6B1F);

  /// 穴から出てくる子の体の色 (体, ふち)。出るたびにランダムで選ぶ。
  /// 赤とオレンジは「かみつく前」の合図とまぎれるので使わない。
  static const characters = [
    (croc, crocDark), // みどり
    (Color(0xFF5DB8EC), Color(0xFF1D5E8C)), // みずいろ
    (Color(0xFFF5CF4E), Color(0xFF8A6A10)), // きいろ
    (Color(0xFFF49BC1), Color(0xFF93305F)), // ピンク
    (Color(0xFFAE8BE6), Color(0xFF4F2F8E)), // むらさき
    (Color(0xFFF3F1EA), Color(0xFF6B6658)), // しろ
  ];
  static const mouth = Color(0xFF7A1E2C);
  static const points = Color(0xFFE0531B);
  static const miss = Color(0xFFD93025);
  static const angry = Color(0xFFE0533A);
  static const panic = Color(0xFFC62828);
}

/// 出てくる子の色の数 ([AppColors.characters] の長さ)。
const characterColorCount = 6;

/// 指ごとのキーの色 (背景, 枠)。
(Color, Color) fingerColors(Finger finger) => switch (finger) {
  Finger.leftPinky ||
  Finger.rightPinky => (const Color(0xFFF9D5E5), const Color(0xFFD9719C)),
  Finger.leftRing ||
  Finger.rightRing => (const Color(0xFFFDE0C2), const Color(0xFFE59A45)),
  Finger.leftMiddle ||
  Finger.rightMiddle => (const Color(0xFFDCEFCB), const Color(0xFF6DAE4A)),
  Finger.leftIndex => (const Color(0xFFFFF0B3), const Color(0xFFD9AE1F)),
  Finger.rightIndex => (const Color(0xFFD6E8FA), const Color(0xFF4A90D9)),
};

/// 3桁ごとにカンマを入れる (1240 → 1,240)。
String formatScore(int value) {
  final s = value.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buffer.write(',');
    buffer.write(s[i]);
  }
  return buffer.toString();
}
