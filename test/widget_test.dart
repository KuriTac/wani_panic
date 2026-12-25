import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wani_panic/game_controller.dart';
import 'package:wani_panic/kana.dart';
import 'package:wani_panic/levels.dart';
import 'package:wani_panic/main.dart';
import 'package:wani_panic/ranking.dart';
import 'package:wani_panic/theme.dart';
import 'package:wani_panic/words.dart';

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
        final keyUpUntil = <String, double>{};
        final holeIds = level.layout == HoleLayout.free
            ? freeHoleIds(level)
            : level.keys.split('');
        final showMs = level.isWani
            ? GameController.biteShowMs
            : GameController.escapeShowMs;
        for (final e in events) {
          expect(level.keys, contains(e.key));
          expect(holeIds, contains(e.hole));
          expect(e.atMs, greaterThanOrEqualTo(busyUntil[e.hole] ?? 0));
          // 同じキーのワニが同時に2匹出ない
          expect(e.atMs, greaterThanOrEqualTo(keyUpUntil[e.key] ?? 0));
          expect(e.atMs + e.upMs, lessThanOrEqualTo(level.durationMs));
          busyUntil[e.hole] = e.atMs + e.upMs + showMs;
          keyUpUntil[e.key] = e.atMs + e.upMs;
        }
      }
    });

    test('1-1 は穴 = キーで、9キーぜんぶが出る', () {
      final level = levelById('1-1');
      final events = buildSchedule(level);
      expect(events.map((e) => e.key).toSet(), level.keys.split('').toSet());
      for (final e in events) {
        expect(e.hole, e.key);
      }
      final game = GameController(level);
      expect(game.holes.keys.join(), 'ASDFGHJKL');
    });

    test('2-1 は穴が5つで、5つとも使う', () {
      final level = levelById('2-1');
      final game = GameController(level);
      expect(game.holes.keys, ['0', '1', '2', '3', '4']);
      final events = buildSchedule(level);
      expect(events.map((e) => e.hole).toSet(), game.holes.keys.toSet());
    });

    test('パニックタイムは出かたが速くなる', () {
      final level = levelById('1-1');
      final events = buildSchedule(level);
      double gap(Iterable<SpawnEvent> es) {
        final list = es.toList();
        return (list.last.atMs - list.first.atMs) / (list.length - 1);
      }

      final before = events.where((e) => e.atMs < level.panicAtMs!);
      final during = events.where((e) => e.atMs >= level.panicAtMs!);
      expect(during.length, greaterThan(3));
      expect(gap(during), lessThan(gap(before) * 0.7));
      expect(during.first.upMs, lessThan(before.last.upMs));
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

    test('出てくる子の色は、直前の子とちがう色になる', () {
      expect(characterColorCount, AppColors.characters.length);
      final colors = <int>[];
      final g = GameController(levelById('1-1'))..start();
      for (final e in g.schedule.take(30)) {
        g.tick(e.atMs - g.elapsedMs);
        colors.add(g.holes[e.hole]!.colorIndex);
      }
      for (var i = 1; i < colors.length; i++) {
        expect(colors[i], isNot(colors[i - 1]));
      }
      expect(colors.toSet().length, greaterThan(3));
    });

    test('出た瞬間に叩くと満点の得点', () {
      expect(game.holes[first.hole]!.state, CrocState.up);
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
      expect(game.holes[first.hole]!.state, isNot(CrocState.up));
      expect(game.misses, greaterThanOrEqualTo(1));
    });

    test('ワニは迫ってきて、間に合わないと噛まれて大きく減点', () {
      final hole = game.holes[first.hole]!;
      expect(hole.approach, closeTo(0, 0.01));
      game.tick(first.upMs / 2);
      expect(hole.approach, closeTo(0.5, 0.05));
      game.tick(first.upMs / 2 + 1);
      expect(hole.state, CrocState.escaped);
      expect(game.bites, 1);
      expect(game.biteFlashMs, greaterThan(0));
      expect(game.score, 0);
    });

    test('叩くとワニがセリフを言う', () {
      game.pressKey(first.key);
      expect(game.holes[first.hole]!.state, CrocState.hit);
      expect(game.holes[first.hole]!.reaction, isNotEmpty);
    });

    test('パニックタイムに出たワニは怒っている', () {
      game.start();
      final panicEvent = game.schedule.firstWhere(
        (e) => e.atMs >= game.level.panicAtMs!,
      );
      var t = 0.0;
      while (t < panicEvent.atMs) {
        game.tick(50);
        t += 50;
      }
      expect(game.panic, isTrue);
      expect(game.holes[panicEvent.hole]!.angry, isTrue);
    });

    group('1-2 ぜんぶ ミックス', () {
      late GameController mix;
      setUp(() => mix = GameController(levelById('1-2'))..start());

      void show(List<String> letters) {
        for (var i = 0; i < letters.length; i++) {
          mix.holes['$i']!
            ..state = CrocState.up
            ..letter = letters[i]
            ..upMs = 4000
            ..remainingMs = 3000.0 + i;
        }
      }

      test('5つのトンネルを全部使い、26キーが1周目に全部出る', () {
        expect(mix.holes.keys, ['0', '1', '2', '3', '4']);
        expect(mix.schedule.map((e) => e.hole).toSet(), mix.holes.keys.toSet());
        expect(
          mix.schedule.take(26).map((e) => e.key).toSet(),
          allLetters.split('').toSet(),
        );
      });

      test('間に合わないと噛まれて30点減る', () {
        final e = mix.schedule.first;
        mix
          ..tick(e.atMs)
          ..score = 100
          ..tick(e.upMs + 1);
        expect(mix.holes[e.hole]!.state, CrocState.escaped);
        expect(mix.bites, 1);
        expect(mix.score, 70);
      });

      test('残り12秒からパニックタイムになり、ワニが怒って出かたが速くなる', () {
        final at = mix.level.panicAtMs!;
        expect(mix.level.durationMs - at, 12000);
        final before = mix.schedule.lastWhere((e) => e.atMs < at);
        final during = mix.schedule.where((e) => e.atMs >= at).toList();
        expect(during.length, greaterThan(10));
        expect(during.first.upMs, lessThan(before.upMs));
        mix.tick(at - 1);
        expect(mix.panic, isFalse);
        mix.tick(during.first.atMs - mix.elapsedMs);
        expect(mix.panic, isTrue);
        expect(mix.holes[during.first.hole]!.angry, isTrue);
      });

      test('札に出ているワニだけを叩け、そのキーが光る', () {
        show(['F', 'P']);
        expect(mix.focus, mix.holes['0']);
        expect(mix.nextKeys, {'F'});
        expect(mix.pressKey('P'), isFalse);
        expect(mix.misses, 1);
        expect(mix.holes['1']!.state, CrocState.up);
        expect(mix.pressKey('F'), isTrue);
        // 叩いた直後の連打はミスにしない
        expect(mix.pressKey('F'), isFalse);
        expect(mix.misses, 1);
        expect(mix.focus, mix.holes['1']);
        expect(mix.nextKeys, {'P'});
        expect(mix.pressKey('P'), isTrue);
      });

      test('全部すぐ叩くと満点になる', () {
        var t = 0.0;
        for (final e in mix.schedule) {
          mix.tick(e.atMs - t);
          t = e.atMs;
          expect(mix.pressKey(e.key), isTrue);
        }
        mix.tick(mix.level.durationMs);
        expect(mix.score, mix.maxScore);
      });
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

  group('ひらがな (2-1)', () {
    late GameController game;

    /// [kanas] のワニだけを、穴 0, 1, ... に出した状態にする。
    /// [oneWord] が false なら、上の囲みに関係なく、どのワニでも叩ける。
    void show(List<String> kanas, {bool oneWord = true}) {
      final l = levelById('2-1');
      game = GameController(
        oneWord
            ? l
            : Level(
                id: l.id,
                name: l.name,
                keys: l.keys,
                hint: l.hint,
                kana: true,
                layout: HoleLayout.free,
                holeCount: l.holeCount,
              ),
      )..start();
      for (var i = 0; i < kanas.length; i++) {
        game.holes['$i']!
          ..state = CrocState.up
          ..letter = kanas[i]
          ..upMs = 4000
          ..remainingMs = 4000;
      }
    }

    bool type(String keys) {
      var hit = false;
      for (final k in keys.split('')) {
        hit = game.pressKey(k) || hit;
      }
      return hit;
    }

    test('50音は46文字で、全部に打ち方がある', () {
      expect(seionKana.length, 46);
      for (final k in seionKana.split('')) {
        expect(romajiTable[k], isNotEmpty, reason: k);
      }
    });

    test('SI でも SHI でも し を叩ける', () {
      show(['し']);
      expect(type('SI'), isTrue);
      show(['し']);
      expect(type('SH'), isFalse);
      expect(game.spellingShownFor(game.holes['0']!), 'SHI');
      expect(game.typedCountFor(game.holes['0']!), 2);
      expect(type('I'), isTrue);
      expect(game.misses, 0);
    });

    test('TI / CHI、TU / TSU、HU / FU も受け付ける', () {
      for (final (kana, keys) in [
        ('ち', 'TI'),
        ('ち', 'CHI'),
        ('つ', 'TU'),
        ('つ', 'TSU'),
        ('ふ', 'HU'),
        ('ふ', 'FU'),
      ]) {
        show([kana]);
        expect(type(keys), isTrue, reason: '$kana $keys');
      }
    });

    test('ん は N 1回でも NN でもよく、続けた N はミスにしない', () {
      show(['ん']);
      expect(type('N'), isTrue);
      expect(type('N'), isFalse);
      expect(game.misses, 0);
      show(['ん']);
      expect(type('NN'), isTrue);
      expect(game.misses, 0);
    });

    test('な がいるときの N は待って、次のキーで ん か な かを決める', () {
      show(['ん', 'な'], oneWord: false);
      expect(type('N'), isFalse);
      expect(type('A'), isTrue);
      expect(game.holes['1']!.state, CrocState.hit);
      expect(game.holes['0']!.state, CrocState.up);

      show(['ん', 'な', 'か'], oneWord: false);
      type('NK');
      expect(game.holes['0']!.state, CrocState.hit);
      expect(type('A'), isTrue);
      expect(game.holes['2']!.state, CrocState.hit);
      expect(game.misses, 0);
    });

    test('2-1 は上の囲みに出ているワニだけを叩ける', () {
      show(['か', 'し']);
      game.holes['1']!.remainingMs = 1000; // し のほうが先に噛みつく
      expect(game.focus, game.holes['1']);
      expect(type('KA'), isFalse);
      expect(game.holes['0']!.state, CrocState.up);
      expect(type('SI'), isTrue);
      // 叩いたら、次のワニが囲みに出る
      expect(game.focus, game.holes['0']);
      expect(type('KA'), isTrue);
    });

    test('合わないキーはミスで、打ちかけは消える', () {
      show(['か']);
      type('KI');
      expect(game.misses, 1);
      expect(game.typed, '');
      expect(type('KA'), isTrue);
    });

    test('補助キーボードは次に押すキーを光らせる', () {
      show(['し']);
      expect(game.nextKeys, {'S'});
      type('S');
      expect(game.nextKeys, {'H'});
    });

    test('全部すぐ基本の打ち方で打つと満点になる', () {
      game = GameController(levelById('2-1'))..start();
      var t = 0.0;
      for (final e in game.schedule) {
        game.tick(e.atMs - t);
        t = e.atMs;
        expect(type(spellingsFor(e.key).first), isTrue, reason: e.key);
      }
      game.tick(game.level.durationMs);
      expect(game.score, game.maxScore);
      expect(game.misses, 0);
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
    await tester.pumpWidget(
      WaniPanicApp(
        ranking: ranking,
        customWords: CustomWords.load(
          File('${Directory.systemTemp.createTempSync().path}/words.json'),
        ),
      ),
    );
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
