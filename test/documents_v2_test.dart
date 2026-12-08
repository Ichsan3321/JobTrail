import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobtrail/data/jobtrail_repository.dart';
import 'package:jobtrail/data/jobtrail_store.dart';
import 'package:jobtrail/models/app_document.dart';
import 'package:jobtrail/screens/documents/documents_screen.dart';
import 'package:jobtrail/widgets/app_skeleton.dart';

import '../tool/offline_document_repository.dart';

final _cv = PdfSelection(
  'cv-nara.pdf',
  File('tool/fixtures/pdf/cv-nara.pdf').readAsBytesSync(),
);
final _portfolio = PdfSelection(
  'portofolio-riset.pdf',
  File('tool/fixtures/pdf/portofolio-riset.pdf').readAsBytesSync(),
);

AppDocument _doc(String id, String name) => AppDocument(
  id: id,
  title: 'Specimen $id',
  category: DocumentCategory.cvResume,
  fileName: name,
  version: '1.0',
  updatedAt: DateTime.utc(2026, 12, 5),
);

OfflineDocumentRepository _repository({
  bool linked = false,
  bool failReplacement = false,
}) => OfflineDocumentRepository(
  () => throw StateError('Set the test snapshot loader first'),
  documents: [
    _doc('cv', _cv.name),
    _doc('portfolio', _portfolio.name),
    _doc('legacy', 'lama.pdf'),
  ],
  files: {'cv': _cv, 'portfolio': _portfolio},
  isLinked: (id) => linked && id == 'cv',
  failReplacement: failReplacement,
);

Matcher _failure(RepositoryIssue issue) =>
    isA<RepositoryFailure>().having((error) => error.issue, 'issue', issue);

void main() {
  test('Replacement keeps the committed generation through failure and until publication', () async {
    final repo = _repository(failReplacement: true);
    addTearDown(repo.dispose);
    final docs = repo.publishDocuments();
    final cv = docs[0];
    final previous = repo.fileFor(cv)!;
    final unrelated = repo.fileFor(docs[1])!;
    expect(repo.fileFor(docs[2]), isNull);
    expect(await repo.readFile(previous), orderedEquals(_cv.bytes));

    await expectLater(
      repo.savePdf(cv, SaveMode.update, _portfolio, expectedRevision: 1),
      throwsA(_failure(RepositoryIssue.unexpected)),
    );
    expect(repo.fileFor(repo.publishDocuments().first), previous);
    expect(await repo.readFile(previous), orderedEquals(_cv.bytes));

    final receipt = await repo.savePdf(
      cv,
      SaveMode.update,
      _portfolio,
      expectedRevision: 1,
    );
    expect(receipt.revision, 2);
    expect(await repo.readFile(previous), orderedEquals(_cv.bytes));
    final fresh = repo.publishDocuments();
    final committed = repo.fileFor(fresh.first)!;
    expect(committed.generation, isNot(previous.generation));
    expect(committed.documentId, previous.documentId);
    expect(committed.name, _portfolio.name);
    expect(await repo.readFile(committed), orderedEquals(_portfolio.bytes));
    expect(repo.fileFor(cv), isNull);
    await expectLater(
      repo.readFile(previous),
      throwsA(_failure(RepositoryIssue.documentUnavailable)),
    );
    expect(repo.fileFor(fresh[1]), unrelated);
    expect(await repo.readFile(unrelated), orderedEquals(_portfolio.bytes));
  });

  test(
    'A second account and a disposed session cannot read a former generation',
    () async {
      final first = _repository(linked: true);
      final second = _repository();
      addTearDown(second.dispose);
      final document = first.publishDocuments().first;
      final file = first.fileFor(document)!;
      second.publishDocuments();
      expect(second.fileFor(document), isNull);
      await expectLater(
        second.readFile(file),
        throwsA(_failure(RepositoryIssue.documentUnavailable)),
      );
      await expectLater(
        first.deleteDocument(document.id, 1),
        throwsA(_failure(RepositoryIssue.documentInUse)),
      );
      first.dispose();
      expect(first.fileFor(document), isNull);
      await expectLater(
        first.readFile(file),
        throwsA(_failure(RepositoryIssue.authentication)),
      );
    },
  );

  test('Attachment creation is idempotent, revision guarded and never resurrects a deleted document', () async {
    final repo = _repository();
    addTearDown(repo.dispose);
    final document = _doc('new', _cv.name);
    expect(
      (await repo.savePdf(document, SaveMode.create, _cv)).replayed,
      isFalse,
    );
    expect(
      (await repo.savePdf(document, SaveMode.create, _cv)).replayed,
      isTrue,
    );
    final committed = repo.publishDocuments().last;
    final ref = repo.fileFor(committed)!;
    expect(await repo.readFile(ref), orderedEquals(_cv.bytes));
    await expectLater(
      repo.savePdf(committed, SaveMode.update, _portfolio, expectedRevision: 5),
      throwsA(_failure(RepositoryIssue.revisionConflict)),
    );
    final edited = await repo.saveDocument(
      committed,
      SaveMode.update,
      expectedRevision: 1,
    );
    expect(edited.revision, 2);
    expect(repo.fileFor(repo.publishDocuments().last), ref);
    await repo.deleteDocument(document.id, 2);
    await expectLater(
      repo.savePdf(document, SaveMode.create, _cv),
      throwsA(_failure(RepositoryIssue.createConflict)),
    );
    expect(repo.publishDocuments().any((doc) => doc.id == 'new'), isFalse);
  });

  testWidgets(
    'Narrow binary catalog keeps its snapshot on refresh and protects draft dismissal',
    (tester) async {
      tester.view.physicalSize = const Size(320, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = _repository();
      final first = Completer<JobTrailSnapshot>();
      final next = Completer<JobTrailSnapshot>();
      repo.read = () => first.future;
      final store = JobTrailStore.connected(repo);
      addTearDown(store.dispose);
      unawaited(store.refresh());
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: DocumentsScreen(store: store),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(AppSkeleton), findsOneWidget);
      final date = DateTime.utc(2026, 12, 5);
      final snapshot = JobTrailSnapshot(
        referenceDate: date,
        referenceInstantUtc: date,
        applications: [],
        agendas: [],
        documents: [repo.publishDocuments().last],
        history: [],
        applicationRevisions: {},
        hasEntityRevisions: true,
      );
      first.complete(snapshot);
      await tester.pumpAndSettle();
      expect(find.text('Tanpa file'), findsOneWidget);
      repo.read = () => next.future;
      unawaited(store.refresh());
      await tester.pump();
      expect(find.text('Tanpa file'), findsOneWidget);
      expect(find.byType(AppSkeleton), findsNothing);
      next.complete(snapshot);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tambah'));
      await tester.pumpAndSettle();
      expect(find.text('Pilih PDF'), findsOneWidget);
      expect(tester.getRect(find.byType(Form)).bottom, closeTo(852, 30));
      final title = find.byType(TextFormField).first;
      await tester.enterText(title, 'Draft PDF');
      await tester.ensureVisible(find.text('Simpan dokumen'));
      await tester.tap(find.text('Simpan dokumen'));
      await tester.pumpAndSettle();
      expect(find.text('Pilih file PDF sebelum menyimpan.'), findsOneWidget);
      await tester.ensureVisible(find.text('Batal'));
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(find.text('Buang perubahan?'), findsOneWidget);
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.text('Buang perubahan?'), findsOneWidget);
      await tester.tap(find.text('Lanjut mengedit'));
      await tester.pumpAndSettle();
      expect(find.text('Draft PDF'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
