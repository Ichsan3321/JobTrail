part of 'documents_screen.dart';

class _FileCatalogRow extends StatelessWidget {
  const _FileCatalogRow({
    super.key,
    required this.document,
    required this.repository,
    required this.linkCount,
    required this.selected,
    required this.onOpen,
  });

  final AppDocument document;
  final DocumentBinaryRepository repository;
  final int linkCount;
  final bool selected;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final file = repository.fileFor(document);
    final theme = Theme.of(context);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected
            ? AppPalette.of(context).primaryLight
            : AppPalette.of(context).white,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(12),
          focusColor: AppPalette.of(context).border,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected
                    ? AppPalette.of(context).primary
                    : AppPalette.of(context).border,
              ),
            ),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: DocumentThumbnail(
                    key: ValueKey(file),
                    read: file == null ? null : () => repository.readFile(file),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        document.category.label,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppPalette.of(context).primaryDark,
                        ),
                      ),
                      Text(document.title, style: theme.textTheme.titleSmall),
                      Text(document.fileName, style: theme.textTheme.bodySmall),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 3,
                        children: [
                          Text(
                            file == null ? 'Tanpa file' : pdfSize(file.size),
                          ),
                          Text('v${document.version}'),
                          if (linkCount > 0) Text('$linkCount lamaran'),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  selected ? Icons.check : Icons.chevron_right,
                  color: AppPalette.of(context).primaryDark,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
