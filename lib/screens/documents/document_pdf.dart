import 'dart:math' as math;

import 'dart:typed_data' show BytesBuilder;

import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_motion.dart';
import '../../data/jobtrail_repository.dart';
import '../../widgets/app_skeleton.dart';

const _pdfType = 'application/pdf';
const _oversize = 'Ukuran PDF melebihi 10 MB. Pilih file yang lebih kecil.';
const _invalidPdf =
    'PDF tidak dapat dibuka. Pilih PDF yang utuh dan tidak terkunci.';

String pdfSize(int bytes) => bytes >= 1000000
    ? '${(bytes / 1000000).toStringAsFixed(1)} MB'
    : '${math.max(1, (bytes / 1000).ceil())} KB';

Future<PdfSelection?> pickDocumentPdf() async {
  final file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: const ['pdf'],
  );
  if (file == null) return null;
  try {
    return await _readPickedPdf(file);
  } finally {
    // Android's picker imports a private cache copy. The demo keeps only the
    // validated bytes and no longer needs the plugin's copy.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      await FilePicker.clearTemporaryFiles();
    }
  }
}

Future<PdfSelection> _readPickedPdf(PlatformFile file) async {
  final length = await file.length();
  if (length != null && length > PdfSelection.maxBytes) {
    throw const FormatException(_oversize);
  }
  final chunks = BytesBuilder(copy: false);
  await for (final chunk in file.readAsByteStream()) {
    if (chunks.length + chunk.length > PdfSelection.maxBytes) {
      throw const FormatException(_oversize);
    }
    chunks.add(chunk);
  }
  final bytes = chunks.takeBytes();
  if (bytes.length < 5 || String.fromCharCodes(bytes.take(5)) != '%PDF-') {
    throw const FormatException(
      'File ini bukan PDF. Pilih file berformat PDF.',
    );
  }
  try {
    await pdfrxFlutterInitialize();
    final pdf = await PdfDocument.openData(bytes, sourceName: newRecordId());
    try {
      if (pdf.pages.isEmpty || pdf.isEncrypted) {
        throw const FormatException(_invalidPdf);
      }
    } finally {
      await pdf.dispose();
    }
  } catch (_) {
    throw const FormatException(_invalidPdf);
  }
  return PdfSelection(_downloadName(file.name), bytes);
}

String _downloadName(String name) {
  final clean = name
      .replaceAll(RegExp(r'[\x00-\x1f\x7f/\\\u202a-\u202e\u2066-\u2069]'), '_')
      .trim();
  if (clean.isEmpty || clean == '.' || clean == '..') return 'dokumen.pdf';
  return clean.toLowerCase().endsWith('.pdf') ? clean : '$clean.pdf';
}

Future<Uri?> saveDocumentPdf(DocumentFile file, Uint8List bytes) =>
    FilePicker.saveFile(
      fileName: _downloadName(file.name),
      bytes: bytes,
      mimeType: _pdfType,
    );

/// The source identity belongs to one viewer and is never shared across
/// accounts, attachments or attempts.
class DocumentPdf extends StatefulWidget {
  const DocumentPdf({super.key, required this.bytes});

  final Uint8List bytes;

  @override
  State<DocumentPdf> createState() => _DocumentPdfState();
}

