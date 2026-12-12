import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show AppExitResponse, instantiateImageCodec;
import 'package:editor_core/editor_core.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:path_provider/path_provider.dart';
import 'draft_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KeimenografosApp());
}

class KeimenografosApp extends StatelessWidget {
  final DraftStore? draftStore;
  const KeimenografosApp({super.key, this.draftStore});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Κειμενογράφος',
    debugShowCheckedModeBanner: false,
    locale: const Locale('el'),
    supportedLocales: const [Locale('el'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff55334e)),
      scaffoldBackgroundColor: const Color(0xffd6e0e3),
    ),
    home: EditorPage(draftStore: draftStore),
  );
}

class EditorPage extends StatefulWidget {
  final DraftStore? draftStore;
  const EditorPage({super.key, this.draftStore});
  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> with WidgetsBindingObserver {
  final _text = TextEditingController();
  final _name = TextEditingController(text: 'Κείμενο.txt');
  final _query = TextEditingController();
  final _focus = FocusNode();
  final _undo = UndoHistoryController();
  DraftStore? _store;
  Timer? _timer;
  Uint8List? _photo;
  TextStats _stats = const TextStats(0, 0, 1);
  bool _dirty = false, _loading = true, _busy = false, _findVisible = false;
  double _fontSize = 18;
  String _status = 'Έτοιμο', _findStatus = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadDraft();
  }

  Future<void> _loadDraft() async {
    try {
      _store =
          widget.draftStore ??
          DraftStore(await getApplicationSupportDirectory());
      final draft = await _store!.read();
      if (!mounted) return;
      if (draft != null) {
        final text = draft['text'] as String;
        final stats = analyzeText(text);
        _text.text = text;
        _name.text = draft['name'] as String;
        _lastText = text;
        _lastName = _name.text;
        _stats = stats;
        _dirty = text.isNotEmpty;
        _status = 'Επαναφορά προχείρου';
      }
    } catch (_) {
      _status = 'Δεν ήταν δυνατή η επαναφορά προχείρου';
    }
    if (!mounted) return;
    _text.addListener(_changed);
    _name.addListener(_changed);
    setState(() => _loading = false);
  }

