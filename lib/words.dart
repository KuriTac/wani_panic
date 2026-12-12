import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'kana.dart';

// ---- レベル3の単語 ----
// 選び方 (要件ドラフト v0.4): 2〜3文字の身近な名詞。清音と、少しの濁音。
// 小さい字 (っ ゃ)、のばす音 (ー)、半濁音 (ぱ) は使わない。ん は語尾だけ。

/// レベル3の2文字の単語 (20語)。
const level3TwoKana = [
  'いぬ', 'ねこ', 'うし', 'さる', 'とり', 'くま', 'かに', 'たこ', 'いか', 'あり', //
  'はな', 'やま', 'うみ', 'そら', 'ほし', 'つき', 'あめ', 'ゆき', 'もも', 'すし',
];

/// レベル3の3文字の単語 (19語)。
const level3ThreeKana = [
  'さかな', 'きつね', 'たぬき', 'こあら', 'あひる', 'かえる', 'ことり', //
  'みかん', 'すいか', 'めろん', 'とまと', //
  'くるま', 'つくえ', 'えほん', 'はさみ', 'ふとん', 'たいこ', 'さくら', 'おにく',
];

/// レベル3の濁音入りの単語 (9語)。めだか は だ が入るのでここ。
const level3Dakuon = [
  'うさぎ', 'ねずみ', 'ぶた', 'かば', 'りんご', 'いちご', 'ぶどう', 'たまご', 'めだか', //
];

/// レベル3の全48語。
const level3Words = [...level3TwoKana, ...level3ThreeKana, ...level3Dakuon];

/// レベル3の1ラウンドで出す数。前半は2文字、後半は3文字、最後に濁音。
const level3RoundCounts = (two: 6, three: 4, dakuon: 2);

/// レベル3の1ラウンドの単語。毎回ランダムに選ぶ (同じラウンドに同じ単語は出ない)。
List<String> pickLevel3Words(Random random) => [
  ...(level3TwoKana.toList()..shuffle(random)).take(level3RoundCounts.two),
  ...(level3ThreeKana.toList()..shuffle(random)).take(level3RoundCounts.three),
  ...(level3Dakuon.toList()..shuffle(random)).take(level3RoundCounts.dakuon),
];

// ---- ジャンルモード ----
// レベル3とは別のモード。ジャンルモードだけで使う単語も入っている。

class WordGenre {
  const WordGenre({required this.id, required this.name, required this.words});

  /// ランキングの ID にも使う。
  final String id;
  final String name;
  final List<String> words;
}

const wordGenres = [
  WordGenre(
    id: 'animal',
    name: 'どうぶつ',
    words: [
      'いぬ', 'ねこ', 'うし', 'さる', 'とり', 'くま', 'あり', 'あひる', 'きつね', //
      'たぬき', 'こあら', 'かえる', 'ことり', 'うさぎ', 'ねずみ', 'ぶた', 'かば',
    ],
  ),
  WordGenre(
    id: 'sea',
    name: 'うみの いきもの',
    words: [
      'かに', 'たこ', 'いか', 'さかな', 'めだか', //
      'いるか', 'かめ', 'うに', 'さめ', 'えび', 'くじら',
    ],
  ),
  WordGenre(
    id: 'food',
    name: 'たべもの',
    words: [
      'もも', 'すし', 'みかん', 'すいか', 'めろん', 'とまと', 'おにく', //
      'りんご', 'いちご', 'ぶどう', 'たまご', 'なす', 'いも', 'のり',
    ],
  ),
  WordGenre(
    id: 'nature',
    name: 'しぜん',
    words: [
      'はな', 'やま', 'うみ', 'そら', 'ほし', 'つき', 'あめ', 'ゆき', 'さくら', //
      'かぜ', 'くも', 'かわ',
    ],
  ),
  WordGenre(
    id: 'things',
    name: 'みのまわり',
    words: [
      'くるま', 'つくえ', 'えほん', 'はさみ', 'ふとん', 'たいこ', //
      'いす', 'かさ', 'ふね', 'くつ', 'ほん',
    ],
  ),
];

/// ジャンルモードの1ラウンドで出す最大の数。
const genreRoundCount = 10;

/// ジャンルモードの1ラウンドの単語。ランダムに選び、短い単語から出す。
List<String> pickGenreWords(List<String> words, Random random) {
  final picked = (words.toList()..shuffle(random))
      .take(genreRoundCount)
      .toList();
  // 同じ長さの中ではランダムのまま、短い順に並べる
  return [
    for (var len = 1; len <= customWordMaxLength; len++)
      ...picked.where((w) => w.length == len),
  ];
}

