import 'package:flutter/material.dart';

import 'ranking.dart';
import 'screens/stage_select_screen.dart';
import 'theme.dart';

void main() {
  runApp(WaniPanicApp(ranking: Ranking.load()));
}

class WaniPanicApp extends StatelessWidget {
  const WaniPanicApp({super.key, required this.ranking});

  final Ranking ranking;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ワニワニパニック',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.header),
      ),
      home: StageSelectScreen(ranking: ranking),
    );
  }
}
