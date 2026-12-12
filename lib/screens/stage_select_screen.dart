import 'package:flutter/material.dart';

import '../levels.dart';
import '../ranking.dart';
import '../theme.dart';
import 'game_screen.dart';

/// レベルは全部、最初から選べる (各レベルを個別に確かめやすくするため)。
class StageSelectScreen extends StatefulWidget {
  const StageSelectScreen({super.key, required this.ranking});

  final Ranking ranking;

  @override
  State<StageSelectScreen> createState() => _StageSelectScreenState();
}

class _StageSelectScreenState extends State<StageSelectScreen> {
  Future<void> _play(Level level) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(level: level, ranking: widget.ranking),
      ),
    );
    // ランキングの表示を更新する
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.header,
        foregroundColor: Colors.white,
        toolbarHeight: 72,
        title: const Text(
          'ワニワニパニック',
          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          for (final group in levelGroups) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
              child: Text(
                '${group.number}. ${group.name}'
                '${group.levels.isEmpty ? '(じゅんびちゅう)' : ''}',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: group.levels.isEmpty
                      ? AppColors.dashed
                      : AppColors.header,
                ),
              ),
            ),
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final level in group.levels)
                  _StageCard(
                    level: level,
                    top: widget.ranking.top(level.id).firstOrNull,
                    onTap: () => _play(level),
                  ),
              ],
            ),
            const SizedBox(height: 24),
          ],
        ],
      ),
    );
  }
}

class _StageCard extends StatelessWidget {
  const _StageCard({
    required this.level,
    required this.top,
    required this.onTap,
  });

  final Level level;
  final RankEntry? top;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 250,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ステージ ${level.id}',
                  style: const TextStyle(
                    fontSize: 16,
                    color: AppColors.orangeDark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  level.name,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  level.kana
                      ? 'あ〜ん ${level.keys.length}もじ'
                      : level.keys.length > 10
                      ? 'A〜Z ぜんぶ'
                      : level.keys.split('').join(' '),
                  style: const TextStyle(fontSize: 16, color: AppColors.text),
                ),
                const SizedBox(height: 4),
                Text(
                  top == null
                      ? 'まだ あそんでいない'
                      : '1い ${top!.name}  ${formatScore(top!.score)} てん',
                  style: const TextStyle(fontSize: 14, color: AppColors.text),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