  void _changed() {
    if (_loading) return;
    // Selection/composing changes are not document edits.
    if (_text.text == _lastText && _name.text == _lastName) return;
    _lastText = _text.text;
    _lastName = _name.text;
    TextStats stats;
    try {
      stats = analyzeText(_text.text);
    } catch (_) {
      stats = _stats;
    }
    setState(() {
      _dirty = true;
      _stats = stats;
      _status = 'Αποθήκευση προχείρου…';
    });
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 400), _persist);
  }

  String _lastText = '', _lastName = 'Κείμενο.txt';
  Future<void> _persist() async {
    _timer?.cancel();
    if (_store == null) return;
    final text = _text.text, name = _name.text;
    try {
      await _store!.write(name, text);
      if (mounted && _text.text == text && _name.text == name) {
        setState(() => _status = 'Πρόχειρο στη συσκευή');
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _status = 'Το πρόχειρο δεν αποθηκεύτηκε. Αποθήκευσε σε αρχείο.',
        );
      }
    }
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _canReplace() async {
    if (!_dirty || _text.text.isEmpty) return true;
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Μη αποθηκευμένες αλλαγές'),
            content: const Text(
              'Το τρέχον κείμενο θα αντικατασταθεί. Αποθήκευσέ το πρώτα σε αρχείο αν θέλεις να το κρατήσεις.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Ακύρωση'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Απόρριψη αλλαγών'),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _replace(String name, String text) {
    _text.removeListener(_changed);
    _name.removeListener(_changed);
    _text.text = text;
    _name.text = name;
    _lastText = text;
    _lastName = name;
    _text.addListener(_changed);
    _name.addListener(_changed);
    setState(() {
      _dirty = false;
      _stats = analyzeText(text);
      _findStatus = '';
    });
    _persist();
    _focus.requestFocus();
  }

  Future<void> _new() async {
    if (await _canReplace() && mounted) _replace('Κείμενο.txt', '');
  }

  Future<void> _open() async {
    setState(() => _busy = true);
    try {
      final file = await FilePicker.pickFile();
      if (file == null || !mounted) return;
      if ((await file.length() ?? 0) > 20 * 1024 * 1024) {
        _message('Το αρχείο ξεπερνά τα 20 MB.');
        return;
      }
      final bytes = await file.readAsBytes();
      analyzeBytes(bytes);
      final text = utf8.decode(bytes);
      if (await _canReplace() && mounted) _replace(file.name, text);
    } on FormatException {
      _message('Επίλεξε απλό κείμενο UTF-8.');
    } catch (_) {
      _message('Το αρχείο δεν μπόρεσε να ανοιχτεί.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    var name = _name.text.trim().replaceAll(
      RegExp(r'[<>:"/\\|?*\x00-\x1f]'),
      '_',
    );
    if (name.isEmpty) name = 'Κείμενο.txt';
    if (!RegExp(r'\.[a-zA-Z0-9]+$').hasMatch(name)) name += '.txt';
    final snapshot = _text.text;
    setState(() => _busy = true);
    try {
      final bytes = Uint8List.fromList(utf8.encode(snapshot));
      analyzeBytes(bytes);
      final saved = await FilePicker.saveFile(
        fileName: name,
        bytes: bytes,
        mimeType: 'text/plain',
        dialogTitle: 'Αποθήκευση κειμένου',
      );
      if (saved != null && mounted) {
        _name.text = name;
        setState(() => _dirty = _text.text != snapshot);
        await _persist();
        _message('Το κείμενο αποθηκεύτηκε.');
      }
    } catch (_) {
      _message(
        'Η αποθήκευση δεν ολοκληρώθηκε. Το κείμενό σου παραμένει ανοιχτό.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _choosePhoto() async {
    setState(() => _busy = true);
    try {
      final file = await FilePicker.pickFile(type: FileType.image);
      if (file == null || !mounted) return;
      if ((await file.length() ?? 0) > 20 * 1024 * 1024) {
        _message('Επίλεξε εικόνα μέχρι 20 MB.');
        return;
      }
      final bytes = await file.readAsBytes();
      final codec = await instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      frame.image.dispose();
      codec.dispose();
      if (mounted) setState(() => _photo = bytes);
    } catch (_) {
      _message('Η εικόνα δεν μπόρεσε να ανοιχτεί.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _find() {
    if (_query.text.isEmpty) return;
    final matches = RegExp(
      RegExp.escape(_query.text),
      caseSensitive: false,
      unicode: true,
    ).allMatches(_text.text).toList();
    if (matches.isEmpty) {
      setState(() => _findStatus = 'Δεν βρέθηκε.');
      return;
    }
    final match = matches.firstWhere(
      (m) => m.start >= _text.selection.end,
      orElse: () => matches.first,
    );
    _text.selection = TextSelection(
      baseOffset: match.start,
      extentOffset: match.end,
    );
    _focus.requestFocus();
    setState(
      () => _findStatus = '${matches.indexOf(match) + 1} από ${matches.length}',
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _persist();
    }
  }

  @override
  Future<AppExitResponse> didRequestAppExit() async {
    await _persist();
    return await _canReplace() ? AppExitResponse.exit : AppExitResponse.cancel;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _text.dispose();
    _name.dispose();
    _query.dispose();
    _focus.dispose();
    _undo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mobile = MediaQuery.sizeOf(context).width < 760;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): () =>
            _busy ? null : _save(),
        const SingleActivator(LogicalKeyboardKey.keyS, meta: true): () =>
            _busy ? null : _save(),
        const SingleActivator(LogicalKeyboardKey.keyO, control: true): () =>
            _busy ? null : _open(),
        const SingleActivator(LogicalKeyboardKey.keyO, meta: true): () =>
            _busy ? null : _open(),
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () =>
            setState(() => _findVisible = !_findVisible),
        const SingleActivator(LogicalKeyboardKey.keyF, meta: true): () =>
            setState(() => _findVisible = !_findVisible),
      },
      child: PopScope(
        canPop: !_dirty,
        onPopInvokedWithResult: (didPop, result) async {
          if (!didPop && await _canReplace()) {
            await _persist();
            if (Platform.isAndroid) SystemNavigator.pop();
          }
        },
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: const Color(0xfff6f5f8),
            title: const Text(
              'Κειμενογράφος',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
            ),
            actions: [
              IconButton(
                tooltip: 'Νέο',
                onPressed: _busy || _loading ? null : _new,
                icon: const Icon(Icons.note_add_outlined),
              ),
              IconButton(
                tooltip: 'Άνοιγμα',
                onPressed: _busy || _loading ? null : _open,
                icon: const Icon(Icons.folder_open),
              ),
              IconButton(
                tooltip: 'Αποθήκευση',
                onPressed: _busy || _loading ? null : _save,
                icon: const Icon(Icons.save_outlined),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: Stack(
            fit: StackFit.expand,
            children: [
              if (_photo == null)
                Image.asset(
                  'assets/background.png',
                  fit: BoxFit.cover,
                  alignment: mobile ? const Alignment(.5, 0) : Alignment.center,
                )
              else
                Image.memory(_photo!, fit: BoxFit.cover),
              SafeArea(
                child: Padding(
                  padding: EdgeInsets.all(mobile ? 12 : 28),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: mobile ? double.infinity : 690,
                      ),
                      child: Card(
                        margin: EdgeInsets.zero,
                        color: Colors.white.withValues(alpha: .90),
                        elevation: 2,
                        child: Padding(
                          padding: EdgeInsets.all(mobile ? 14 : 22),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _name,
                                      enabled: !_loading,
                                      decoration: const InputDecoration(
                                        labelText: 'Όνομα αρχείου',
                                        border: InputBorder.none,
                                        isDense: true,
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    _dirty
                                        ? Icons.edit_outlined
                                        : Icons.check_circle_outline,
                                    size: 18,
                                    color: const Color(0xff68566e),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 4,
                                runSpacing: 2,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  IconButton(
                                    tooltip: 'Αναίρεση',
                                    onPressed: () => _undo.undo(),
                                    icon: const Icon(Icons.undo, size: 20),
                                  ),
                                  IconButton(
                                    tooltip: 'Επανάληψη',
                                    onPressed: () => _undo.redo(),
                                    icon: const Icon(Icons.redo, size: 20),
                                  ),
                                  IconButton(
                                    tooltip: 'Εύρεση',
                                    onPressed: () => setState(
                                      () => _findVisible = !_findVisible,
                                    ),
                                    icon: const Icon(Icons.search, size: 20),
                                  ),
                                  DropdownButton<double>(
                                    value: _fontSize,
                                    underline: const SizedBox(),
                                    items: [16, 18, 20, 24, 28]
                                        .map(
                                          (s) => DropdownMenuItem(
                                            value: s.toDouble(),
                                            child: Text('$s px'),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (s) =>
                                        setState(() => _fontSize = s!),
                                  ),
                                  TextButton.icon(
                                    onPressed: _busy ? null : _choosePhoto,
                                    icon: const Icon(
                                      Icons.image_outlined,
                                      size: 18,
                                    ),
                                    label: const Text('Φωτογραφία'),
                                  ),
                                  if (_photo != null)
                                    IconButton(
                                      tooltip: 'Προεπιλεγμένο φόντο',
                                      onPressed: () =>
                                          setState(() => _photo = null),
                                      icon: const Icon(Icons.restore),
                                    ),
                                ],
                              ),
                              if (_findVisible)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: _query,
                                          onSubmitted: (_) => _find(),
                                          decoration: InputDecoration(
                                            labelText: 'Εύρεση στο κείμενο',
                                            helperText: _findStatus.isEmpty
                                                ? null
                                                : _findStatus,
                                            isDense: true,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Επόμενο αποτέλεσμα',
                                        onPressed: _find,
                                        icon: const Icon(Icons.search),
                                      ),
                                      IconButton(
                                        tooltip: 'Κλείσιμο εύρεσης',
                                        onPressed: () => setState(
                                          () => _findVisible = false,
                                        ),
                                        icon: const Icon(Icons.close),
                                      ),
                                    ],
                                  ),
                                ),
                              const Divider(height: 16),
                              Expanded(
                                child: _loading
                                    ? const Center(
                                        child: CircularProgressIndicator(),
                                      )
                                    : TextField(
                                        key: const Key('document'),
                                        controller: _text,
                                        focusNode: _focus,
                                        undoController: _undo,
                                        expands: true,
                                        minLines: null,
                                        maxLines: null,
                                        textAlignVertical:
                                            TextAlignVertical.top,
                                        keyboardType: TextInputType.multiline,
                                        textCapitalization:
                                            TextCapitalization.sentences,
                                        style: TextStyle(
                                          fontSize: _fontSize,
                                          height: 1.75,
                                          color: const Color(0xff30283b),
                                        ),
                                        decoration: const InputDecoration(
                                          hintText: 'Ξεκίνα να γράφεις…',
                                          border: InputBorder.none,
                                          contentPadding: EdgeInsets.symmetric(
                                            vertical: 8,
                                          ),
                                        ),
                                      ),
                              ),
                              const Divider(height: 16),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  '${_stats.words} λέξεις · ${_stats.characters} χαρακτήρες · ${_stats.lines} γραμμές',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Color(0xff68566e),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  _status,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xff68566e),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (_busy)
                const Align(
                  alignment: Alignment.topCenter,
                  child: LinearProgressIndicator(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
