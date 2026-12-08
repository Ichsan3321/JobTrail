import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'jobtrail_repository.dart';

/// A per-session client for JobTrail's private PDF worker.
abstract interface class DocumentPdfTransport {
  Future<void> stage(String operationId, Uint8List pdf);
  Future<Uint8List> read(String documentId);
  void close();
}

class WorkerDocumentPdfTransport implements DocumentPdfTransport {
  WorkerDocumentPdfTransport(
    this.origin, {
    required this.accessToken,
    required this._client,
  });

  final Uri origin;
  final String? Function() accessToken;
  final http.Client _client;
  final _closed = Completer<void>();

  static Uri? sandboxOrigin(Uri? project) {
    const sandbox = String.fromEnvironment('JOBTRAIL_PDF_SANDBOX_REF');
    if (!const bool.fromEnvironment('JOBTRAIL_EXPERIMENTAL_CLOUD_PDF') ||
        !RegExp(r'^[a-z0-9]{20}$').hasMatch(sandbox) ||
        sandbox == 'ehzdmsdhdlqmicmwbnwh' ||
        project?.host != '$sandbox.supabase.co') {
      return null;
    }
    final origin = Uri.tryParse(
      const String.fromEnvironment('JOBTRAIL_PDF_WORKER_ORIGIN'),
    );
    if (origin == null ||
        origin.scheme != 'https' ||
        origin.host.isEmpty ||
        origin.userInfo.isNotEmpty ||
        origin.hasQuery ||
        origin.hasFragment ||
        (origin.path.isNotEmpty && origin.path != '/')) {
      return null;
    }
    return origin;
  }

  Future<T> _request<T>(
    String method,
    Uri uri,
    Future<T> Function(http.StreamedResponse) consume, {
    Uint8List? body,
  }) async {
    final token = accessToken();
    if (_closed.isCompleted || token == null || token.isEmpty) {
      throw const RepositoryFailure(RepositoryIssue.authentication);
    }
    final timeout = Completer<void>();
    final timer = Timer(const Duration(seconds: 45), timeout.complete);
    final request =
        http.AbortableRequest(
            method,
            uri,
            abortTrigger: Future.any([timeout.future, _closed.future]),
          )
          ..followRedirects = false
          ..maxRedirects = 0
          ..headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/pdf';
      request.bodyBytes = body;
    }
    try {
      final result = await _client.send(request).then(consume);
      if (_closed.isCompleted || accessToken() == null) {
        throw const RepositoryFailure(RepositoryIssue.authentication);
      }
      return result;
    } on RepositoryFailure {
      rethrow;
    } catch (_) {
      throw const RepositoryFailure(RepositoryIssue.network);
    } finally {
      timer.cancel();
    }
  }

  Future<Never> _failed(http.StreamedResponse response) async {
    // No error payload from the worker is needed in Flutter.
    await response.stream.listen(null).cancel();
    throw RepositoryFailure(switch (response.statusCode) {
      401 => RepositoryIssue.authentication,
      403 => RepositoryIssue.forbidden,
      404 => RepositoryIssue.documentUnavailable,
      413 || 415 || 422 => RepositoryIssue.validation,
      409 || 429 => RepositoryIssue.busy,
      _ => RepositoryIssue.network,
    });
  }

  @override
  Future<void> stage(String operationId, Uint8List pdf) => _request(
    'POST',
    origin.replace(
      path: '/v1/documents/pdf/candidate',
      queryParameters: {'operation': operationId},
    ),
    (response) async {
      if (response.statusCode != 204) await _failed(response);
      await response.stream.listen(null).cancel();
    },
    body: pdf,
  );

  @override
  Future<Uint8List> read(String documentId) => _request(
    'GET',
    origin.replace(path: '/v1/documents/$documentId/pdf'),
    (response) async {
      if (response.statusCode != 200) await _failed(response);
      final mime = response.headers['content-type']?.split(';').first.trim();
      final cacheControl = response.headers['cache-control']
          ?.toLowerCase()
          .split(',')
          .map((value) => value.trim());
      if (mime != 'application/pdf' ||
          !(cacheControl?.contains('no-store') ?? false) ||
          (response.contentLength ?? 0) > PdfSelection.maxBytes) {
        await response.stream.listen(null).cancel();
        throw const RepositoryFailure(RepositoryIssue.documentUnavailable);
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response.stream) {
        if (bytes.length + chunk.length > PdfSelection.maxBytes) {
          throw const RepositoryFailure(RepositoryIssue.documentUnavailable);
        }
        bytes.add(chunk);
      }
      return bytes.takeBytes();
    },
  );

  @override
  void close() {
    if (_closed.isCompleted) return;
    _closed.complete();
    _client.close();
  }
}
