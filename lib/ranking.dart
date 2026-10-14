import 'dart:convert';
import 'dart:io';

class RankEntry {
  const RankEntry({required this.name, required this.score});

  factory RankEntry.fromJson(Map<String, dynamic> json) =>
      RankEntry(name: json['name'] as String, score: json['score'] as int);

  final String name;
  final int score;

  Map<String, dynamic> toJson() => {'name': name, 'score': score};
}

/// レベルごとの上位ランキング。この Mac の中に JSON ファイルで保存する。
class Ranking {
  Ranking._(this._file, this._entries, this.lastName);

  static const size = 5;
  static const maxNameLength = 10;

  /// アプリはサンドボックス内で動くので、HOME はアプリ専用の保存場所を指す。
  static File get defaultFile => File(
    '${Platform.environment['HOME']}/Library/Application Support/'
    'wani_panic/ranking.json',
  );

  final File _file;
  final Map<String, List<RankEntry>> _entries;

  /// 前回入力した名前。名前入力欄の初期値に使う。
  String lastName;

  static Ranking load([File? file]) {
    file ??= defaultFile;
    final entries = <String, List<RankEntry>>{};
    var lastName = '';
    try {
      final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      lastName = json['lastName'] as String? ?? '';
      (json['entries'] as Map<String, dynamic>).forEach((levelId, list) {
        entries[levelId] = [
          for (final e in list as List)
            RankEntry.fromJson(e as Map<String, dynamic>),
        ];
      });
    } on Object {
      // まだ無い、または壊れているときは空から始める
    }
    return Ranking._(file, entries, lastName);
  }

  List<RankEntry> top(String levelId) =>
      List.unmodifiable(_entries[levelId] ?? []);

  /// [score] が入る順位 (0始まり)。ランク外なら null。
  /// 同点のときは先に出した人を上にする。
  int? rankFor(String levelId, int score) {
    if (score <= 0) return null;
    final list = _entries[levelId] ?? [];
    final rank = list.indexWhere((e) => e.score < score);
    if (rank >= 0) return rank;
    return list.length < size ? list.length : null;
  }

  /// 登録して、その順位 (0始まり) を返す。ランク外なら null。
  int? add(String levelId, String name, int score) {
    final rank = rankFor(levelId, score);
    if (rank == null) return null;
    final list = _entries.putIfAbsent(levelId, () => [])
      ..insert(rank, RankEntry(name: name, score: score));
    if (list.length > size) list.removeRange(size, list.length);
    lastName = name;
    _save();
    return rank;
  }

  void _save() {
    try {
      _file.parent.createSync(recursive: true);
      _file.writeAsStringSync(
        jsonEncode({
          'lastName': lastName,
          'entries': {
            for (final MapEntry(:key, :value) in _entries.entries)
              key: [for (final e in value) e.toJson()],
          },
        }),
      );
    } on FileSystemException {
      // 保存できなくても、遊んでいる間のランキングは残す
    }
  }
}
