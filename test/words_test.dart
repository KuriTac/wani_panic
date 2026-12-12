import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wani_panic/kana.dart';
import 'package:wani_panic/main.dart';
import 'package:wani_panic/ranking.dart';
import 'package:wani_panic/word_game_controller.dart';
import 'package:wani_panic/words.dart';

/// [word] を基本の打ち方で全部打つ。
void typeWord(WordGameController game, String word) {
  for (final k in word.split('')) {
    for (final c in spellingsFor(k).first.split('')) {
      game.pressKey(c);
    }
  }
}

bool typeAll(WordTyper typer, String keys) =>
    keys.split('').every((k) => typer.press(k));

void main() {
  group('レベル3の単語', () {
    test('48語で、2〜3文字、使える字だけ、重なりなし', () {
      expect(level3Words, hasLength(48));
      expect(level3Words.toSet(), hasLength(48));
      expect(level3TwoKana.every((w) => w.length == 2), isTrue);
      expect(level3ThreeKana.every((w) => w.length == 3), isTrue);
      for (final w in level3Words) {
        expect(w.length, inInclusiveRange(2, 3), reason: w);
        for (final c in w.split('')) {
          expect(romajiTable.containsKey(c), isTrue, reason: '$w の $c');
        }
        // ん のあとに母音、な行、や行は来ない (N の回数で迷わない)
        final n = w.indexOf('ん');
        if (n >= 0 && n < w.length - 1) {
          expect(
            spellingsFor(w[n + 1]).first[0],
            isNot(isIn('AIUEOYN'.split(''))),
            reason: w,
          );
        }
      }
      // 濁音は濁音のグループだけ
      bool hasDakuon(String w) => w.split('').any(dakuonKana.contains);
      expect(level3Dakuon.every(hasDakuon), isTrue);
      expect([...level3TwoKana, ...level3ThreeKana].any(hasDakuon), isFalse);
    });

    test('1ラウンドは2文字 → 3文字 → 濁音の順で、毎回ランダム', () {
      final a = pickLevel3Words(Random(1));
      final b = pickLevel3Words(Random(2));
      expect(a, hasLength(12));
      expect(a.toSet(), hasLength(12));
      expect(a.sublist(0, 6).every(level3TwoKana.contains), isTrue);
      expect(a.sublist(6, 10).every(level3ThreeKana.contains), isTrue);
      expect(a.sublist(10).every(level3Dakuon.contains), isTrue);
      expect(a, isNot(equals(b)));
    });

    test('ジャンルの単語も全部打てる。レベル3の単語はどれかのジャンルに入っている', () {
      final all = wordGenres.expand((g) => g.words).toList();
      expect(all, hasLength(65));
      for (final w in all) {
        expect(customWordError(w, []), isNull, reason: w);
      }
      expect(level3Words.every(all.contains), isTrue);
    });
  });

  group('WordTyper', () {
    test('基本の打ち方と、ほかの打ち方 (SI/SHI、TU/TSU、HU/FU、JI/ZI)', () {
      expect(typeAll(WordTyper('すし'), 'SUSHI'), isTrue);
      expect(typeAll(WordTyper('すし'), 'SUSI'), isTrue);
      expect(typeAll(WordTyper('つき'), 'TUKI'), isTrue);
      expect(typeAll(WordTyper('ふとん'), 'HUTON'), isTrue);
      expect(typeAll(WordTyper('くじら'), 'KUZIRA'), isTrue);
      final t = WordTyper('いちご');
      expect(typeAll(t, 'ICHIGO'), isTrue);
      expect(t.finished, isTrue);
      expect(t.done, ['I', 'CHI', 'GO']);
    });

    test('間違えたキーは受け付けず、打ちかけはそのまま', () {
      final t = WordTyper('ねこ');
      expect(t.press('N'), isTrue);
      expect(t.press('K'), isFalse);
      expect(t.typed, 'N');
      expect(t.press('E'), isTrue);
      expect(t.index, 1);
    });

    test('語尾の ん は N 1回で決まる', () {
      final t = WordTyper('みかん');
      expect(typeAll(t, 'MIKAN'), isTrue);
      expect(t.finished, isTrue);
    });

    test('途中の ん は、次が子音なら N 1回、母音や な行の前は NN', () {
      final a = WordTyper('りんご');
      expect(typeAll(a, 'RINGO'), isTrue);
      expect(a.finished, isTrue);
      expect(typeAll(WordTyper('りんご'), 'RINNGO'), isTrue);

      final b = WordTyper('かんい');
      expect(typeAll(b, 'KAN'), isTrue);
      expect(b.press('I'), isFalse); // KANI だと かに になってしまう
      expect(typeAll(b, 'NI'), isTrue);
      expect(b.finished, isTrue);
    });

    test('ふりがなは打ちかけに合わせて変わり、次のキーを教える', () {
      final t = WordTyper('すし');
      expect(t.spellingShown(1), 'SHI');
      expect(t.nextKeys, {'S'});
      typeAll(t, 'SUS');
      expect(t.nextKeys, {'H'});
      t.press('I');
      expect(t.spellingShown(1), 'SI');
    });
  });

  group('WordGameController', () {
    WordStage fixed(List<String> words) =>
        WordStage(id: 'test', name: 'テスト', hint: '', pickWords: (_) => words);

    test('全部すぐ打つと満点で、単語ごとに次に進む', () {
      final game = WordGameController(fixed(['いぬ', 'さかな', 'うさぎ']))..start();
      for (final w in ['いぬ', 'さかな', 'うさぎ']) {
        expect(game.currentWord, w);
        typeWord(game, w);
        expect(game.crocState, WordCrocState.hit);
        game.tick(WordGameController.hitShowMs + 1);
      }
      expect(game.phase, WordGamePhase.finished);
      expect(game.hits, 3);
      expect(game.score, game.maxScore);
    });

    test('間に合わないと噛まれて減点、間違えるとコンボが切れる', () {
      final game = WordGameController(fixed(['いぬ', 'ねこ']))..start();
      typeWord(game, 'いぬ');
      final afterFirst = game.score;
      game.tick(WordGameController.hitShowMs + 1);
      game.pressKey('Q');
      expect(game.misses, 1);
      expect(game.combo, 0);
      expect(game.score, afterFirst - WordGameController.missPenalty);
      for (var t = 0.0; t < game.limitMs + 100; t += 50) {
        game.tick(50);
      }
      expect(game.bites, 1);
      expect(game.crocState, WordCrocState.bit);
      // 噛みついている間のキーは数えない
      expect(game.pressKey('Q'), isFalse);
      expect(game.misses, 2);
      game.tick(WordGameController.biteShowMs + 1);
      expect(game.phase, WordGamePhase.finished);
    });

    test('最後の3語はパニックタイムで、制限時間が短い', () {
      final words = List.filled(12, 'いぬ');
      final game = WordGameController(fixed(words))..start();
      expect(game.isPanicWord(8), isFalse);
      expect(game.isPanicWord(9), isTrue);
      expect(game.limitMsFor(9), lessThan(game.limitMsFor(8)));
      // 単語が少ないときはパニックタイムなし
      final few = WordGameController(fixed(['いぬ', 'ねこ']))..start();
      expect(few.isPanicWord(1), isFalse);
    });

    test('単語がないときは、すぐおしまい', () {
      final game = WordGameController(fixed([]))..start();
      expect(game.phase, WordGamePhase.finished);
    });
  });

  group('じぶんの ことば', () {
    late File file;
    setUp(() {
      file = File('${Directory.systemTemp.createTempSync().path}/words.json');
    });

    test('足せる単語の決まり', () {
      expect(customWordError('ぱんだ', []), contains('ぱ'));
      expect(customWordError('ら', []), isNotNull);
      expect(customWordError('あいうえおかき', []), isNotNull);
      expect(customWordError('きっぷ', []), isNotNull);
      expect(customWordError('ごりら', ['ごりら']), isNotNull);
      expect(customWordError('ごりら', []), isNull);
    });

    test('足して、消して、読み直せる', () {
      final words = CustomWords.load(file);
      expect(words.add('ごりら'), isNull);
      expect(words.add('らいおん'), isNull);
      expect(words.add('ごりら'), isNotNull);
      words.remove('ごりら');
      expect(CustomWords.load(file).words, ['らいおん']);
    });

    test('ローマ字からひらがなにする', () {
      String convert(String keys) {
        final input = RomajiInput();
        for (final k in keys.split('')) {
          input.press(k);
        }
        return input.finish();
      }

      expect(convert('GORIRA'), 'ごりら');
      expect(convert('RAION'), 'らいおん');
      expect(convert('KANNI'), 'かんい');
      expect(convert('SHINBUN'), 'しんぶん');
      expect(convert('ZIDOUSHA'), 'じどう'); // しゃ は打てない
      // まちがえたら BackSpace まで止まる (ぱんだ が あんだ にならない)
      final input = RomajiInput();
      for (final k in 'PANDA'.split('')) {
        input.press(k);
      }
      expect(input.error, isNotNull);
      expect(input.kana, '');
      input.backspace();
      expect(input.error, isNull);
      for (final k in 'KABA'.split('')) {
        input.press(k);
      }
      input
        ..backspace()
        ..press('B')
        ..press('U');
      expect(input.finish(), 'かぶ');
    });
  });

  testWidgets('レベル3を選んで、単語を打って遊べる', (tester) async {
    final ranking = Ranking.load(
      File('${Directory.systemTemp.createTempSync().path}/ranking.json'),
    );
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    await tester.pumpWidget(
      WaniPanicApp(
        ranking: ranking,
        customWords: CustomWords.load(
          File('${Directory.systemTemp.createTempSync().path}/words.json'),
        ),
      ),
    );
    await tester.scrollUntilVisible(find.text('みじかい たんご'), 200);
    expect(find.text('じぶんの ことば'), findsOneWidget);
    await tester.tap(find.text('みじかい たんご'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(const Duration(milliseconds: 16));

    for (var i = 0; i < 12; i++) {
      // 札のひらがなを読んで打つ
      // (いか と すいか のように重なるときは長いほう)
      final word = level3Words
          .where(
            (w) => w.split('').every((c) => find.text(c).evaluate().isNotEmpty),
          )
          .reduce((a, b) => b.length > a.length ? b : a);
      for (final k in word.split('')) {
        for (final c in spellingsFor(k).first.split('')) {
          await tester.sendKeyEvent(
            LogicalKeyboardKey.keyA,
            physicalKey: PhysicalKeyboardKey(
              PhysicalKeyboardKey.keyA.usbHidUsage + c.codeUnitAt(0) - 65,
            ),
          );
        }
      }
      await tester.pump(const Duration(milliseconds: 16));
      for (var t = 0; t < 800; t += 50) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }
    expect(find.text('おしまい!'), findsOneWidget);
    expect(find.textContaining('うてた 12 / 12ご'), findsOneWidget);
  });
}
