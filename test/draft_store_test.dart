import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:keimenografos/draft_store.dart';

void main() {
  test('queued writes restore the latest complete Greek draft', () async {
    final temp = await Directory.systemTemp.createTemp('keimenografos-test-');
    try {
      final store = DraftStore(temp);
      await Future.wait([
        store.write('πρώτο.txt', 'Παλιό'),
        store.write('τελικό.txt', 'Νέο 🙂'),
      ]);
      expect(await store.read(), {'name': 'τελικό.txt', 'text': 'Νέο 🙂'});
      expect(await File('${temp.path}/draft.json.tmp').exists(), false);
    } finally {
      await temp.delete(recursive: true);
    }
  });
}
