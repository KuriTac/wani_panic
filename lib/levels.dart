import 'kana.dart';

/// キーボードの段 (JIS配列の英字部分)。
const keyRows = ['QWERTYUIOP', 'ASDFGHJKL', 'ZXCVBNM'];

/// JIS配列での各段の左端のずれ (キー幅単位)。
const rowOffsets = [0.0, 0.25, 0.75];

const allLetters = 'QWERTYUIOPASDFGHJKLZXCVBNM';

enum Finger {
  leftPinky,
  leftRing,
  leftMiddle,
  leftIndex,
  rightIndex,
  rightMiddle,
  rightRing,
  rightPinky,
}

/// ブラインドタッチで [key] を担当する指。
Finger fingerFor(String key) {
  switch (key) {
    case 'Q' || 'A' || 'Z':
      return Finger.leftPinky;
    case 'W' || 'S' || 'X':
      return Finger.leftRing;
    case 'E' || 'D' || 'C':
      return Finger.leftMiddle;
    case 'R' || 'F' || 'V' || 'T' || 'G' || 'B':
      return Finger.leftIndex;
    case 'Y' || 'H' || 'N' || 'U' || 'J' || 'M':
      return Finger.rightIndex;
    case 'I' || 'K':
      return Finger.rightMiddle;
    case 'O' || 'L':
      return Finger.rightRing;
    default:
      return Finger.rightPinky;
  }
}

/// 穴の並べ方。
enum HoleLayout {
  /// 穴 = キー。穴を JIS 配列の位置に並べる。
  keyboard,

  /// 穴はキーと関係なく並べる。どの穴からも、使うキーのどれかを持ったワニが出る。
  free,
}

class Level {
  const Level({
    required this.id,
    required this.name,
    required this.keys,
    required this.hint,
    this.rows = const [],
    this.layout = HoleLayout.keyboard,
    this.holeCount = 0,
    this.panicAtMs,
    this.wani = false,
    this.kana = false,
    this.oneWord = false,
    this.coverAllKeys = false,
    this.durationMs = 45000,
    this.speed = 1.0,
  });

  /// 「群-番号」形式 (例: 1-3)
  final String id;
  final String name;

  /// 画面に出す段 ([keyRows] のインデックス)。[HoleLayout.keyboard] のときだけ使う。
  final List<int> rows;

  final HoleLayout layout;

  /// 穴の数。[HoleLayout.free] のときだけ使う。
  final int holeCount;

  /// パニックタイム (ワニが怒って出かたが速くなる) が始まる時刻。null ならなし。
  final double? panicAtMs;

  /// ワニがひらがなを持って出るレベルか。[keys] はひらがなの並びになり、
  /// ローマ字で打って叩く (打ち方は kana.dart の表)。
  final bool kana;

  /// ワニに札を持たせず、畑の上の大きな囲みにひらがなを1つだけ出すか。
  /// 叩けるのは囲みに出ているワニだけ ([HoleLayout.free] のときだけ使う)。
  final bool oneWord;

  /// 全部のキーがひととおり出てから、2周目に入るか。
  /// false なら、キーの数が多いレベルでは一度も出ないキーがありうる。
  final bool coverAllKeys;

  /// ワニワニらしい動き (ワニが迫ってきて、間に合わないと噛まれる) にするか。
  /// [HoleLayout.free] のレベルはいつもこの動き。
  final bool wani;

  bool get isWani => wani || layout == HoleLayout.free;

  /// ワニが出てくるキー。段にあってもここに無いキーは使わない穴になる。
  final String keys;

  final String hint;
  final double durationMs;

  /// 出現間隔と顔を出している時間の速さ。1.0 が基準で、大きいほど速い。
  final double speed;
}

class LevelGroup {
  const LevelGroup({
    required this.number,
    required this.name,
    required this.levels,
  });

  final int number;
  final String name;

  /// 空のときは準備中。
  final List<Level> levels;
}

/// キーやひらがなのレベル。レベル3 (たんご) からは words.dart と
/// word_game_controller.dart にある。
const levelGroups = [
  LevelGroup(
    number: 1,
    name: 'キーたんたい',
    levels: [
      Level(
        id: '1-1',
        name: 'ホームぎょう',
        rows: [1],
        keys: 'ASDFGHJKL',
        wani: true,
        panicAtMs: 33000,
        hint: 'F と J の でっぱりに ひとさしゆびを のせよう',
      ),
      Level(
        id: '1-2',
        name: 'ぜんぶ ミックス',
        rows: [0, 1, 2],
        keys: allLetters,
        wani: true,
        coverAllKeys: true,
        panicAtMs: 33000,
        hint: 'うったら いつも ホームポジションに もどろう',
        speed: 1.1,
      ),
    ],
  ),
  LevelGroup(
    number: 2,
    name: 'ひらがな',
    levels: [
      Level(
        id: '2-1',
        name: 'ごじゅうおん',
        keys: seionKana,
        kana: true,
        oneWord: true,
        layout: HoleLayout.free,
        // おもちゃのワニたたきと同じように、穴は5つを横一列に並べる
        holeCount: 5,
        durationMs: 60000,
        panicAtMs: 48000,
        speed: 0.75,
        hint: 'ふりがなの とおりに うとう。SI でも SHI でも いいよ',
      ),
    ],
  ),
];
