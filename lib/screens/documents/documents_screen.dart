import 'package:flutter/material.dart';

import '../../core/constants/app_tokens.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_layout.dart';
import '../../core/theme/app_motion.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_skeleton.dart';
import '../../widgets/app_task_overlay.dart';
import 'document_pdf.dart';
import 'document_reading_pane.dart';
import '../../data/jobtrail_repository.dart';
import '../../data/jobtrail_store.dart';
import '../../models/app_document.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/input_field.dart';
import 'document_preview_sheet.dart';
import 'document_unload_stub.dart'
    if (dart.library.js_interop) 'document_unload_web.dart';

part 'documents_v2.dart';

bool _canSaveDocuments(JobTrailStore store) =>
    store.allowsLocalWrites ||
    (store.isConnected &&
        store.hasSnapshot &&
        !store.isMutating &&
        !store.isRefreshing &&
        (store.phase == StorePhase.ready || store.phase == StorePhase.empty));

class DocumentsScreen extends StatefulWidget {
  const DocumentsScreen({super.key, required this.store, this.isActiveTab});

  final JobTrailStore store;
  // Read live navigation state, not the IndexedStack's shared route state.
  // Standalone screens (e.g. widget tests) own their own route.
  final bool Function()? isActiveTab;

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  DocumentCategory? _selectedCategory;
  bool _deleteBusy = false;
  bool _formOpen = false;
  String? _unknownDeleteId;
  String? _selectedFileId;

  JobTrailStore get store => widget.store;
  bool get _canWriteDocuments =>
      !_deleteBusy &&
      _unknownDeleteId == null &&
      !store.hasUnreconciledDocumentMutation &&
      _canSaveDocuments(store);

  bool get _ownsActiveTab => widget.isActiveTab?.call() ?? true;

  // Remote mutations require a positive server revision. Legacy records
  // remain read-only (preview is still available).
  bool _canEditDelete(String id) =>
      _canWriteDocuments &&
      (store.allowsLocalWrites ||
          (store.isConnected && (store.documentRevision(id) ?? 0) > 0));

