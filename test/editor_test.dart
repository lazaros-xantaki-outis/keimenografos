import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keimenografos/main.dart';
import 'package:keimenografos/draft_store.dart';

void main() {
  for (final width in [390.0, 1200.0]) {
    testWidgets(
      'native editor at width $width restores draft and protects edits',
      (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final temp = (await tester.runAsync(
          () => Directory.systemTemp.createTemp('editor-widget-'),
        ))!;
        final store = DraftStore(temp);
        await tester.runAsync(() => store.write('Δοκιμή.txt', 'Γεια σου 🙂'));
        await tester.runAsync(() async {
          await tester.pumpWidget(KeimenografosApp(draftStore: store));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
        expect(find.text('Γεια σου 🙂'), findsOneWidget);
        expect(find.byType(Image), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.runAsync(() async {
          await tester.enterText(
            find.byKey(const Key('document')),
            'Νέα ιστορία 🙂',
          );
          await Future<void>.delayed(const Duration(milliseconds: 650));
        });
        await tester.pump();
        expect((await tester.runAsync(store.read))!['text'], 'Νέα ιστορία 🙂');
        await tester.tap(find.byTooltip('Νέο'));
        await tester.pumpAndSettle();
        expect(find.text('Μη αποθηκευμένες αλλαγές'), findsOneWidget);
        await tester.tap(find.text('Ακύρωση'));
        await tester.pumpAndSettle();
        expect(find.text('Νέα ιστορία 🙂'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        await tester.runAsync(() => temp.delete(recursive: true));
      },
    );
  }
}
