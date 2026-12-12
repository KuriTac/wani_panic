import 'package:flutter/material.dart';

import 'ranking.dart';
import 'screens/stage_select_screen.dart';
import 'theme.dart';
import 'words.dart';

void main() {
  runApp(
    WaniPanicApp(ranking: Ranking.load(), customWords: CustomWords.load()),
  );
}

class WaniPanicApp extends StatelessWidget {
  const WaniPanicApp({
    super.key,
    required this.ranking,
    required this.customWords,
  });

  final Ranking ranking;
  final CustomWords customWords;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ワニワニパニック',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.header),
      ),
      home: StageSelectScreen(ranking: ranking, customWords: customWords),
    );
  }
}
