import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../data/jobtrail_repository.dart';
import '../../models/app_document.dart';
import '../../widgets/app_button.dart';
import 'document_pdf.dart';

class DocumentReadingPane extends StatefulWidget {
  const DocumentReadingPane({
    super.key,
    required this.document,
    required this.repository,
    required this.linked,
    required this.canWrite,
    required this.isAuthorized,
    this.onEdit,
    this.onReplace,
    this.onDelete,
    this.onBack,
  });

  final AppDocument document;
  final DocumentBinaryRepository repository;
  final List<String> linked;
  final bool canWrite;
  final bool Function(DocumentFile) isAuthorized;
  final VoidCallback? onEdit;
  final VoidCallback? onReplace;
  final VoidCallback? onDelete;
  final VoidCallback? onBack;

  @override
  State<DocumentReadingPane> createState() => _DocumentReadingPaneState();
}

enum _ReaderAction { information, edit, replace, delete }

class _DocumentReadingPaneState extends State<DocumentReadingPane> {
  late Future<Uint8List>? _read;
  DocumentFile? _file;
  bool _downloading = false;
  bool _information = false;

  @override
  void initState() {
    super.initState();
    _file = widget.repository.fileFor(widget.document);
    _reload();
  }

  @override
  void didUpdateWidget(covariant DocumentReadingPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    final current = widget.repository.fileFor(widget.document);
    if (current != _file || oldWidget.repository != widget.repository) {
      _file = current;
      _reload();
    }
  }

  void _reload() {
    final file = _file;
    _read = file == null ? null : widget.repository.readFile(file);
    // The read can complete while the metadata detail is open.
    _read?.ignore();
  }

  Future<void> _download() async {
    final file = _file;
    if (file == null || _downloading || !widget.isAuthorized(file)) return;
    setState(() => _downloading = true);
    try {
      final bytes = await widget.repository.readFile(file);
      if (!mounted || !widget.isAuthorized(file)) return;
      final result = await saveDocumentPdf(file, bytes);
      if (mounted && (kIsWeb || result != null) && widget.isAuthorized(file)) {
        _message(kIsWeb ? 'Unduhan PDF dimulai.' : 'PDF disimpan.');
      }
    } catch (_) {
      if (mounted && widget.isAuthorized(file)) {
        _message('Unduhan gagal. Coba unduh lagi.');
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  void _message(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 76),
      ),
    );

  void _action(_ReaderAction action) {
    switch (action) {
      case _ReaderAction.information:
        setState(() => _information = !_information);
      case _ReaderAction.edit:
        widget.onEdit?.call();
      case _ReaderAction.replace:
        widget.onReplace?.call();
      case _ReaderAction.delete:
        widget.onDelete?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final doc = widget.document;
    final file = _file;
    return ColoredBox(
      color: AppPalette.of(context).white,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
            child: Row(
              children: [
                if (widget.onBack case final back?)
                  IconButton(
                    tooltip: 'Kembali ke dokumen',
                    onPressed: back,
                    icon: const Icon(Icons.arrow_back),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doc.title,
                        style: Theme.of(context).textTheme.titleMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        doc.fileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<_ReaderAction>(
                  tooltip: 'Tindakan dokumen',
                  icon: const Icon(Icons.more_horiz),
                  onSelected: _action,
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: _ReaderAction.information,
                      child: Text(
                        _information ? 'Kembali ke PDF' : 'Informasi dokumen',
                      ),
                    ),
                    if (widget.canWrite) ...[
                      const PopupMenuItem(
                        value: _ReaderAction.edit,
                        child: Text('Edit informasi'),
                      ),
                      PopupMenuItem(
                        value: _ReaderAction.replace,
                        child: Text(
                          file == null ? 'Lampirkan PDF' : 'Ganti file',
                        ),
                      ),
                      const PopupMenuDivider(),
                      PopupMenuItem(
                        value: _ReaderAction.delete,
                        child: Text(
                          'Hapus dokumen',
                          style: TextStyle(color: AppPalette.of(context).error),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Divider(height: 1, color: AppPalette.of(context).border),
          Expanded(
            child: _information
                ? ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Text(
                        'Informasi dokumen',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      Text(doc.fileName),
                      Text('${doc.category.label} · Versi ${doc.version}'),
                      if (file != null) Text('PDF · ${pdfSize(file.size)}'),
                      if (doc.notes.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(doc.notes),
                      ],
                      const Divider(height: 32),
                      Text(
                        'Lamaran terkait',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      if (widget.linked.isEmpty)
                        const Text('Belum tertaut ke lamaran.'),
                      for (final linked in widget.linked)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(linked),
                        ),
                    ],
                  )
                : file == null
                ? const DocumentPdfMessage(
                    icon: Icons.picture_as_pdf_outlined,
                    message: 'File belum dilampirkan. Informasi dokumen tetap tersedia.',
                  )
                : FutureBuilder<Uint8List>(
                    key: ValueKey(file),
                    future: _read,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const DocumentPdfLoading();
                      }
                      if (snapshot.data case final bytes?) {
                        return DocumentPdf(key: ValueKey(bytes), bytes: bytes);
                      }
                      return DocumentPdfMessage(
                        icon: Icons.cloud_off_outlined,
                        message: 'File belum dapat dimuat.',
                        onRetry: () => setState(_reload),
                      );
                    },
                  ),
          ),
          if (file != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: AppButton(
                  label: 'Unduh PDF',
                  icon: Icons.download_outlined,
                  onPressed: _download,
                  loadingLabel: _downloading ? 'Menyiapkan unduhan' : null,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
