@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobtrail/data/jobtrail_store.dart';
import 'package:jobtrail/screens/documents/documents_screen.dart';

@JS('Event')
extension type _Event._(JSObject _) implements JSObject {
  external factory _Event(String type, _EventOptions options);
}

extension type _EventOptions._(JSObject _) implements JSObject {
  external factory _EventOptions({bool cancelable});
}

@JS('window.dispatchEvent')
external bool _dispatchEvent(_Event event);

bool _blocksUnload() =>
    !_dispatchEvent(_Event('beforeunload', _EventOptions(cancelable: true)));

Future<void> _tap(WidgetTester tester, Finder button) async {
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('document beforeunload tracks the live draft and modal scope', (
    tester,
  ) async {
    final store = JobTrailStore.empty();
    addTearDown(store.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: DocumentsScreen(store: store)),
      ),
    );
    final add = find.byKey(const ValueKey('documents-add'));
    final title = find.byType(TextFormField).first;

    expect(_blocksUnload(), isFalse);
    await _tap(tester, add);
    expect(_blocksUnload(), isFalse);
    await tester.enterText(title, 'Unsaved metadata');
    expect(_blocksUnload(), isTrue);
    await tester.enterText(title, '');
    expect(_blocksUnload(), isFalse);

    await tester.enterText(title, 'Unsaved metadata');
    await _tap(tester, find.text('Batal'));
    expect(_blocksUnload(), isTrue);
    await _tap(tester, find.text('Lanjut mengedit'));
    expect(_blocksUnload(), isTrue);
    await _tap(tester, find.text('Batal'));
    await _tap(tester, find.text('Buang perubahan'));
    expect(_blocksUnload(), isFalse);

    await _tap(tester, add);
    await tester.enterText(title, 'Saved metadata');
    await tester.enterText(find.byType(TextFormField).at(1), 'cv.pdf');
    expect(_blocksUnload(), isTrue);
    await _tap(tester, find.byKey(const ValueKey('document-form-save')));
    expect(_blocksUnload(), isFalse);
    expect(store.documents.single.title, 'Saved metadata');

    await _tap(tester, add);
    await tester.enterText(title, 'Draft from departing account');
    expect(_blocksUnload(), isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(_blocksUnload(), isFalse);
  });
}
