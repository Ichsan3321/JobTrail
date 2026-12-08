import 'dart:async';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jobtrail/data/document_pdf_transport.dart';
import 'package:jobtrail/data/jobtrail_repository.dart';
import 'package:jobtrail/data/jobtrail_store.dart';
import 'package:jobtrail/data/jobtrail_wire.dart';
import 'package:jobtrail/data/supabase_jobtrail_repository.dart';
import 'package:jobtrail/models/app_document.dart';
import 'package:jobtrail/screens/documents/documents_screen.dart';

const _docId = '20000000-0000-4000-8000-000000000001';
const _generation = '20000000-0000-4000-8000-000000000002';
const _newGeneration = '20000000-0000-4000-8000-000000000003';
const _instant = '2026-12-07T03:00:00Z';
final _pdf = Uint8List.fromList('%PDF-1.5 example'.codeUnits);
final _digest = sha256.convert(_pdf).toString();
final _document = AppDocument(
  id: _docId,
  title: 'Synthetic CV',
  category: DocumentCategory.cvResume,
  fileName: 'cv.pdf',
  version: '2',
  updatedAt: DateTime.parse(_instant),
  revision: 2,
);
final _file = PdfSelection('cv.pdf', _pdf);

WireObject _pointer({String generation = _generation}) => {
  'sha256': _digest,
  'bytes': _pdf.length,
  'generation': generation,
};

WireObject _snapshot({bool attached = true, int fileRevision = 2}) => {
  'entity_revision_version': 1,
  'reference_date': '2026-12-07',
  'reference_instant': _instant,
  'applications': [],
  'agendas': [],
  'history': [],
  'documents': [
    {
      'id': _docId,
      'title': _document.title,
      'category': 'cv_resume',
      'file_name': _document.fileName,
      'version': _document.version,
      'updated_at': _instant,
      'notes': '',
      'revision': 2,
    },
  ],
  'application_documents': [],
  'pdf_files': [
    if (attached)
      {'document_id': _docId, 'revision': fileRevision, ..._pointer()},
  ],
};

WireObject _committed() => {
  'state': 'committed',
  'updated_at': _instant,
  'document_id': _docId,
  'generation': _newGeneration,
  'revision': 3,
};

class _Transport implements DocumentPdfTransport {
  Future<void> Function(String, Uint8List)? onStage;
  Future<Uint8List> Function(String)? onRead;
  bool closed = false;

  @override
  Future<void> stage(String operationId, Uint8List pdf) async =>
      onStage?.call(operationId, pdf);

  @override
  Future<Uint8List> read(String documentId) async =>
      onRead == null ? _pdf : onRead!(documentId);

  @override
  void close() => closed = true;
}

Future<String> _uncertain(Future<DocumentReceipt> future) async {
  try {
    await future;
  } on PdfOperationUncertain catch (error) {
    expect(error.writeOutcomeUnknown, isTrue);
    return error.operationId;
  }
  throw StateError('Expected uncertainty');
}

