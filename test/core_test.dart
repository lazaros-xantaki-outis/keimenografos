import 'dart:convert';
import 'package:editor_core/editor_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('C core handles Greek, emoji and Unicode whitespace', () {
    final stats = analyzeText('Γεια σου 🙂\nα\u00a0β');
    expect(stats.words, 5);
    expect(stats.characters, 14);
    expect(stats.lines, 2);
  });
  test('C rejects truncated, overlong, surrogate and out-of-range UTF-8', () {
    for (final bytes in [
      [0xe2, 0x82],
      [0xc0, 0x80],
      [0xed, 0xa0, 0x80],
      [0xf4, 0x90, 0x80, 0x80],
      [0],
    ]) {
      expect(() => analyzeBytes(bytes), throwsFormatException);
    }
    expect(analyzeBytes(utf8.encode('δοκιμή')).characters, 6);
  });
  test('C treats CRLF as a single line ending', () {
    expect(analyzeText('a\r\nb\rc\nd').lines, 4);
    expect(analyzeText('').lines, 1);
  });
}
