import 'package:flutter/material.dart';

import '../ranking.dart';
import '../theme.dart';

/// ステージの上に重ねる白い札 (はじまる前、おしまい)。
class GamePanel extends StatelessWidget {
  const GamePanel({super.key, required this.children, this.width = 640});

  final List<Widget> children;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.field.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(28),
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(16),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Container(
          width: width,
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.holeRim, width: 3),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: children),
        ),
      ),
    );
  }
}

/// おしまいの札。点数とランキング (ランクインしたら名前の入力)。
class ResultPanel extends StatelessWidget {
  const ResultPanel({
    super.key,
    required this.score,
    required this.maxScore,
    required this.stats,
    required this.ranking,
    required this.pendingRank,
    required this.registeredRank,
    required this.nameController,
    required this.onRegister,
    required this.onRetry,
    required this.onBack,
  });

  final int score;
  final int maxScore;

  /// 点数の下に出す、叩いた数やミスの数。
  final String stats;
  final List<RankEntry> ranking;
  final int? pendingRank;
  final int? registeredRank;
  final TextEditingController nameController;
  final VoidCallback onRegister;
  final VoidCallback onRetry;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return GamePanel(
      width: 1000,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _score()),
              const VerticalDivider(width: 48, color: AppColors.track),
              Expanded(
                child: pendingRank != null ? _nameEntry() : _rankingList(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _score() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text(
          'おしまい!',
          style: TextStyle(fontSize: 40, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: formatScore(score),
                style: const TextStyle(
                  fontSize: 64,
                  fontWeight: FontWeight.w800,
                  color: AppColors.header,
                ),
              ),
              TextSpan(
                text: ' / ${formatScore(maxScore)}',
                style: const TextStyle(fontSize: 30, color: AppColors.text),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          stats,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 22, color: AppColors.text),
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            OutlinedButton(
              onPressed: onBack,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 18,
                ),
              ),
              child: const Text('ステージを えらぶ', style: TextStyle(fontSize: 20)),
            ),
            const SizedBox(width: 16),
            FilledButton(
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.orange,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 18,
                ),
              ),
              child: const Text('もういちど', style: TextStyle(fontSize: 20)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          pendingRank != null
              ? 'なまえを いれると スペースキーで もういちど'
              : 'スペースキーで もういちど  ・  Esc で もどる',
          style: const TextStyle(fontSize: 16, color: AppColors.text),
        ),
      ],
    );
  }

  Widget _nameEntry() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'ランクイン! ${pendingRank! + 1}い',
          style: const TextStyle(
            fontSize: 34,
            color: AppColors.orangeDark,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'なまえを いれてね',
          style: TextStyle(fontSize: 22, color: AppColors.text),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: nameController,
          autofocus: true,
          maxLength: Ranking.maxNameLength,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 28),
          decoration: const InputDecoration(
            hintText: 'ななし',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (_) => onRegister(),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: onRegister,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.header,
            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
          ),
          child: const Text('とうろく', style: TextStyle(fontSize: 22)),
        ),
      ],
    );
  }

  Widget _rankingList() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'ランキング',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < Ranking.size; i++)
          _rankRow(i, i < ranking.length ? ranking[i] : null),
      ],
    );
  }

  Widget _rankRow(int index, RankEntry? entry) {
    final mine = index == registeredRank;
    final style = TextStyle(
      fontSize: 24,
      fontWeight: mine ? FontWeight.w800 : FontWeight.w400,
      color: entry == null ? AppColors.dashed : const Color(0xFF333333),
    );
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: mine ? const Color(0xFFFFE08A) : null,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          SizedBox(width: 56, child: Text('${index + 1}い', style: style)),
          Expanded(
            child: Text(
              entry?.name ?? '---',
              style: style,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(entry == null ? '' : formatScore(entry.score), style: style),
        ],
      ),
    );
  }
}