void main() {
  test(
    'atomic catalog distinguishes a committed PDF from legacy metadata',
    () async {
      var attached = true;
      final repository = SupabaseDocumentPdfRepository(
        (name, _) async {
          expect(name, 'jobtrail_pdf_snapshot');
          return _snapshot(attached: attached);
        },
        isActive: () => true,
        transport: _Transport(),
      );
      final snapshot = await repository.loadSnapshot();
      expect(
        repository.fileFor(snapshot.documents.single)?.generation,
        _generation,
      );
      attached = false;
      final legacy = await repository.loadSnapshot();
      expect(repository.fileFor(legacy.documents.single), isNull);
    },
  );

  test(
    'catalog rejects a pointer not at the visible metadata revision',
    () async {
      final repository = SupabaseDocumentPdfRepository(
        (_, _) async => _snapshot(fileRevision: 3),
        isActive: () => true,
        transport: _Transport(),
      );
      await expectLater(
        repository.loadSnapshot(),
        throwsA(isA<RepositoryFailure>()),
      );
      expect(repository.fileFor(_document), isNull);
    },
  );

  test('reads exact bytes and rejects substitution after download', () async {
    var generation = _generation;
    final repository = SupabaseDocumentPdfRepository(
      (name, _) async => name == 'jobtrail_pdf_snapshot'
          ? _snapshot()
          : _pointer(generation: generation),
      isActive: () => true,
      transport: _Transport(),
    );
    await repository.loadSnapshot();
    final pointer = repository.fileFor(_document)!;
    expect(await repository.readFile(pointer), _pdf);
    generation = _newGeneration; // Same bytes under a different generation.
    await expectLater(
      repository.readFile(pointer),
      throwsA(isA<RepositoryFailure>()),
    );
  });

  test('account loss discards a late private download', () async {
    final pendingRead = Completer<Uint8List>();
    final transport = _Transport()..onRead = (_) => pendingRead.future;
    final repository = SupabaseDocumentPdfRepository(
      (_, _) async => _snapshot(),
      isActive: () => true,
      transport: transport,
    );
    await repository.loadSnapshot();
    final pointer = repository.fileFor(_document)!;
    final read = repository.readFile(pointer);
    final denied = expectLater(read, throwsA(isA<RepositoryFailure>()));
    repository.dispose();
    pendingRead.complete(_pdf);
    await denied;
    expect(transport.closed, isTrue);
    expect(repository.fileFor(_document), isNull);
  });

  test(
    'reserve pins immutable input and finalization uses one operation',
    () async {
      final calls = <String>[];
      late String operation;
      final transport = _Transport()
        ..onStage = (op, bytes) async {
          calls.add('stage');
          expect(op, operation);
          expect(bytes, _pdf);
        };
      final repository = SupabaseDocumentPdfRepository(
        (name, arguments) async {
          calls.add(name);
          if (name == 'jobtrail_pdf_reserve') {
            operation = arguments['p_operation']! as String;
            expect(arguments['p_document'], _docId);
            expect(arguments['p_expected_revision'], 2);
            expect(arguments['p_file_name'], 'cv.pdf');
            expect(arguments['p_sha256'], _digest);
            expect(arguments['p_bytes'], _pdf.length);
            return {'operation_id': operation, 'expires_at': _instant};
          }
          expect(arguments, {'p_operation': operation});
          return _committed();
        },
        isActive: () => true,
        transport: transport,
      );
      final receipt = await repository.savePdf(
        _document,
        SaveMode.update,
        _file,
        expectedRevision: 2,
      );
      expect(receipt.updatedAt, DateTime.parse(_instant));
      expect(receipt.revision, 3);
      expect(calls, ['jobtrail_pdf_reserve', 'stage', 'jobtrail_pdf_finalize']);
    },
  );

  test(
    'lost commit response recovers from the exact journal without a write',
    () async {
      late String operation;
      final calls = <String>[];
      final repository = SupabaseDocumentPdfRepository(
        (name, arguments) async {
          calls.add(name);
          if (name == 'jobtrail_pdf_reserve') {
            operation = arguments['p_operation']! as String;
            return {'operation_id': operation, 'expires_at': _instant};
          }
          expect(arguments, {'p_operation': operation});
          if (name == 'jobtrail_pdf_finalize')
            throw TimeoutException('lost response');
          return _committed();
        },
        isActive: () => true,
        transport: _Transport(),
      );
      expect(
        await _uncertain(
          repository.savePdf(
            _document,
            SaveMode.update,
            _file,
            expectedRevision: 2,
          ),
        ),
        operation,
      );
      final check = await repository.checkPdfOperation(operation);
      expect(check.receipt?.replayed, isTrue);
      expect(check.receipt?.updatedAt, DateTime.parse(_instant));
      expect(repository.pendingPdfOperation, isNull);
      expect(calls, [
        'jobtrail_pdf_reserve',
        'jobtrail_pdf_finalize',
        'jobtrail_pdf_operation',
      ]);
    },
  );

  test(
    'retry checks journal and never transfers a validated candidate again',
    () async {
      final calls = <String>[];
      late String operation;
      final transport = _Transport()
        ..onStage = (op, _) async {
          calls.add('stage');
          expect(op, operation);
          throw const RepositoryFailure(RepositoryIssue.network);
        };
      final repository = SupabaseDocumentPdfRepository(
        (name, arguments) async {
          calls.add(name);
          switch (name) {
            case 'jobtrail_pdf_reserve':
              operation = arguments['p_operation']! as String;
              return {'operation_id': operation, 'expires_at': _instant};
            case 'jobtrail_pdf_operation':
              expect(arguments, {'p_operation': operation});
              return {'state': 'validated'};
            default:
              expect(arguments, {'p_operation': operation});
              return _committed();
          }
        },
        isActive: () => true,
        transport: transport,
      );
      expect(
        await _uncertain(
          repository.savePdf(
            _document,
            SaveMode.update,
            _file,
            expectedRevision: 2,
          ),
        ),
        operation,
      );
      expect((await repository.checkPdfOperation(operation)).canResume, isTrue);
      final receipt = await repository.resumePdfOperation(operation);
      expect(receipt.revision, 3);
      expect(calls, [
        'jobtrail_pdf_reserve',
        'stage',
        'jobtrail_pdf_operation',
        'jobtrail_pdf_operation',
        'jobtrail_pdf_finalize',
      ]);
    },
  );

  test('confirmed stale revision preserves visible previous file', () async {
    final repository = SupabaseDocumentPdfRepository(
      (name, arguments) async => switch (name) {
        'jobtrail_pdf_snapshot' => _snapshot(),
        'jobtrail_pdf_reserve' => {
          'operation_id': arguments['p_operation'],
          'expires_at': _instant,
        },
        _ => {'state': 'failed', 'code': 'JT002'},
      },
      isActive: () => true,
      transport: _Transport(),
    );
    await repository.loadSnapshot();
    await expectLater(
      repository.savePdf(
        _document,
        SaveMode.update,
        _file,
        expectedRevision: 2,
      ),
      throwsA(
        isA<RepositoryFailure>().having(
          (failure) => failure.issue,
          'issue',
          RepositoryIssue.revisionConflict,
        ),
      ),
    );
    expect(repository.pendingPdfOperation, isNull);
    expect(repository.fileFor(_document)?.generation, _generation);
  });

  test(
    'worker transport pins JWT and refuses cacheable PDF responses',
    () async {
      final seen = <http.Request>[];
      final transport = WorkerDocumentPdfTransport(
        Uri.parse('https://cloud-pdf.example.test'),
        accessToken: () => 'synthetic-jwt',
        client: MockClient((request) async {
          seen.add(request);
          if (request.method == 'POST') return http.Response('', 204);
          return http.Response.bytes(
            _pdf,
            200,
            headers: {'content-type': 'application/pdf'},
          );
        }),
      );
      addTearDown(transport.close);
      await transport.stage(_generation, _pdf);
      await expectLater(
        transport.read(_docId),
        throwsA(isA<RepositoryFailure>()),
      );
      expect(seen.first.url.path, '/v1/documents/pdf/candidate');
      expect(seen.first.url.queryParameters, {'operation': _generation});
      expect(seen.first.bodyBytes, _pdf);
      expect(seen.last.url.path, '/v1/documents/$_docId/pdf');
      expect(
        seen.every(
          (request) =>
              request.headers['authorization'] == 'Bearer synthetic-jwt',
        ),
        isTrue,
      );
      expect(seen.every((request) => !request.followRedirects), isTrue);
    },
  );

  testWidgets('a reopened draft checks the journal before enabling resume', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final calls = <String>[];
    final repository = SupabaseDocumentPdfRepository(
      (name, arguments) async {
        calls.add(name);
        return switch (name) {
          'jobtrail_pdf_reserve' => {
            'operation_id': arguments['p_operation'],
            'expires_at': _instant,
          },
          'jobtrail_pdf_operation' => {'state': 'validated'},
          'jobtrail_pdf_snapshot' => {
            ..._snapshot(attached: false),
            'documents': [],
          },
          _ => throw StateError('Unexpected dispatch'),
        };
      },
      isActive: () => true,
      transport: _Transport()
        ..onStage = (operation, bytes) async {
          throw const RepositoryFailure(RepositoryIssue.network);
        },
    );
    await _uncertain(repository.savePdf(_document, SaveMode.create, _file));
    final store = JobTrailStore.connected(repository);
    addTearDown(store.dispose);
    await store.refresh();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: DocumentsScreen(store: store)),
      ),
    );
    await tester.tap(find.text('Tambah'));
    await tester.pumpAndSettle();
    expect(find.text('Synthetic CV'), findsOneWidget);
    final resume = find.byKey(const ValueKey('document-form-save'));
    expect(tester.widget<FilledButton>(resume).onPressed, isNull);
    final check = find.byKey(const ValueKey('document-pdf-check'));
    await tester.ensureVisible(check);
    await tester.tap(check);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(resume).onPressed, isNotNull);
    expect(
      calls.where((name) => name == 'jobtrail_pdf_operation'),
      hasLength(1),
    );
    expect(calls.where((name) => name == 'jobtrail_pdf_reserve'), hasLength(1));
    expect(calls, isNot(contains('jobtrail_pdf_finalize')));
  });

  test(
    'cloud capability is disabled by default and for the protected project',
    () {
      expect(
        WorkerDocumentPdfTransport.sandboxOrigin(
          Uri.parse('https://sandbox.supabase.co'),
        ),
        isNull,
      );
      expect(
        WorkerDocumentPdfTransport.sandboxOrigin(
          Uri.parse('https://ehzdmsdhdlqmicmwbnwh.supabase.co'),
        ),
        isNull,
      );
    },
  );
}