// ---- じぶんの ことば (プレイヤーが足した単語) ----

const customWordMinLength = 2;
const customWordMaxLength = 6;

/// 足した単語に使える字 (ゲームが判定できる字)。
const customWordKana = seionKana + dakuonKana;

/// [word] を足せないときの理由。足せるなら null。
String? customWordError(String word, List<String> existing) {
  if (word.length < customWordMinLength) {
    return '$customWordMinLengthもじ いじょうに してね';
  }
  if (word.length > customWordMaxLength) {
    return '$customWordMaxLengthもじ までに してね';
  }
  for (final c in word.split('')) {
    if (!customWordKana.contains(c)) return '「$c」は まだ つかえない もじ';
  }
  if (existing.contains(word)) return 'もう はいっているよ';
  return null;
}

/// プレイヤーが足した単語。ランキングと同じ場所に JSON ファイルで保存する。
class CustomWords {
  CustomWords._(this._file, this._words);

  static File get defaultFile => File(
    '${Platform.environment['HOME']}/Library/Application Support/'
    'wani_panic/words.json',
  );

  final File _file;
  final List<String> _words;

  List<String> get words => List.unmodifiable(_words);

  static CustomWords load([File? file]) {
    file ??= defaultFile;
    final words = <String>[];
    try {
      final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      for (final w in json['words'] as List) {
        if (w is String && customWordError(w, words) == null) words.add(w);
      }
    } on Object {
      // まだ無い、または壊れているときは空から始める
    }
    return CustomWords._(file, words);
  }

  /// 足せたら null、足せなければ理由。
  String? add(String word) {
    final error = customWordError(word, _words);
    if (error != null) return error;
    _words.add(word);
    _save();
    return null;
  }

  void remove(String word) {
    if (_words.remove(word)) _save();
  }

  void _save() {
    try {
      _file.parent.createSync(recursive: true);
      _file.writeAsStringSync(jsonEncode({'words': _words}));
    } on FileSystemException {
      // 保存できなくても、遊んでいる間は使える
    }
  }
}

/// ローマ字を打って、ひらがなにする (単語を足す画面で使う。IME はいらない)。
/// 使える字は [customWordKana] だけ。ん は NN、または N のあとに子音で入る。
class RomajiInput {
  /// 打ち方 → ひらがな。ん の N と NN は別に扱う。
  static final Map<String, String> _table = {
    for (final MapEntry(key: kana, value: spellings) in romajiTable.entries)
      if (customWordKana.contains(kana))
        for (final s in spellings)
          if (s != 'N' && s != 'NN') s: kana,
  };

  /// できあがったひらがな。
  String kana = '';

  /// ひらがなになる前のローマ字。
  String pending = '';

  /// 直前の入力がうまくいかなかったときの理由。
  String? error;

  void clear() {
    kana = '';
    pending = '';
    error = null;
  }

  /// まちがえたら、BackSpace を押すまで次の字は受け付けない
  /// (ぱんだ のつもりが あんだ にならないように)。
  void press(String key) {
    if (error != null) return;
    if (pending == 'N' && key == 'N') {
      pending = '';
      _append('ん');
      return;
    }
    if (pending == 'N' && !'AIUEOY'.contains(key)) {
      pending = '';
      _append('ん');
      if (error != null) return;
    }
    final next = pending + key;
    if (next == 'N') {
      pending = next;
    } else if (_table[next] case final k?) {
      pending = '';
      _append(k);
    } else if (_table.keys.any((s) => s.startsWith(next))) {
      pending = next;
    } else {
      pending = '';
      error = '${next.toLowerCase()} は まだ つかえない もじ。BackSpace で もどしてね';
    }
  }

  void backspace() {
    if (error != null) {
      error = null;
      return;
    }
    if (pending.isNotEmpty) {
      pending = pending.substring(0, pending.length - 1);
    } else if (kana.isNotEmpty) {
      kana = kana.substring(0, kana.length - 1);
    }
  }

  /// 打ちかけの N を ん にして、できあがったひらがなを返す。
  String finish() {
    if (pending == 'N') {
      pending = '';
      _append('ん');
    }
    return kana;
  }

  void _append(String k) {
    if (kana.length >= customWordMaxLength) {
      error = '$customWordMaxLengthもじ までだよ。BackSpace で もどしてね';
      return;
    }
    kana += k;
  }
}
