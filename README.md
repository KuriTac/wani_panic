# ワニワニパニック

ノートPCのキーボードで遊ぶ、子供向けのタイピングゲームです。
穴から顔を出したワニと同じキーを押して叩きながら、ブラインドタッチ(キーボードを見ずに打つこと)を身につけます。

- Flutter で作った macOS アプリです
- JIS キーボード、ローマ字入力が前提です
- キーは物理的な位置で判定するので、日本語入力がオンのままでも遊べます

## 遊び方

1. ステージを選びます
2. スペースキー(または「スタート」ボタン)で始まります
3. ワニが持っている札と同じキーを押して叩きます
4. 45秒たつと終わり、結果が出ます

| キー | 動き |
| --- | --- |
| スペース / Enter | スタート、もういちど |
| A〜Z | ワニを叩く |
| Esc | ステージ選択にもどる |

## ステージ

| ステージ | 使うキー | 内容 |
| --- | --- | --- |
| 1-1 ホームぎょう | A S D F J K L | ホームポジションの練習。G と H は使わない |
| 1-2 ぜんぶ ミックス | A〜Z の 26 キー | 3 段すべて。穴の並びはキーボードと同じずれ方 |

ひらがな、たんご、エンドレスは、これから作ります。

## 点数のルール

- ワニを叩くと「基本点 100 + 速さ(最大 50) + コンボ(最大 100)」点が入ります
- 出た瞬間に叩くほど、速さの点が高くなります
- 続けて叩くとコンボになり、2 コンボ目から 1 つごとに 10 点ずつ増えます(11 コンボ以上は 100 点のまま)
- ミスするとコンボが切れて 10 点減ります。ワニを逃したときも、違うキーを押したときもミスです
- ゲームオーバーはありません
- 結果画面では「スコア / 満点」を出します。満点は、全部のワニを出た瞬間に叩いたときの点です
- ワニの出かたはステージごとに毎回同じなので、点数をそのまま比べられます

## ランキング

- ステージごとに上位 5 位まで残ります
- ランクインすると結果画面で名前を入力できます(10 文字まで)
- この Mac の中の次のファイルに保存されます。消すとランキングがリセットされます

```
~/Library/Containers/com.kurihara.waniPanic/Data/Library/Application Support/wani_panic/ranking.json
```

## 動かし方

### アプリをそのまま開く

一度ビルドしたあとなら、Finder で次のアプリをダブルクリックすれば遊べます。

```
build/macos/Build/Products/Debug/wani_panic.app
```

### コードを直しながら動かす

VS Code でこのフォルダを開き、右下のデバイスを「macOS」にして F5 を押します。
ターミナルからなら次のコマンドです。

```sh
flutter run -d macos
```

### チェックとビルド

```sh
flutter analyze               # コードの書き方のチェック
flutter test                  # テスト
flutter build macos --debug   # アプリを作る(上の wani_panic.app ができる)
```

## コードの場所

| ファイル | 中身 |
| --- | --- |
| `lib/levels.dart` | ステージの定義(使うキー、ヒント、速さ、時間) |
| `lib/game_controller.dart` | ゲームの進行、ワニの出現スケジュール、点数の計算 |
| `lib/ranking.dart` | ランキングの保存と読み込み |
| `lib/screens/stage_select_screen.dart` | ステージ選択画面 |
| `lib/screens/game_screen.dart` | ゲーム画面、開始・結果パネル、名前入力 |
| `lib/widgets/croc_hole.dart` | 穴とワニ、キーの札、叩いたときの演出 |
| `lib/widgets/croc_painter.dart` | ワニと穴の絵 |
| `lib/theme.dart` | 色、指ごとのキーの色 |
| `test/widget_test.dart` | テスト |

よく変えそうな数字:

- ラウンドの長さ: `lib/levels.dart` の `durationMs`(今は 45000 = 45 秒)
- ステージの速さ: `lib/levels.dart` の各ステージの `speed`
- ミスの減点: `lib/game_controller.dart` の `missPenalty`
- 点数の計算: `lib/game_controller.dart` の `pointsFor`

## 開発メモ

- この Mac には CocoaPods がありません。Mac 側の追加設定が要る Flutter プラグイン(`shared_preferences` など)を入れるとビルドできなくなるので、ランキングは Dart の標準機能でファイルに保存しています
- GitHub への操作には GitHub 公式のコマンドツール gh を使っています。置き場所は `~/.local/bin/gh` です

### git の基本

```sh
git status                    # 何が変わったかを見る
git add -A                    # 変更をすべて記録の対象にする
git commit -m "変更の説明"     # この Mac に記録を保存する
git push                      # GitHub にアップロードする
git log --oneline             # これまでの記録の一覧
```
