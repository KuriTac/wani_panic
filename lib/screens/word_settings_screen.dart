import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';
import '../words.dart';
import 'game_screen.dart' show letterKeys;

/// 「ことばを ふやす」画面。ローマ字で打ってひらがなの単語を足す (IME はいらない)。
/// 足した単語はジャンルモードの「じぶんの ことば」で出る (レベル3には出ない)。
class WordSettingsScreen extends StatefulWidget {
  const WordSettingsScreen({super.key, required this.customWords});

  final CustomWords customWords;

  @override
  State<WordSettingsScreen> createState() => _WordSettingsScreenState();
}

class _WordSettingsScreenState extends State<WordSettingsScreen> {
  final _input = RomajiInput();
  final _focusNode = FocusNode();

  /// 直前に足したときの結果 (足せなかった理由、または足せたこと)。
  String? _message;
  bool _messageIsError = false;

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _add() {
    final word = _input.finish();
    if (word.isEmpty) return;
    final error = widget.customWords.add(word);
    setState(() {
      _messageIsError = error != null;
      _message = error ?? '「$word」を ふやしたよ';
      if (error == null) _input.clear();
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop();
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _add();
    } else if (key == LogicalKeyboardKey.backspace) {
      setState(() {
        _input.backspace();
        _message = null;
      });
    } else if (letterKeys[event.physicalKey] case final letter?) {
      setState(() {
        _input.press(letter);
        _message = null;
      });
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final words = widget.customWords.words;
    final error = _input.error;
    final message = error ?? _message;
    final isError = error != null || _messageIsError;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.header,
        foregroundColor: Colors.white,
        toolbarHeight: 72,
        title: const Text(
          'ことばを ふやす',
          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
        ),
      ),
      body: Focus(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: _onKey,
        child: GestureDetector(
          onTap: _focusNode.requestFocus,
          behavior: HitTestBehavior.opaque,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Text(
                'ローマじで うって、Enter で ふやそう。'
                'ふやした ことばは ジャンルモードの「じぶんの ことば」で でるよ。\n'
                '$customWordMinLength〜$customWordMaxLengthもじ。'
                'つかえる もじは あ〜ん と、てんてんの つく もじ (が ざ だ ば など)。'
                'ん は NN と うとう。',
                style: TextStyle(fontSize: 18, color: AppColors.text),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.holeRim, width: 3),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: _input.kana,
                              style: const TextStyle(
                                fontSize: 48,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            TextSpan(
                              text: _input.pending.toLowerCase(),
                              style: const TextStyle(
                                fontSize: 40,
                                color: AppColors.orangeDark,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                            if (_input.kana.isEmpty && _input.pending.isEmpty)
                              const TextSpan(
                                text: 'ここに でるよ',
                                style: TextStyle(
                                  fontSize: 32,
                                  color: AppColors.dashed,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    FilledButton(
                      onPressed: _add,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.orange,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: 16,
                        ),
                      ),
                      child: const Text('ふやす', style: TextStyle(fontSize: 22)),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 44,
                child: message == null
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(top: 10, left: 8),
                        child: Text(
                          message,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: isError ? AppColors.miss : AppColors.header,
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 12),
              Text(
                'じぶんの ことば (${words.length}ご)',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppColors.header,
                ),
              ),
              const SizedBox(height: 12),
              if (words.isEmpty)
                const Text(
                  'まだ ないよ',
                  style: TextStyle(fontSize: 20, color: AppColors.dashed),
                )
              else
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final word in words)
                      InputChip(
                        label: Text(word, style: const TextStyle(fontSize: 24)),
                        backgroundColor: Colors.white,
                        deleteButtonTooltipMessage: 'けす',
                        onDeleted: () {
                          setState(() => widget.customWords.remove(word));
                          _focusNode.requestFocus();
                        },
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
