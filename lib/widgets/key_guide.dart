import 'package:flutter/material.dart';

import '../levels.dart';
import '../theme.dart';

/// 補助キーボード (JIS配列の英字部分)。次に押すキーを光らせ、
/// 間違えたキーは赤くする。キーは指ごとの色。
class KeyGuide extends StatelessWidget {
  const KeyGuide({
    super.key,
    required this.next,
    required this.typed,
    this.wrong,
  });

  final Set<String> next;
  final String typed;
  final String? wrong;

  static const _key = 40.0;
  static const _gap = 4.0;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var r = 0; r < keyRows.length; r++)
          Padding(
            padding: EdgeInsets.only(
              left: rowOffsets[r] * (_key + _gap),
              bottom: _gap,
            ),
            child: Row(
              children: [
                for (final k in keyRows[r].split('')) _cap(k),
                if (r == 0 && typed.isNotEmpty) ...[
                  const SizedBox(width: 12),
                  Text(
                    typed,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.orangeDark,
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _cap(String k) {
    final (bg, border) = fingerColors(fingerFor(k));
    final lit = next.contains(k);
    final bad = wrong == k;
    return Container(
      width: _key,
      height: _key - 4,
      margin: const EdgeInsets.only(right: _gap),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bad
            ? const Color(0xFFFFD6D1)
            : lit
            ? const Color(0xFFFFE08A)
            : bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: bad
              ? AppColors.miss
              : lit
              ? AppColors.orangeDark
              : border,
          width: lit || bad ? 3 : 1.5,
        ),
        boxShadow: lit
            ? const [BoxShadow(color: Color(0xAAFFB020), blurRadius: 10)]
            : null,
      ),
      child: Text(
        k,
        style: TextStyle(
          fontSize: 18,
          height: 1,
          fontWeight: lit ? FontWeight.w800 : FontWeight.w600,
          color: const Color(0xFF333333),
        ),
      ),
    );
  }
}