  @override
  void didUpdateWidget(covariant DocumentsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.store, store)) {
      _deleteBusy = false;
      _formOpen = false;
      _unknownDeleteId = null;
      _selectedFileId = null;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<AppDocument> _visibleDocuments() {
    final query = _query.trim().toLowerCase();
    final documents = store.documents.where((document) {
      final matchesCategory =
          _selectedCategory == null || document.category == _selectedCategory;
      final searchable = [
        document.title,
        document.fileName,
        document.version,
        document.category.label,
        document.notes,
      ].join(' ').toLowerCase();
      return matchesCategory && (query.isEmpty || searchable.contains(query));
    }).toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return documents;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final documents = _visibleDocuments();
      final total = store.documents.length;
      final recovery = store.documentRecovery;
      if (store.documentFiles case final repository?) {
        return _buildFileWorkspace(repository, documents);
      }
      return ListView(
        key: const ValueKey('S06'),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          _buildHeader(total),
          if (store.isConnected &&
              store.documents.any((document) => (document.revision ?? 0) <= 0))
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Edit dan hapus tidak tersedia untuk dokumen tanpa revisi server.',
                style: TextStyle(
                  fontSize: 11,
                  color: AppPalette.of(context).gray,
                ),
              ),
            ),
          if (_unknownDeleteId != null)
            _buildMutationRecovery(null)
          else if (recovery != null &&
              (recovery.updateReceipt == null || !_formOpen))
            _buildMutationRecovery(recovery),
          const SizedBox(height: 18),
          _buildSearchField(),
          const SizedBox(height: 12),
          _buildCategoryFilters(),
          const SizedBox(height: 20),
          _buildStorageSummary(total),
          const SizedBox(height: 12),
          if (documents.isEmpty)
            _buildEmptyState(total)
          else
            for (final document in documents) ...[
              _DocumentCard(
                key: ValueKey('document-card-${document.id}'),
                document: document,
                allowWrites: _canEditDelete(document.id),
                allowEdits: _canEditDelete(document.id),
                onTap: () => _showPreview(document),
                onAction: (action) => _handleAction(action, document),
              ),
              const SizedBox(height: 12),
            ],
          const SizedBox(height: 12),
          Center(
            child: Text(
              store.isConnected
                  ? 'Metadata akun dari server.'
                  : 'Metadata disimpan lokal. File PDF/DOCX belum diunggah.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: AppPalette.of(context).gray,
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _buildFileWorkspace(
    DocumentBinaryRepository repository,
    List<AppDocument> documents,
  ) => AppContentWidth(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final wide = MediaQuery.sizeOf(context).width >= AppLayout.tablet;
        final selected = documents.any((doc) => doc.id == _selectedFileId)
            ? _selectedFileId
            : null;
        final catalog = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_unknownDeleteId != null)
              _buildMutationRecovery(null)
            else if (store.documentRecovery case final recovery?)
              if (recovery.updateReceipt == null || !_formOpen)
                _buildMutationRecovery(recovery),
            TextField(
              key: const ValueKey('documents-search'),
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Cari dokumen',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Hapus pencarian',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            _buildCategoryFilters(),
            const SizedBox(height: 8),
            Expanded(
              child: !store.hasSnapshot && store.phase == StorePhase.loading
                  ? AppSkeleton(
                      label: 'Memuat dokumen',
                      visible: _ownsActiveTab,
                      child: ListView(
                        children: [
                          for (var index = 0; index < 3; index++)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 12),
                              child: AppSkeletonShape(height: 84, radius: 12),
                            ),
                        ],
                      ),
                    )
                  : !store.hasSnapshot && store.phase == StorePhase.error
                  ? DocumentPdfMessage(
                      icon: Icons.cloud_off_outlined,
                      message:
                          store.failure?.issue.message ??
                          'Dokumen belum dapat dimuat.',
                      onRetry: store.refresh,
                    )
                  : documents.isEmpty
                  ? ListView(
                      children: [_buildEmptyState(store.documents.length)],
                    )
                  : ListView.separated(
                      key: const PageStorageKey('documents-v2-list'),
                      itemCount: documents.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final doc = documents[index];
                        return _FileCatalogRow(
                          key: ValueKey(doc.id),
                          document: doc,
                          repository: repository,
                          linkCount: store.applications
                              .where((app) => app.documentIds.contains(doc.id))
                              .length,
                          selected: wide && doc.id == selected,
                          onOpen: () {
                            setState(() => _selectedFileId = doc.id);
                            if (!wide) _openPdf(doc.id);
                          },
                        );
                      },
                    ),
            ),
          ],
        );
        final header = Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      'Dokumen Saya',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                  Text(
                    '${store.documents.length} dokumen karier',
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: AppPalette.of(context).gray),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            AppButton(
              label: wide ? 'Tambah Dokumen' : 'Tambah',
              icon: Icons.add,
              onPressed: _canWriteDocuments ? () => _openDocumentForm() : null,
            ),
          ],
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),
            header,
            const SizedBox(height: 12),
            Expanded(
              child: !wide
                  ? catalog
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: (constraints.maxWidth * .36).clamp(
                            276.0,
                            400.0,
                          ),
                          child: catalog,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: ColoredBox(
                              color: AppPalette.of(context).white,
                              child: !(_ownsActiveTab && selected != null)
                                  ? const DocumentPdfMessage(
                                      icon: Icons.description_outlined,
                                      message:
                                          'Pilih dokumen untuk membaca PDF.',
                                    )
                                  : _reader(context, selected),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: 8),
          ],
        );
      },
    ),
  );

  void _openPdf(String id) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.of(context).push(
      AppMotion.pageRoute<void>(
        context,
        builder: (routeContext) => Scaffold(
          backgroundColor: AppPalette.of(context).white,
          body: SafeArea(
            child: ListenableBuilder(
              listenable: store,
              builder: (context, _) => _reader(
                context,
                id,
                onBack: () => Navigator.of(routeContext).maybePop(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _reader(BuildContext invocation, String id, {VoidCallback? onBack}) {
    final activeStore = store;
    final document = activeStore.documentById(id);
    final repository = activeStore.documentFiles;
    if (document == null || repository == null || !activeStore.hasSnapshot) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (onBack != null) BackButton(onPressed: onBack),
          const Expanded(
            child: DocumentPdfMessage(
              icon: Icons.description_outlined,
              message: 'Dokumen tidak tersedia.',
            ),
          ),
        ],
      );
    }
    return DocumentReadingPane(
      key: ValueKey(id),
      document: document,
      repository: repository,
      linked: [
        for (final app in activeStore.applications)
          if (app.documentIds.contains(id)) '${app.company} · ${app.position}',
      ],
      canWrite: _canEditDelete(id),
      isAuthorized: (file) {
        if (!mounted ||
            !identical(store, activeStore) ||
            !identical(activeStore.documentFiles, repository) ||
            !_ownsActiveTab) {
          return false;
        }
        final current = activeStore.documentById(id);
        return current != null && repository.fileFor(current) == file;
      },
      onBack: onBack,
      onEdit: () => _openDocumentForm(document, false, invocation),
      onReplace: () => _openDocumentForm(document, true, invocation),
      onDelete: () => _confirmDelete(document, invocation: invocation),
    );
  }

  Widget _buildHeader(int total) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Dokumen Saya',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontFamily: AppTypography.headingFamily,
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: AppPalette.of(context).navy,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '$total berkas tersimpan untuk lamaran',
              style: TextStyle(
                fontSize: 11,
                color: AppPalette.of(context).gray,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(width: 12),
      Tooltip(
        message: 'Tambah dokumen',
        child: SizedBox(
          width: 48,
          height: 48,
          child: FilledButton(
            key: const ValueKey('documents-add'),
            onPressed: _canWriteDocuments ? () => _openDocumentForm() : null,
            style: FilledButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(48, 48),
              backgroundColor: AppPalette.of(context).primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Icon(Icons.add, size: 24),
          ),
        ),
      ),
    ],
  );

  Widget _buildSearchField() => SizedBox(
    height: 48,
    child: TextField(
      key: const ValueKey('documents-search'),
      controller: _searchController,
      onChanged: (value) => setState(() => _query = value),
      textInputAction: TextInputAction.search,
      style: TextStyle(fontSize: 12, color: AppPalette.of(context).navy),
      decoration: InputDecoration(
        hintText: 'Cari CV, portofolio, versi...',
        hintStyle: TextStyle(fontSize: 12, color: AppPalette.of(context).gray),
        prefixIcon: Icon(
          Icons.search,
          size: 18,
          color: AppPalette.of(context).gray,
        ),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                onPressed: () {
                  _searchController.clear();
                  setState(() => _query = '');
                },
                icon: const Icon(Icons.close, size: 17),
              ),
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
        filled: true,
        fillColor: AppPalette.of(context).white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppPalette.of(context).border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppPalette.of(context).border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppPalette.of(context).primary),
        ),
      ),
    ),
  );

  Widget _buildCategoryFilters() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        _FilterChip(
          key: const ValueKey('documents-filter-all'),
          label: 'Semua',
          selected: _selectedCategory == null,
          onTap: () => setState(() => _selectedCategory = null),
        ),
        const SizedBox(width: 6),
        for (final category in DocumentCategory.values) ...[
          _FilterChip(
            key: ValueKey('documents-filter-${category.name}'),
            label: category.label,
            selected: _selectedCategory == category,
            onTap: () => setState(() => _selectedCategory = category),
          ),
          const SizedBox(width: 6),
        ],
      ],
    ),
  );

  Widget _buildStorageSummary(int total) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    decoration: BoxDecoration(
      color: AppPalette.of(context).primaryLight,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppPalette.of(context).border),
    ),
    child: Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: AppPalette.of(context).white,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            Icons.folder_open_outlined,
            size: 17,
            color: AppPalette.of(context).primary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Penyimpanan Berkas',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppPalette.of(context).navy,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                store.isConnected
                    ? '$total metadata dokumen akun'
                    : '$total metadata dokumen tersimpan lokal',
                style: TextStyle(
                  fontSize: 11,
                  color: AppPalette.of(context).gray,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: AppPalette.of(context).white,
            borderRadius: BorderRadius.circular(AppRadius.chip),
          ),
          child: Text(
            'PDF/DOCX',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: AppPalette.of(context).primaryDark,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _buildEmptyState(int total) {
    final hasFilter = _query.trim().isNotEmpty || _selectedCategory != null;
    return Padding(
      padding: const EdgeInsets.only(top: 34),
      child: EmptyState(
        message: hasFilter
            ? 'Tidak ada dokumen yang cocok dengan pencarian atau filter.'
            : total == 0
            ? 'Belum ada dokumen. Tambahkan metadata CV atau portofolio.'
            : 'Belum ada dokumen pada kategori ini.',
      ),
    );
  }

  void _handleAction(_DocumentAction action, AppDocument document) {
    switch (action) {
      case _DocumentAction.preview:
        _showPreview(document);
        break;
      case _DocumentAction.edit:
        _openDocumentForm(document);
        break;
      case _DocumentAction.delete:
        _confirmDelete(document);
        break;
    }
  }

  Future<void> _showPreview(AppDocument document) async {
    await showDocumentPreview(context, store: store, documentId: document.id);
  }

  Future<void> _openDocumentForm([
    AppDocument? existing,
    bool replace = false,
    BuildContext? invocation,
  ]) async {
    final activeStore = store;
    if (!_ownsActiveTab ||
        _formOpen ||
        !_canWriteDocuments ||
        (existing != null && !_canEditDelete(existing.id))) {
      return;
    }
    final current = existing == null
        ? null
        : activeStore.documentById(existing.id);
    if (existing != null && current == null) {
      _showMessage(RepositoryIssue.unavailable.message);
      return;
    }
    final revisionAtDraftOpen = current == null
        ? null
        : activeStore.documentRevision(current.id);
    setState(() => _formOpen = true);
    final v2 = activeStore.documentFiles != null;
    final formKey = GlobalKey<_DocumentFormSheetState>();
    final origin = invocation ?? context;
    String? savedId;
    final form = _DocumentFormSheet(
      key: formKey,
      document: current,
      store: activeStore,
      binary: v2,
      replace: replace,
      onSaved: (id) => savedId = id,
      revisionAtDraftOpen: revisionAtDraftOpen,
      isOwnerActive: () =>
          mounted && identical(store, activeStore) && _ownsActiveTab,
      onLateResult: (message) =>
          _showMutationResult(activeStore, message, invocation),
    );
    final message = v2
        ? await showAppTask<String>(
            origin,
            canDismiss: () async {
              await formKey.currentState?._requestClose();
              return false;
            },
            builder: (_, _) => form,
          )
        : await showModalBottomSheet<String>(
            context: origin,
            isScrollControlled: true,
            useSafeArea: true,
            isDismissible: false,
            enableDrag: false,
            showDragHandle: false,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            builder: (_) => form,
          );
    if (!mounted || !identical(store, activeStore)) return;
    setState(() => _formOpen = false);
    if (message != null) {
      final recovery = activeStore.documentRecovery;
      if (recovery != null &&
          recovery.reconciled &&
          recovery.id == current?.id) {
        activeStore.dismissDocumentRecovery(recovery);
      }
      if (v2 && current == null && savedId != null) {
        setState(() {
          _selectedFileId = savedId;
          if (!_visibleDocuments().any((doc) => doc.id == savedId)) {
            _query = '';
            _searchController.clear();
            _selectedCategory = null;
          }
        });
      }
      if (invocation == null) {
        _showMutationResult(activeStore, message);
      } else if (invocation.mounted) {
        _showMutationResult(activeStore, message, invocation);
      }
    }
  }

  Future<bool?> _fileConfirmation(
    BuildContext origin,
    String title,
    String body, {
    required bool destructive,
  }) => showAppTask<bool>(
    origin,
    placement: AppTaskPlacement.taskConfirmation,
    dismissOnBackdrop: false,
    builder: (context, actions) => AppTaskLayout(
      title: title,
      onDismiss: actions.dismiss,
      body: Text(body),
      footer: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (destructive)
            AppButton(
              label: 'Batal',
              kind: AppButtonKind.secondary,
              onPressed: actions.dismiss,
            ),
          AppButton(
            label: destructive ? 'Hapus' : 'Mengerti',
            kind: destructive
                ? AppButtonKind.destructive
                : AppButtonKind.primary,
            onPressed: () => actions.complete(true),
          ),
        ],
      ),
    ),
  );

  Future<void> _confirmDelete(
    AppDocument document, {
    BuildContext? invocation,
  }) async {
    final origin = invocation ?? context;
    final activeStore = store;
    final v2 = activeStore.documentFiles != null;
    void report(String message) =>
        _showMutationResult(activeStore, message, invocation);
    if (!_ownsActiveTab || !_canEditDelete(document.id)) return;
    final current = activeStore.documentById(document.id);
    if (current == null) {
      _showMessage(RepositoryIssue.unavailable.message);
      return;
    }
    // Capture before opening the confirmation, never from a later snapshot.
    final revisionBeforeConfirm = activeStore.documentRevision(document.id);
    final linkedApplications = activeStore.applications
        .where((application) => application.documentIds.contains(document.id))
        .toList();
    if (linkedApplications.isNotEmpty) {
      final names = linkedApplications.map((item) => item.company).join(', ');
      final reason =
          'Dokumen ini masih terhubung dengan: $names. '
          'Lepaskan referensinya melalui pengelolaan lamaran sebelum menghapus dokumen.';
      if (v2) {
        await _fileConfirmation(
          origin,
          'Dokumen masih digunakan',
          reason,
          destructive: false,
        );
      } else {
        await showDialog<void>(
          context: origin,
          builder: (context) => AlertDialog(
            title: const Text('Dokumen masih digunakan'),
            content: Text(reason),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Mengerti'),
              ),
            ],
          ),
        );
      }
      return;
    }

    final confirmed = v2
        ? await _fileConfirmation(
            origin,
            'Hapus dokumen?',
            '“${current.title}” beserta file terlampir akan dihapus.',
            destructive: true,
          )
        : await showDialog<bool>(
            context: origin,
            builder: (context) => AlertDialog(
              title: const Text('Hapus dokumen?'),
              content: Text(
                'Metadata "${current.title}" akan dihapus dari daftar.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Hapus'),
                ),
              ],
            ),
          );
    if (!mounted ||
        !identical(store, activeStore) ||
        !origin.mounted ||
        ModalRoute.of(origin)?.isCurrent != true ||
        !_ownsActiveTab ||
        confirmed != true ||
        !_canEditDelete(document.id)) {
      return;
    }
    if (activeStore.documentById(document.id) == null) {
      _showMessage(RepositoryIssue.unavailable.message);
      return;
    }
    if (activeStore.applications.any(
      (application) => application.documentIds.contains(document.id),
    )) {
      _showMessage(RepositoryIssue.documentInUse.message);
      return;
    }

    setState(() => _deleteBusy = true);
    try {
      if (!activeStore.isConnected) {
        activeStore.deleteDocument(document.id);
        report(v2 ? 'Dokumen dihapus.' : 'Metadata dokumen dihapus.');
        return;
      }
      if (revisionBeforeConfirm == null || revisionBeforeConfirm <= 0) return;
      final result = await activeStore.deleteDocumentRemote(
        document.id,
        revisionBeforeConfirm,
      );
      if (!mounted || !identical(store, activeStore)) return;
      if (!result.snapshotCurrent ||
          activeStore.documentById(result.receipt) != null) {
        _showMutationResult(
          activeStore,
          'Penghapusan dikonfirmasi server. Muat ulang daftar dokumen.',
        );
        return;
      }
      report(v2 ? 'Dokumen dihapus.' : 'Metadata dokumen dihapus.');
    } on RepositoryFailure catch (failure) {
      if (!mounted || !identical(store, activeStore)) return;
      if (failure.writeOutcomeUnknown) {
        setState(() {
          _unknownDeleteId = document.id;
        });
        _showMutationResult(
          activeStore,
          'Hasil hapus belum terkonfirmasi. Muat ulang sebelum mencoba lagi.',
        );
      } else {
        report(failure.issue.message);
      }
    } on StateError catch (error) {
      report(error.message);
    } catch (_) {
      if (!mounted || !identical(store, activeStore)) return;
      if (activeStore.isConnected) {
        setState(() {
          _unknownDeleteId = document.id;
        });
      }
      _showMutationResult(activeStore, RepositoryIssue.unexpected.message);
    } finally {
      if (mounted && identical(store, activeStore)) {
        setState(() => _deleteBusy = false);
      }
    }
  }

  Widget _buildMutationRecovery(DocumentMutationRecovery? recovery) {
    final isUpdate = recovery?.updateReceipt != null;
    final reconciled = recovery?.reconciled == true;
    final updateMissing =
        isUpdate &&
        _canSaveDocuments(store) &&
        store.documentById(recovery!.id) == null;
    final message = switch ((recovery, isUpdate, reconciled)) {
      (null, _, _) =>
        'Hasil hapus belum terkonfirmasi. Periksa data terbaru dahulu.',
      (_, true, true) =>
        'Metadata sudah disimpan di server. Data terbaru telah dimuat.',
      (_, true, false) =>
        updateMissing
            ? 'Metadata sudah disimpan, tetapi dokumen tidak tersedia pada data terbaru.'
            : 'Metadata sudah disimpan di server. Muat ulang untuk memeriksa data terbaru.',
      (_, false, true) => 'Metadata dokumen dihapus.',
      (_, false, false) =>
        'Penghapusan dikonfirmasi server. Daftar perlu dimuat ulang.',
    };
    final busy = _deleteBusy || store.isMutating || store.isRefreshing;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(liveRegion: true, child: Text(message)),
          if (!reconciled)
            TextButton(
              key: ValueKey(
                isUpdate
                    ? 'documents-update-refresh'
                    : 'documents-delete-refresh',
              ),
              onPressed: busy
                  ? null
                  : recovery == null
                  ? _refreshAfterUnknownDelete
                  : store.refresh,
              child: const Text('Muat Ulang Dokumen'),
            ),
          if (recovery != null && (reconciled || updateMissing))
            TextButton(
              onPressed: busy
                  ? null
                  : () => store.dismissDocumentRecovery(recovery),
              child: const Text('Tutup'),
            ),
        ],
      ),
    );
  }

  Future<void> _refreshAfterUnknownDelete() async {
    final activeStore = store;
    final id = _unknownDeleteId;
    if (id == null ||
        _deleteBusy ||
        activeStore.isMutating ||
        activeStore.isRefreshing) {
      return;
    }
    setState(() => _deleteBusy = true);
    try {
      await activeStore.refresh();
      if (!mounted || !identical(store, activeStore)) return;
      if (!_canSaveDocuments(activeStore)) {
        _showMutationResult(
          activeStore,
          activeStore.failure?.issue.message ?? RepositoryIssue.busy.message,
        );
        return;
      }
      final stillPresent = activeStore.documentById(id) != null;
      setState(() => _unknownDeleteId = null);
      _showMutationResult(
        activeStore,
        stillPresent
            ? 'Dokumen masih tersedia. Periksa sebelum mencoba hapus lagi.'
            : 'Dokumen tidak ditemukan pada data terbaru.',
      );
    } finally {
      if (mounted && identical(store, activeStore)) {
        setState(() => _deleteBusy = false);
      }
    }
  }

  void _showMutationResult(
    JobTrailStore activeStore,
    String message, [
    BuildContext? invocation,
  ]) {
    if (!mounted) return;
    final origin = invocation ?? context;
    // IndexedStack children share the shell route and ScaffoldMessenger.
    // Suppress late feedback outside Documents; never notify the destination.
    if (!identical(store, activeStore) ||
        (activeStore.isConnected && !activeStore.hasSnapshot) ||
        !_ownsActiveTab ||
        !origin.mounted ||
        ModalRoute.of(origin)?.isCurrent != true) {
      return;
    }
    if (invocation != null && activeStore.documentFiles != null) {
      ScaffoldMessenger.of(origin)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 76),
          ),
        );
    } else {
      _showMessage(message);
    }
  }

  void _showMessage(String message) {
    if (!mounted || !_ownsActiveTab) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.chip),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Ink(
              decoration: ShapeDecoration(
                color: selected
                    ? AppPalette.of(context).primary
                    : AppPalette.of(context).white,
                shape: StadiumBorder(
                  side: BorderSide(
                    color: selected
                        ? AppPalette.of(context).primary
                        : AppPalette.of(context).border,
                  ),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 6,
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected
                        ? AppPalette.of(context).onPrimary
                        : AppPalette.of(context).textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({
    super.key,
    required this.document,
    required this.onTap,
    required this.onAction,
    required this.allowWrites,
    required this.allowEdits,
  });

  final AppDocument document;
  final VoidCallback onTap;
  final ValueChanged<_DocumentAction> onAction;
  final bool allowWrites;
  final bool allowEdits;

  Color _iconBackground(AppPalette palette) => switch (document.category) {
    DocumentCategory.cvResume => palette.primaryContainer,
    DocumentCategory.portfolio => palette.warningContainer,
  };

  Color _iconColor(AppPalette palette) => switch (document.category) {
    DocumentCategory.cvResume => palette.onPrimaryContainer,
    DocumentCategory.portfolio => palette.warning,
  };

  @override
  Widget build(BuildContext context) => Material(
    color: AppPalette.of(context).white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: AppPalette.of(context).border),
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: _iconBackground(AppPalette.of(context)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.description_outlined,
                    size: 20,
                    color: _iconColor(AppPalette.of(context)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          document.title,
                          key: ValueKey('document-title-${document.id}'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppPalette.of(context).navy,
                          ),
                        ),
                        const SizedBox(height: 5),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppPalette.of(context).surfaceContainer,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            child: Text(
                              'v${document.version}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: AppPalette.of(context).gray,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          document.fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppPalette.of(context).gray,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                PopupMenuButton<_DocumentAction>(
                  key: ValueKey('document-menu-${document.id}'),
                  tooltip: 'Aksi dokumen',
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.more_vert,
                    size: 20,
                    color: AppPalette.of(context).gray,
                  ),
                  onSelected: onAction,
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: _DocumentAction.preview,
                      child: Text('Lihat metadata'),
                    ),
                    if (allowEdits)
                      const PopupMenuItem(
                        value: _DocumentAction.edit,
                        child: Text('Edit metadata'),
                      ),
                    if (allowWrites)
                      const PopupMenuItem(
                        value: _DocumentAction.delete,
                        child: Text('Hapus dokumen'),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            Divider(height: 1, color: AppPalette.of(context).outlineVariant),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              runSpacing: 8,
              spacing: 12,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppPalette.of(context).primaryLight,
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                  ),
                  child: Text(
                    document.category.label,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: AppPalette.of(context).primaryDark,
                    ),
                  ),
                ),
                Text(
                  formatDocumentDate(document.updatedAt),
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 10,
                    color: AppPalette.of(context).gray,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

enum _DocumentAction { preview, edit, delete }

class _DocumentFormSheet extends StatefulWidget {
  const _DocumentFormSheet({
    super.key,
    this.document,
    required this.binary,
    required this.replace,
    required this.onSaved,
    required this.store,
    required this.onLateResult,
    required this.revisionAtDraftOpen,
    required this.isOwnerActive,
  });

  final AppDocument? document;
  final bool binary;
  final bool replace;
  final ValueChanged<String> onSaved;
  final JobTrailStore store;
  final ValueChanged<String> onLateResult;
  final int? revisionAtDraftOpen;
  final bool Function() isOwnerActive;

  @override
  State<_DocumentFormSheet> createState() => _DocumentFormSheetState();
}

class _DocumentFormSheetState extends State<_DocumentFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _fileNameController;
  late final TextEditingController _versionController;
  late final TextEditingController _notesController;
  late DocumentCategory _category;
  String? _saveError;
  bool _saving = false;
  bool _fileBusy = false;
  bool _previewing = false;
  String? _fileError;
  PdfSelection? _pdf;
  bool _committed = false;
  bool _needsReview = false;
  String? _createId;
  String? _committedId;
  AppDocument? _pendingCreate;
  String? _pdfRecoveryId;
  bool _canResumePdf = false;
  String? _pdfProgress;
  bool _seenPendingCreate = false;
  bool _confirmingDiscard = false;
  bool _accountRecovery = false;
  late final Listenable _draftChanges;
  late final VoidCallback _stopWatchingUnload;
  ModalRoute<dynamic>? _sheetRoute;

  JobTrailStore get store => widget.store;
  bool get _creating => widget.document == null;
  bool get _canSubmit =>
      _canSaveDocuments(store) &&
      !store.hasUnreconciledDocumentMutation &&
      (_creating ||
          store.allowsLocalWrites ||
          (store.isConnected &&
              (widget.revisionAtDraftOpen ?? 0) > 0 &&
              (store.documentRevision(widget.document!.id) ?? 0) > 0));
  bool get _lockFields =>
      _saving ||
      _fileBusy ||
      _committed ||
      _pendingCreate != null ||
      _pdfRecoveryId != null;
  bool get _requiresPdf => widget.binary && (_creating || widget.replace);
  bool get _routeCurrent =>
      mounted &&
      widget.isOwnerActive() &&
      ModalRoute.of(context)?.isCurrent == true;
  bool get _routeActive =>
      mounted &&
      widget.isOwnerActive() &&
      ModalRoute.of(context)?.isActive == true;
  // The account-scoped Navigator can outlive Documents when authentication
  // clears the snapshot. Only allow local modal recovery in that case;
  // submitting or delivering feedback still requires the original owner.
  bool get _authSnapshotLost =>
      store.isConnected &&
      !store.hasSnapshot &&
      store.failure?.issue == RepositoryIssue.authentication;
  bool get _recoveringAccount => _accountRecovery || _authSnapshotLost;
  bool get _canManageCurrentSheet =>
      _routeCurrent ||
      (mounted &&
          _recoveringAccount &&
          ModalRoute.of(context)?.isCurrent == true);
  bool get _canManageActiveSheet =>
      _routeActive ||
      (mounted &&
          _recoveringAccount &&
          ModalRoute.of(context)?.isActive == true);

  String get _successMessage {
    if (widget.binary && (_pdf != null || _pdfRecoveryId != null)) {
      return widget.replace ? 'File PDF diganti.' : 'Dokumen disimpan.';
    }
    return _creating
        ? 'Metadata dokumen ditambahkan.'
        : 'Metadata dokumen diperbarui.';
  }

  @override
  void initState() {
    super.initState();
    final document = widget.document;
    _titleController = TextEditingController(text: document?.title ?? '');
    _fileNameController = TextEditingController(text: document?.fileName ?? '');
    _versionController = TextEditingController(
      text: document?.version ?? '1.0',
    );
    _notesController = TextEditingController(text: document?.notes ?? '');
    _category = document?.category ?? DocumentCategory.cvResume;
    final pendingPdf = store.cloudDocumentFiles?.pendingPdfOperation;
    if (pendingPdf != null && pendingPdf.targetDocumentId == document?.id) {
      _pdfRecoveryId = pendingPdf.operationId;
      _titleController.text = pendingPdf.draft.title;
      _category = pendingPdf.draft.category;
      _fileNameController.text = pendingPdf.selection.name;
      _versionController.text = pendingPdf.draft.version;
      _notesController.text = pendingPdf.draft.notes;
      _pdf = pendingPdf.selection;
      _saveError = 'Hasil simpan PDF belum terkonfirmasi. Periksa server sebelum meneruskan.';
    }
    _draftChanges = Listenable.merge([
      store,
      _titleController,
      _fileNameController,
      _versionController,
      _notesController,
    ]);
    _stopWatchingUnload = watchDocumentUnload(
      () => _sheetRoute?.isActive == true && !_committed && (_dirty || _saving),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The sheet still owns its draft while the discard dialog covers it.
    _sheetRoute = ModalRoute.of(context);
  }

  @override
  void dispose() {
    _stopWatchingUnload();
    _titleController.dispose();
    _fileNameController.dispose();
    _versionController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  // Compare the raw draft, including whitespace and category-only changes.
  // A committed receipt is not an unsaved draft.
  bool get _dirty {
    final original = widget.document;
    return !_committed &&
        (_pdf != null ||
            _pendingCreate != null ||
            _pdfRecoveryId != null ||
            _needsReview ||
            _titleController.text != (original?.title ?? '') ||
            _fileNameController.text != (original?.fileName ?? '') ||
            _versionController.text != (original?.version ?? '1.0') ||
            _notesController.text != (original?.notes ?? '') ||
            _category != (original?.category ?? DocumentCategory.cvResume));
  }

  Future<void> _requestClose() async {
    if (_saving || _fileBusy || !_canManageCurrentSheet) return;
    if (widget.binary && (_previewing || _confirmingDiscard)) {
      setState(() {
        _previewing = false;
        _confirmingDiscard = false;
      });
      return;
    }
    if (_confirmingDiscard) return;
    if (!_dirty) {
      Navigator.pop(context);
      return;
    }
    if (widget.binary) {
      FocusScope.of(context).unfocus();
      setState(() => _confirmingDiscard = true);
      return;
    }
    _confirmingDiscard = true;
    final bool? discard;
    try {
      discard = await showDialog<bool>(
        context: context,
        useRootNavigator: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Buang perubahan?'),
          content: Text(
            _pendingCreate != null || _needsReview
                ? 'Draft ini akan ditutup. Jika hasil simpan belum '
                      'terkonfirmasi, periksa data server sebelum membuat '
                      'atau mengubah dokumen lagi.'
                : 'Perubahan metadata yang belum disimpan akan hilang.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Lanjut mengedit'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Buang perubahan'),
            ),
          ],
        ),
      );
    } finally {
      _confirmingDiscard = false;
    }
    if (!mounted) return;
    if (discard == true && _canManageCurrentSheet && !_saving) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _draftChanges,
    builder: (context, _) => widget.binary
        ? _buildBinaryTask(context)
        : PopScope<String>(
            canPop: !_saving && !_dirty,
            onPopInvokedWithResult: (didPop, result) {
              if (!didPop && !_saving) _requestClose();
            },
            child: _buildForm(context),
          ),
  );

  Widget _buildBinaryTask(BuildContext context) {
    if (_confirmingDiscard) {
      return AppTaskLayout(
        title: 'Buang perubahan?',
        onDismiss: _requestClose,
        body: Text(
          _pdfRecoveryId != null
              ? 'Hasil simpan belum terkonfirmasi. Buka formulir yang sama untuk memeriksa server dalam sesi ini.'
              : _pendingCreate != null || _needsReview
              ? 'Hasil simpan belum terkonfirmasi. Periksa daftar setelah menutup draft.'
              : 'Isian dan pilihan PDF yang belum disimpan akan hilang.',
        ),
        footer: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            AppButton(
              label: 'Lanjut mengedit',
              kind: AppButtonKind.secondary,
              onPressed: _requestClose,
            ),
            AppButton(
              label: 'Buang perubahan',
              kind: AppButtonKind.destructive,
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      );
    }
    if (_previewing && _pdf != null && !_recoveringAccount) {
      final file = _pdf!;
      return Column(
        children: [
          ListTile(
            leading: IconButton(
              tooltip: 'Kembali ke formulir',
              onPressed: _requestClose,
              icon: const Icon(Icons.arrow_back),
            ),
            title: const Text('Pratinjau sebelum simpan'),
            subtitle: Text(file.name),
          ),
          Expanded(
            child: DocumentPdf(key: ValueKey(file), bytes: file.bytes),
          ),
        ],
      );
    }
    return SizedBox(width: double.infinity, child: _buildForm(context));
  }

  Future<void> _pickPdf() async {
    if (_lockFields || _recoveringAccount || !_routeCurrent) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _fileBusy = true;
      _fileError = null;
    });
    try {
      final selected = await pickDocumentPdf();
      if (!_routeCurrent || _recoveringAccount || selected == null) return;
      setState(() {
        _pdf = selected;
        _fileNameController.text = selected.name;
      });
    } on FormatException catch (error) {
      if (_routeCurrent) setState(() => _fileError = error.message);
    } catch (_) {
      if (_routeCurrent) {
        setState(
          () => _fileError = 'File tidak dapat dibaca. Pilih ulang PDF.',
        );
      }
    } finally {
      if (mounted) setState(() => _fileBusy = false);
    }
  }

  Widget _buildFileChoice() {
    final file = _pdf;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('File PDF', style: TextStyle(fontWeight: FontWeight.w700)),
        if (file == null)
          Text(
            widget.replace
                ? 'File lama tetap tersedia hingga penggantian tersimpan.'
                : 'PDF hingga 10 MB.',
          ),
        if (file != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: DocumentThumbnail(
                    key: ValueKey(file),
                    read: () async => file.bytes,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(file.name),
                      Text('PDF · ${pdfSize(file.bytes.length)}'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        Wrap(
          spacing: 8,
          children: [
            AppButton(
              label: file == null ? 'Pilih PDF' : 'Pilih ulang',
              kind: AppButtonKind.secondary,
              icon: Icons.attach_file,
              loadingLabel: _fileBusy ? 'Memeriksa PDF' : null,
              onPressed: _lockFields ? null : _pickPdf,
            ),
            if (file != null) ...[
              TextButton(
                onPressed: () {
                  FocusScope.of(context).unfocus();
                  setState(() => _previewing = true);
                },
                child: const Text('Pratinjau PDF'),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _pdf = null;
                  _fileError = null;
                  _fileNameController.text = widget.document?.fileName ?? '';
                }),
                child: const Text('Lepas pilihan'),
              ),
            ],
          ],
        ),
        if (_fileError case final error?)
          Semantics(
            liveRegion: true,
            child: Text(
              error,
              style: TextStyle(color: AppPalette.of(context).error),
            ),
          ),
      ],
    );
  }

  Widget _buildForm(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        18,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppPalette.of(context).border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                widget.replace
                    ? 'Ganti file PDF'
                    : widget.document == null
                    ? 'Tambah Dokumen'
                    : widget.binary
                    ? 'Edit informasi'
                    : 'Edit Metadata',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppPalette.of(context).navy,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                store.cloudDocumentFiles != null
                    ? 'PDF disimpan secara privat setelah diperiksa oleh server.'
                    : widget.binary
                    ? 'Dokumen tersimpan selama sesi lokal ini.'
                    : 'Isi informasi dokumen. File aslinya belum diunggah.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppPalette.of(context).gray,
                ),
              ),
              const SizedBox(height: 18),
              AbsorbPointer(
                absorbing: _lockFields,
                child: ExcludeFocus(
                  excluding: _lockFields,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InputField(
                        label: 'Judul dokumen',
                        controller: _titleController,
                        validator: _requiredValidator,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<DocumentCategory>(
                        key: const ValueKey('document-form-category'),
                        initialValue: _category,
                        decoration: const InputDecoration(
                          labelText: 'Kategori',
                        ),
                        items: [
                          for (final category in DocumentCategory.values)
                            DropdownMenuItem(
                              value: category,
                              child: Text(category.label),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) setState(() => _category = value);
                        },
                      ),
                      const SizedBox(height: 12),
                      if (_requiresPdf)
                        _buildFileChoice()
                      else if (!widget.binary)
                        InputField(
                          label: 'Nama file',
                          controller: _fileNameController,
                          validator: _requiredValidator,
                        ),
                      const SizedBox(height: 12),
                      InputField(
                        label: 'Versi',
                        controller: _versionController,
                        validator: _requiredValidator,
                      ),
                      const SizedBox(height: 12),
                      InputField(
                        label: 'Catatan (opsional)',
                        controller: _notesController,
                        maxLines: 3,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              if (_saveError != null) ...[
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _saveError!,
                    key: const ValueKey('document-form-error'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (_pdfProgress case final progress?) ...[
                Semantics(liveRegion: true, child: Text(progress)),
                if (!AppMotion.reduce(context)) ...[
                  const SizedBox(height: 4),
                  const ExcludeSemantics(child: LinearProgressIndicator()),
                ],
                const SizedBox(height: 8),
              ],
              if (_needsReview && !_creating && store.isConnected)
                _buildServerReview(),
              if (_pdfRecoveryId != null)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    key: const ValueKey('document-pdf-check'),
                    onPressed: _saving || store.isRefreshing || store.isMutating
                        ? null
                        : () => _recoverPdf(resume: false),
                    child: const Text('Periksa server'),
                  ),
                ),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('document-form-save'),
                  onPressed:
                      _saving ||
                          _fileBusy ||
                          _committed ||
                          _needsReview ||
                          _recoveringAccount ||
                          !_canSubmit ||
                          (_pdfRecoveryId != null && !_canResumePdf)
                      ? null
                      : _pdfRecoveryId != null
                      ? () => _recoverPdf(resume: true)
                      : _save,
                  child: Text(
                    _saving
                        ? 'Memproses...'
                        : _pdfRecoveryId != null
                        ? 'Lanjutkan simpan PDF'
                        : _pendingCreate != null
                        ? 'Coba Simpan Lagi'
                        : widget.replace
                        ? 'Simpan pengganti'
                        : _creating
                        ? (widget.binary ? 'Simpan dokumen' : 'Simpan Metadata')
                        : 'Simpan Perubahan',
                  ),
                ),
              ),
              if (store.isConnected &&
                  (_committed ||
                      _needsReview ||
                      store.phase == StorePhase.error))
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    key: const ValueKey('document-form-refresh'),
                    onPressed: _saving || store.isMutating || store.isRefreshing
                        ? null
                        : _refreshSnapshot,
                    child: const Text('Muat ulang data'),
                  ),
                ),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: _saving ? null : _requestClose,
                  child: Text(_committed ? 'Tutup' : 'Batal'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  String? _requiredValidator(String? value) =>
      value == null || value.trim().isEmpty ? 'Bagian ini wajib diisi.' : null;

  Widget _buildServerReview() {
    final ready =
        store.hasSnapshot &&
        !store.isRefreshing &&
        !store.isMutating &&
        (store.phase == StorePhase.ready || store.phase == StorePhase.empty);
    final latest = ready ? store.documentById(widget.document!.id) : null;
    final summary = !ready
        ? 'Data server terbaru belum tersedia. Muat ulang untuk meninjau.'
        : latest == null
        ? 'Dokumen tidak tersedia pada snapshot terbaru.'
        : 'Judul: ${latest.title}\n'
              'Kategori: ${latest.category.label}\n'
              'Nama file: ${latest.fileName}\n'
              'Versi file: ${latest.version}\n'
              'Catatan: ${latest.notes}\n'
              'Revisi server: ${latest.revision ?? "-"}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Tinjau metadata server'),
            Text(summary, key: const ValueKey('document-server-review')),
            const Text(
              'Draft tidak diubah. Bandingkan isian, lalu tutup form dan '
              'buka intent edit baru jika diperlukan.',
            ),
          ],
        ),
      ),
    );
  }

  bool _sameDocument(AppDocument? a, AppDocument b) =>
      a != null &&
      a.id == b.id &&
      a.updatedAt == b.updatedAt &&
      a.revision == b.revision &&
      a.title == b.title &&
      a.category == b.category &&
      a.fileName == b.fileName &&
      a.version == b.version &&
      a.notes == b.notes;

  bool _confirmedDocumentVisible(String id) =>
      store.documentById(id) != null &&
      !(store.documentRecovery?.id == id &&
          store.hasUnreconciledDocumentMutation);

  Future<void> _refreshSnapshot() async {
    if (_saving || !_canManageCurrentSheet) return;
    setState(() {
      _accountRecovery |= _authSnapshotLost;
      _saving = true;
    });
    await store.refresh();
    if (!_canManageActiveSheet) return;
    _accountRecovery |= _authSnapshotLost;
    final ready = _canSaveDocuments(store);
    if (_pendingCreate != null && ready) {
      _seenPendingCreate |= store.documentById(_pendingCreate!.id) != null;
    }
    setState(() {
      _saving = false;
      _saveError = !ready
          ? (_committed
                ? 'Metadata sudah disimpan di server, tetapi data terbaru '
                      'belum dapat dimuat. Coba muat ulang.'
                : store.failure?.issue.message ?? RepositoryIssue.busy.message)
          : _committed
          ? (_confirmedDocumentVisible(_committedId!)
                ? 'Metadata sudah disimpan. Data terbaru telah dimuat.'
                : _incompleteReceiptMessage(_committedId!))
          : _needsReview
          ? (_creating
                ? 'Data terbaru telah dimuat. Catat draft ini sebelum menutup '
                      'form. Periksa metadata terbaru sebelum membuat dokumen lagi.'
                : 'Data terbaru telah dimuat. Draft tetap tersedia; simpan '
                      'salinan isian Anda, lalu tutup form dan tinjau metadata '
                      'terbaru sebelum memulai edit baru. Jangan ulangi update lama.')
          : _pendingCreate != null
          ? 'Hasil simpan belum terkonfirmasi. Coba simpan lagi dengan '
                'ID dan isian yang sama.'
          : 'Data terbaru telah dimuat. Silakan simpan kembali.';
    });
    if (ready &&
        _committed &&
        _confirmedDocumentVisible(_committedId!) &&
        _canManageCurrentSheet) {
      // The original screen may have been destroyed and rebuilt. Do not
      // deliver a result to it after recovering the account snapshot.
      if (!mounted) return;
      Navigator.pop(context, _accountRecovery ? null : _successMessage);
    }
  }

  String _incompleteReceiptMessage(String id) => store.documentById(id) == null
      ? 'Metadata sudah disimpan, tetapi dokumen tidak tersedia '
            'pada data terbaru.'
      : 'Metadata sudah disimpan di server, tetapi revisi terbaru '
            'belum terlihat. Coba muat ulang.';

  Future<void> _recoverPdf({required bool resume}) async {
    final operation = _pdfRecoveryId;
    if (operation == null || _saving || !_canManageCurrentSheet) return;
    final successMessage = _successMessage;
    final onLateResult = widget.onLateResult;
    final activeStore = store;
    setState(() {
      _saving = true;
      _canResumePdf = false;
      _pdfProgress = resume ? 'Meneruskan penyimpanan PDF…' : 'Memeriksa hasil di server…';
    });
    try {
      if (resume) {
        final result = await activeStore.resumePdfOperation(operation);
        _finishSave(result, successMessage, onLateResult);
        return;
      }
      final checked = await activeStore.checkPdfOperation(operation);
      if (checked.receipt.receipt case final receipt?) {
        _finishSave(
          CommittedMutation(receipt, snapshotCurrent: checked.snapshotCurrent),
          successMessage,
          onLateResult,
        );
      } else if (_canManageActiveSheet) {
        setState(() {
          _canResumePdf = checked.receipt.canResume;
          _saveError = _canResumePdf
              ? 'Server belum mengonfirmasi penyimpanan. Lanjutkan dengan operasi yang sama.'
              : 'Hasil masih diperiksa. Coba periksa server kembali.';
        });
      }
    } on RepositoryFailure catch (error) {
      if (!_canManageActiveSheet) return;
      final stillPending =
          activeStore.cloudDocumentFiles?.pendingPdfOperation?.operationId ==
              operation ||
          error is PdfOperationUncertain ||
          error.issue == RepositoryIssue.authentication;
      setState(() {
        _pdfRecoveryId = stillPending ? operation : null;
        _needsReview =
            error.issue == RepositoryIssue.revisionConflict ||
            error.issue == RepositoryIssue.createConflict ||
            error.issue == RepositoryIssue.unavailable;
        _saveError = error.issue.message;
      });
    } finally {
      _clearSaveProgress();
    }
  }

  void _clearSaveProgress() {
    if (!_canManageActiveSheet) return;
    setState(() {
      _saving = false;
      _pdfProgress = null;
    });
  }

  void _finishSave(
    CommittedMutation<DocumentReceipt> result,
    String successMessage,
    ValueChanged<String> onLateResult,
  ) {
    final binary = _pdf != null || _pdfRecoveryId != null;
    final message = !result.snapshotCurrent
        ? binary
              ? 'Dokumen sudah disimpan di server, tetapi data terbaru belum dapat dimuat. Muat ulang data.'
              : 'Metadata sudah disimpan di server, tetapi data terbaru belum dapat dimuat. Muat ulang data, jangan simpan ulang.'
        : !_confirmedDocumentVisible(result.receipt.id)
        ? _incompleteReceiptMessage(result.receipt.id)
        : successMessage;
    if (!_canManageActiveSheet) {
      onLateResult(message);
      return;
    }
    widget.onSaved(result.receipt.id);
    setState(() {
      _accountRecovery |= _authSnapshotLost;
      _committed = true;
      _committedId = result.receipt.id;
      _pendingCreate = null;
      _pdfRecoveryId = null;
      _saveError = message;
    });
    if (result.snapshotCurrent &&
        _confirmedDocumentVisible(result.receipt.id) &&
        _routeCurrent) {
      Navigator.pop(context, successMessage);
    }
  }

  Future<void> _save() async {
    if (_saving ||
        _fileBusy ||
        _pdfRecoveryId != null ||
        _committed ||
        _needsReview ||
        _recoveringAccount ||
        !_routeCurrent ||
        !_canSubmit) {
      return;
    }
    final valid = _formKey.currentState!.validate();
    if (_requiresPdf && _pdf == null) {
      setState(() => _fileError = 'Pilih file PDF sebelum menyimpan.');
      return;
    }
    if (!valid) return;
    final original = widget.document;
    if (original != null &&
        (!_sameDocument(store.documentById(original.id), original) ||
            (store.isConnected &&
                store.documentRevision(original.id) !=
                    widget.revisionAtDraftOpen))) {
      setState(() {
        _needsReview = true;
        _saveError = RepositoryIssue.revisionConflict.message;
      });
      return;
    }
    final pending = _pendingCreate;
    if (pending != null &&
        _seenPendingCreate &&
        store.documentById(pending.id) == null) {
      setState(() {
        _needsReview = true;
        _saveError =
            'Dokumen sebelumnya sudah tidak tersedia. '
            'Jangan ulangi pembuatan lama. Tinjau data terbaru terlebih dahulu.';
      });
      return;
    }
    FocusScope.of(context).unfocus();
    final item =
        pending ??
        AppDocument(
          id: original?.id ?? (_createId ??= store.nextDocumentId()),
          title: _titleController.text.trim(),
          category: _category,
          fileName: _fileNameController.text.trim(),
          version: _versionController.text.trim(),
          updatedAt: store.referenceInstantUtc,
          notes: _notesController.text.trim(),
        );
    setState(() {
      _saving = true;
      _saveError = null;
      if (store.cloudDocumentFiles != null && _pdf != null) {
        _pdfProgress = 'Mengunggah dan memeriksa PDF…';
      }
    });
    // Capture before awaiting: the form can be disposed by showTab().
    final onLateResult = widget.onLateResult;
    final activeStore = store;
    final creating = _creating;
    final successMessage = _successMessage;
    try {
      if (store.allowsLocalWrites) {
        store.saveDocument(item);
        if (_routeCurrent) Navigator.pop(context, _successMessage);
        return;
      }
      final result = await activeStore.saveDocumentRemote(
        item,
        creating ? SaveMode.create : SaveMode.update,
        expectedRevision: creating ? null : widget.revisionAtDraftOpen,
        pdf: _pdf,
      );
      _finishSave(result, successMessage, onLateResult);
    } on PdfOperationUncertain catch (error) {
      const message =
          'Hasil simpan PDF belum terkonfirmasi. Periksa server sebelum meneruskan.';
      if (!_canManageActiveSheet) {
        onLateResult(message);
        return;
      }
      setState(() {
        _pdfRecoveryId = error.operationId;
        _canResumePdf = false;
        _saveError = message;
      });
    } on RepositoryFailure catch (error) {
      if (!_canManageActiveSheet) {
        if (error.issue != RepositoryIssue.authentication) {
          onLateResult(
            error.writeOutcomeUnknown
                ? 'Hasil simpan dokumen belum terkonfirmasi. '
                      'Periksa data terbaru sebelum mencoba lagi.'
                : error.issue.message,
          );
        }
        return;
      }
      setState(() {
        _accountRecovery |= _authSnapshotLost;
        if (error.writeOutcomeUnknown && _creating) {
          _pendingCreate = item;
          _seenPendingCreate |= store.documentById(item.id) != null;
          _saveError =
              'Hasil simpan belum terkonfirmasi. '
              'Coba lagi dengan ID dan isian yang sama. '
              '${error.issue.message}';
        } else if (error.writeOutcomeUnknown) {
          _needsReview = true;
          _saveError =
              'Hasil perubahan belum terkonfirmasi. '
              'Muat ulang dan tinjau data terbaru sebelum mencoba lagi. '
              '${error.issue.message}';
        } else {
          _needsReview =
              error.issue == RepositoryIssue.revisionConflict ||
              error.issue == RepositoryIssue.createConflict ||
              error.issue == RepositoryIssue.unavailable ||
              error.issue == RepositoryIssue.authentication;
          _saveError = error.issue.message;
          if (_pendingCreate != null && !_needsReview) {
            _saveError =
                '${error.issue.message} '
                'Retry tetap menggunakan ID dan isian awal.';
          }
        }
      });
    } on ArgumentError catch (error) {
      if (_routeActive) {
        setState(() => _saveError = error.message.toString());
      } else {
        onLateResult(RepositoryIssue.unexpected.message);
      }
    } on StateError catch (error) {
      if (_routeActive) {
        setState(() => _saveError = error.message);
      } else {
        onLateResult(RepositoryIssue.unexpected.message);
      }
    } catch (_) {
      if (_routeActive) {
        setState(() {
          _needsReview = store.isConnected;
          _saveError = RepositoryIssue.unexpected.message;
        });
      } else {
        onLateResult(RepositoryIssue.unexpected.message);
      }
    } finally {
      _clearSaveProgress();
    }
  }
}
