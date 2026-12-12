import 'package:flutter/material.dart';

import '../levels.dart';
import '../ranking.dart';
import '../theme.dart';
import '../word_game_controller.dart';
import '../words.dart';
import 'game_screen.dart';
import 'word_game_screen.dart';
import 'word_settings_screen.dart';

/// レベルは全部、最初から選べる (各レベルを個別に確かめやすくするため)。
class StageSelectScreen extends StatefulWidget {
  const StageSelectScreen({
    super.key,
    required this.ranking,
    required this.customWords,
  });

  final Ranking ranking;
  final CustomWords customWords;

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

  Future<void> _playWords(WordStage stage) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WordGameScreen(stage: stage, ranking: widget.ranking),
      ),
    );
    setState(() {});
  }

  Future<void> _editWords() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WordSettingsScreen(customWords: widget.customWords),
      ),
    );
    setState(() {});
  }

  Widget _heading(String text, {Widget? trailing}) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
    child: Row(
      children: [
        Text(
          text,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: AppColors.header,
          ),
        ),
        const Spacer(),
        ?trailing,
      ],
    ),
  );

  Widget _wordCard(WordStage stage, String label, String detail) => _StageCard(
    label: label,
    name: stage.name,
    detail: detail,
    top: widget.ranking.top(stage.id).firstOrNull,
    onTap: () => _playWords(stage),
  );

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
                    label: 'ステージ ${level.id}',
                    name: level.name,
                    detail: level.kana
                        ? 'あ〜ん ${level.keys.length}もじ'
                        : level.keys.length > 10
                        ? 'A〜Z ぜんぶ'
                        : level.keys.split('').join(' '),
                    top: widget.ranking.top(level.id).firstOrNull,
                    onTap: () => _play(level),
                  ),
              ],
            ),
            const SizedBox(height: 24),
          ],
          _heading('3. たんご'),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              _wordCard(
                level3Stage,
                'ステージ ${level3Stage.id}',
                '2〜3もじ ${level3Words.length}ご から',
              ),
            ],
          ),
          const SizedBox(height: 24),
          _heading(
            'ジャンル モード',
            trailing: OutlinedButton.icon(
              onPressed: _editWords,
              icon: const Icon(Icons.edit),
              label: const Text('ことばを ふやす', style: TextStyle(fontSize: 18)),
            ),
          ),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              for (final genre in wordGenres)
                _wordCard(
                  genreStage(genre),
                  'ジャンル',
                  '${genre.words.length}ご から',
                ),
              _wordCard(
                customWordsStage(widget.customWords),
                'ジャンル',
                widget.customWords.words.isEmpty
                    ? 'まだ ないよ。ふやしてね'
                    : '${widget.customWords.words.length}ご から',
              ),
            ],
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _StageCard extends StatelessWidget {
  const _StageCard({
    required this.label,
    required this.name,
    required this.detail,
    required this.top,
    required this.onTap,
  });

  final String label;
  final String name;
  final String detail;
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
                  label,
                  style: const TextStyle(
                    fontSize: 16,
                    color: AppColors.orangeDark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  detail,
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
