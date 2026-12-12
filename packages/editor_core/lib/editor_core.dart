import 'dart:convert';
import 'dart:ffi';
import 'package:ffi/ffi.dart';

@Native<
  Int32 Function(
    Pointer<Uint8>,
    Size,
    Pointer<Uint32>,
    Pointer<Uint32>,
    Pointer<Uint32>,
  )
>(symbol: 'editor_analyze', assetId: 'package:editor_core/editor_core.dart')
external int _analyze(
  Pointer<Uint8> text,
  int length,
  Pointer<Uint32> characters,
  Pointer<Uint32> words,
  Pointer<Uint32> lines,
);

class TextStats {
  final int characters, words, lines;
  const TextStats(this.characters, this.words, this.lines);
}

/// Validates UTF-8 and counts Unicode scalar values using the bundled C core.
/// Throws FormatException for invalid UTF-8 or binary (NUL-containing) data.
TextStats analyzeBytes(List<int> bytes) {
  final data = calloc<Uint8>(bytes.length + 1);
  final counts = calloc<Uint32>(3);
  try {
    data.asTypedList(bytes.length).setAll(0, bytes);
    if (_analyze(data, bytes.length, counts, counts + 1, counts + 2) != 1) {
      throw const FormatException(
        'Το αρχείο πρέπει να είναι απλό κείμενο UTF-8.',
      );
    }
    return TextStats(counts[0], counts[1], counts[2]);
  } finally {
    calloc.free(data);
    calloc.free(counts);
  }
}

TextStats analyzeText(String text) => analyzeBytes(utf8.encode(text));
