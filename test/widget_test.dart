import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wani_panic/game_controller.dart';
import 'package:wani_panic/levels.dart';
import 'package:wani_panic/main.dart';
import 'package:wani_panic/ranking.dart';

Level levelById(String id) =>
    levelGroups.expand((g) => g.levels).firstWhere((l) => l.id == id);

void main() {
  group('buildSchedule', () {
    test('同じレベルは毎回同じスケジュールになる', () {
      final a = buildSchedule(levelById('1-1'));
      final b = buildSchedule(levelById('1-1'));
      expect(
        a.map((e) => '${e.atMs}${e.key}'),
        b.map((e) => '${e.atMs}${e.key}'),
      );
    });

    test('使うキーだけが出て、同じ穴に重ならず、時間内に引っ込む', () {
      for (final level in levelGroups.expand((g) => g.levels)) {
        final events = buildSchedule(level);
        expect(events, isNotEmpty, reason: level.id);
        final busyUntil = <String, double>{};
        for (final e in events) {
          expect(level.keys, contains(e.key));
          expect(e.atMs, greaterThanOrEqualTo(busyUntil[e.key] ?? 0));
          expect(e.atMs + e.upMs, lessThanOrEqualTo(level.durationMs));
          busyUntil[e.key] = e.atMs + e.upMs + GameController.escapeShowMs;
        }
      }
    });
  });

  group('GameController', () {
    late GameController game;
    late SpawnEvent first;

    setUp(() {
      game = GameController(levelById('1-1'))..start();
      first = game.schedule.first;
      game.tick(first.atMs);
    });

    test('出た瞬間に叩くと満点の得点', () {
      expect(game.holes[first.key]!.state, CrocState.up);
      expect(game.pressKey(first.key), isTrue);
      expect(game.score, 150);
      expect(game.combo, 1);
    });

    test('違うキーはミスでコンボが切れる', () {
      game.pressKey(first.key);
      game.pressKey('Q');
      expect(game.misses, 1);
      expect(game.combo, 0);
      expect(game.score, 140);
    });

    test('叩かないと逃げてミスになる', () {
      game.tick(first.upMs + 1);
      expect(game.holes[first.key]!.state, isNot(CrocState.up));
      expect(game.misses, greaterThanOrEqualTo(1));
    });

    test('全部すぐ叩くと満点になる', () {
      game.start();
      var t = 0.0;
      for (final e in game.schedule) {
        game.tick(e.atMs - t);
        t = e.atMs;
        expect(game.pressKey(e.key), isTrue);
      }
      game.tick(game.level.durationMs);
      expect(game.phase, GamePhase.finished);
      expect(game.score, game.maxScore);
    });
  });

  group('Ranking', () {
    late File file;
    setUp(() {
      file = File('${Directory.systemTemp.createTempSync().path}/ranking.json');
    });

    test('上位5件だけ残り、保存した内容を読み直せる', () async {
      final ranking = Ranking.load(file);
      for (final score in [300, 500, 100, 400, 200, 600]) {
        ranking.add('1-1', 'p$score', score);
      }
      expect(ranking.top('1-1').map((e) => e.score), [600, 500, 400, 300, 200]);
      expect(ranking.rankFor('1-1', 150), isNull);
      expect(ranking.rankFor('1-1', 450), 2);
      // 同点は先に出した人が上
      expect(ranking.rankFor('1-1', 400), 3);

      final reloaded = Ranking.load(file);
      expect(reloaded.top('1-1').first.name, 'p600');
      expect(reloaded.lastName, 'p600');
    });

    test('0点はランクインしない', () async {
      expect(Ranking.load(file).rankFor('1-1', 0), isNull);
    });
  });

  testWidgets('ステージを選んで遊び、ランクインしたら名前を登録できる', (tester) async {
    final ranking = Ranking.load(
      File('${Directory.systemTemp.createTempSync().path}/ranking.json'),
    );

    // ゲームは1フレーム100msまでしか進まないので、細かく進める
    Future<void> advance(double ms) async {
      for (var t = 0.0; t < ms; t += 50) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await tester.binding.setSurfaceSize(const Size(1200, 760));
    await tester.pumpWidget(WaniPanicApp(ranking: ranking));
    await tester.tap(find.text('ホームぎょう'));
    await tester.pumpAndSettle();
    expect(find.text('スタート'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(const Duration(milliseconds: 16));

    // 出てきたワニを全部叩く
    var now = 0.0;
    for (final e in buildSchedule(levelById('1-1'))) {
      await advance(e.atMs + 100 - now);
      now = e.atMs + 100;
      await tester.sendKeyEvent(
        LogicalKeyboardKey.keyA,
        physicalKey: PhysicalKeyboardKey(
          PhysicalKeyboardKey.keyA.usbHidUsage + e.key.codeUnitAt(0) - 65,
        ),
      );
      await tester.pump(const Duration(milliseconds: 16));
      now += 16;
      if (now < 2000) {
        expect(find.text('スタート'), findsNothing);
        expect(find.textContaining('+1'), findsOneWidget);
      }
    }

    await advance(46000);
    expect(find.text('おしまい!'), findsOneWidget);
    expect(find.text('ランクイン! 1い'), findsOneWidget);

    // 名前入力中のスペースではやり直さない
    await tester.enterText(find.byType(TextField), 'たろう');
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(find.text('おしまい!'), findsOneWidget);

    await tester.tap(find.text('とうろく'));
    await tester.pumpAndSettle();
    expect(find.text('ランキング'), findsOneWidget);
    expect(find.text('たろう'), findsOneWidget);
    expect(ranking.top('1-1').single.name, 'たろう');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.textContaining('1い たろう'), findsOneWidget);
  });
}