class _DocumentPdfState extends State<DocumentPdf> {
  late PdfViewerController _controller;
  late String _source;
  int _page = 1;
  int _pages = 0;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    _controller = PdfViewerController();
    _source = newRecordId();
    _page = 1;
    _pages = 0;
  }

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.duration(context, AppMotion.expansion);
    final ready = _pages > 0 && _controller.isReady;
    final source = _source;
    return Column(
      children: [
        Material(
          color: AppPalette.of(context).surface,
          child: IconButtonTheme(
            data: const IconButtonThemeData(
              style: ButtonStyle(
                minimumSize: WidgetStatePropertyAll(Size(48, 48)),
              ),
            ),
            child: Wrap(
              runAlignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.center,
              children: [
                IconButton(
                  tooltip: 'Halaman sebelumnya',
                  onPressed: ready && _page > 1
                      ? () => _controller.goToPage(
                          pageNumber: _page - 1,
                          duration: duration,
                        )
                      : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Semantics(
                  liveRegion: true,
                  label: ready
                      ? 'Halaman $_page dari $_pages'
                      : 'Jumlah halaman belum tersedia',
                  excludeSemantics: true,
                  child: Text(ready ? '$_page / $_pages' : '–'),
                ),
                IconButton(
                  tooltip: 'Halaman berikutnya',
                  onPressed: ready && _page < _pages
                      ? () => _controller.goToPage(
                          pageNumber: _page + 1,
                          duration: duration,
                        )
                      : null,
                  icon: const Icon(Icons.chevron_right),
                ),
                IconButton(
                  tooltip: 'Perkecil',
                  onPressed: ready
                      ? () => _controller.zoomDown(duration: duration)
                      : null,
                  icon: const Icon(Icons.zoom_out),
                ),
                IconButton(
                  tooltip: 'Perbesar',
                  onPressed: ready
                      ? () => _controller.zoomUp(duration: duration)
                      : null,
                  icon: const Icon(Icons.zoom_in),
                ),
                IconButton(
                  tooltip: 'Sesuaikan lebar',
                  onPressed: ready
                      ? () {
                          final width = _controller.calcMatrixFitWidthForPage(
                            pageNumber: _page,
                          );
                          if (width != null) {
                            _controller.goTo(width, duration: duration);
                          }
                        }
                      : null,
                  icon: const Icon(Icons.fit_screen_outlined),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: PdfViewer.data(
            widget.bytes,
            key: ValueKey(source),
            sourceName: source,
            controller: _controller,
            params: PdfViewerParams(
              margin: 12,
              backgroundColor: AppPalette.of(context).surfaceLow,
              pageDropShadow: BoxShadow(
                color: AppPalette.of(context).border,
                blurRadius: 5,
                offset: Offset(0, 2),
              ),
              maxImageBytesCachedOnMemory: 32 * 1024 * 1024,
              onViewerReady: (document, _) {
                if (mounted && source == _source) {
                  setState(() => _pages = document.pages.length);
                }
              },
              onPageChanged: (number) {
                if (mounted &&
                    source == _source &&
                    number != null &&
                    number != _page) {
                  setState(() => _page = number);
                }
              },
              loadingBannerBuilder: (_, _, _) => const DocumentPdfLoading(),
              errorBannerBuilder: (_, _, _, _) => DocumentPdfMessage(
                icon: Icons.broken_image_outlined,
                message: _invalidPdf,
                onRetry: () => setState(_reset),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class DocumentPdfLoading extends StatelessWidget {
  const DocumentPdfLoading({super.key});

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppPalette.of(context).fallbackSurface,
    child: Center(
      child: FractionallySizedBox(
        widthFactor: .76,
        heightFactor: .78,
        child: AppSkeleton(
          label: 'Memuat halaman PDF',
          child: AppSkeletonShape(height: double.infinity, radius: 4),
        ),
      ),
    ),
  );
}

class DocumentPdfMessage extends StatelessWidget {
  const DocumentPdfMessage({
    super.key,
    required this.icon,
    required this.message,
    this.onRetry,
  });

  final IconData icon;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppPalette.of(context).gray, size: 32),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    ),
  );
}

class DocumentThumbnail extends StatefulWidget {
  const DocumentThumbnail({super.key, this.read});

  final Future<Uint8List> Function()? read;

  @override
  State<DocumentThumbnail> createState() => _DocumentThumbnailState();
}

class _DocumentThumbnailState extends State<DocumentThumbnail> {
  ui.Image? _image;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    if (widget.read != null) {
      _loading = true;
      _render();
    }
  }

  Future<void> _render() async {
    ui.Image? image;
    try {
      final bytes = await widget.read!();
      if (!mounted) return;
      await pdfrxFlutterInitialize();
      if (!mounted) return;
      final pdf = await PdfDocument.openData(bytes, sourceName: newRecordId());
      try {
        if (mounted && pdf.pages.isNotEmpty) {
          final page = pdf.pages.first;
          final scale = 144 / math.max(page.width, page.height);
          image = await page.renderForDisplay(
            fullWidth: math.max(1, page.width * scale),
            fullHeight: math.max(1, page.height * scale),
          );
        }
      } finally {
        await pdf.dispose();
      }
    } catch (_) {
      // The file icon represents an unavailable thumbnail.
    }
    if (!mounted) {
      image?.dispose();
      return;
    }
    setState(() {
      _image = image;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 46,
    height: 58,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: AppPalette.of(context).fallbackSurface,
        borderRadius: BorderRadius.circular(6),
      ),
      child: _image != null
          ? Padding(
              padding: const EdgeInsets.all(3),
              child: RawImage(image: _image, fit: BoxFit.contain),
            )
          : _loading
          ? const AppSkeleton(
              label: 'Memuat sampul PDF',
              child: AppSkeletonShape(height: 58, radius: 6),
            )
          : Icon(
              Icons.picture_as_pdf_outlined,
              size: 21,
              color: AppPalette.of(context).primaryDark,
            ),
    ),
  );
}
