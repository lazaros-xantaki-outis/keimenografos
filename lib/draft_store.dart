import 'dart:convert';
import 'dart:io';

/// Serializes draft writes so an older delayed write cannot overwrite new text.
class DraftStore {
  final Directory directory;
  Future<void> _pending = Future.value();
  DraftStore(this.directory);
  File get _file => File('${directory.path}/draft.json');
  Future<Map<String, dynamic>?> read() async {
    if (!await _file.exists()) return null;
    final value = jsonDecode(await _file.readAsString());
    if (value is! Map<String, dynamic> ||
        value['text'] is! String ||
        value['name'] is! String) {
      throw const FormatException('Invalid draft');
    }
    return value;
  }

  Future<void> write(String name, String text) {
    final snapshot = jsonEncode({'name': name, 'text': text});
    final next = _pending.then((_) async {
      await directory.create(recursive: true);
      final temp = File('${_file.path}.tmp');
      await temp.writeAsString(snapshot, flush: true);
      await temp.rename(_file.path);
    });
    _pending = next.catchError((Object _) {});
    return next;
  }
}
