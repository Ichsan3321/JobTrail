import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_palette.dart';
import '../../data/company_directory.dart';

typedef CompanyInputBuilder = Widget Function(
  FocusNode focusNode,
  ValueChanged<String> onChanged,
  bool manual,
);

/// The field accepts manual names. A suggestion adds a separate stable
/// legal-entity ID without changing the listing source.
class CompanyDirectoryField extends StatefulWidget {
  const CompanyDirectoryField({
    super.key,
    required this.controller,
    required this.directory,
    required this.inputBuilder,
    required this.onSelected,
    required this.selectedId,
    required this.enabled,
  });

  final TextEditingController controller;
  final CompanyDirectory directory;
  final CompanyInputBuilder inputBuilder;
  final ValueChanged<String?> onSelected;
  final String? selectedId;
  final bool enabled;

  @override
  State<CompanyDirectoryField> createState() => _CompanyDirectoryFieldState();
}

class _CompanyDirectoryFieldState extends State<CompanyDirectoryField> {
  final _focus = FocusNode(debugLabel: 'Company input');
  Timer? _debounce;
  int _request = 0;
  int _highlight = -1;
  List<CompanyIdentity>? _options;
  CompanyIdentity? _selected;
  bool _manual = false;
  bool _loading = false;
  bool _unavailable = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_focusChanged);
  }

  @override
  void didUpdateWidget(CompanyDirectoryField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled || widget.directory != oldWidget.directory) {
      _clearQuery();
    }
    if (_selected?.id != widget.selectedId) _selected = null;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _focus.dispose();
    super.dispose();
  }

  void _clearQuery() {
    _debounce?.cancel();
    _request++;
    _options = null;
    _loading = false;
    _unavailable = false;
    _highlight = -1;
  }

  void _focusChanged() {
    if (_focus.hasFocus &&
        widget.enabled &&
        widget.selectedId == null &&
        !_manual) {
      _query(widget.controller.text);
    } else if (!_focus.hasFocus && mounted && _loading) {
      setState(() {
        _debounce?.cancel();
        _request++;
        _loading = false;
      });
    }
  }

  void _changed(String value) {
    widget.onSelected(null);
    _query(value);
  }

  void _query(String value) {
    final query = value.trim();
    setState(() {
      _clearQuery();
      if (_manual || query.length < 2 || !widget.enabled) return;
      _loading = true;
      final request = _request;
      _debounce = Timer(const Duration(milliseconds: 240), () async {
        List<CompanyIdentity>? matches;
        try {
          matches = await widget.directory
              .search(query)
              .timeout(const Duration(seconds: 4));
        } catch (_) {
          // The editable field and manual action remain usable if the
          // optional catalog cannot be loaded.
        }
        if (!mounted || request != _request || !widget.enabled) return;
        setState(() {
          _options = matches;
          _unavailable = matches == null;
          _loading = false;
        });
      });
    });
  }

  void _choose(CompanyIdentity company) {
    setState(() {
      _clearQuery();
      _selected = company;
      widget.controller.value = TextEditingValue(
        text: company.name,
        selection: TextSelection.collapsed(offset: company.name.length),
      );
    });
    widget.onSelected(company.id);
    _focus.unfocus();
  }

  void _toggleManual() {
    setState(() {
      _manual = !_manual;
      _selected = null;
    });
    widget.onSelected(null);
    _query(widget.controller.text);
    _focus.requestFocus();
  }

  KeyEventResult _keys(FocusNode node, KeyEvent event) {
    final options = _options;
    if (!_focus.hasPrimaryFocus ||
        event is! KeyDownEvent ||
        options == null ||
        options.isEmpty) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      setState(() => _highlight = (_highlight + 1) % options.length);
    } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      setState(
        () =>
            _highlight = _highlight <= 0 ? options.length - 1 : _highlight - 1,
      );
    } else if (event.logicalKey == LogicalKeyboardKey.enter &&
        _highlight >= 0) {
      _choose(options[_highlight]);
    } else if (event.logicalKey == LogicalKeyboardKey.escape) {
      setState(_clearQuery);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final text = colors.typography;
    final selected = widget.selectedId != null;
    final options = _options;
    final message = switch ((
      _manual,
      selected,
      _loading,
      _unavailable,
      options,
    )) {
      (true, _, _, _, _) => 'Masukkan nama perusahaan secara manual.',
      (_, true, _, _, _) => 'Perusahaan dipilih',
      (_, _, true, _, _) => 'Mencari perusahaan…',
      (_, _, _, true, _) => 'Pencarian perusahaan belum tersedia.',
      (_, _, _, _, final list?) =>
        list.isEmpty ? 'Tidak ada perusahaan yang cocok.' : 'Hasil pencarian',
      _ => 'Cari perusahaan',
    };
    return Focus(
      canRequestFocus: false,
      onKeyEvent: _keys,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border.all(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              widget.inputBuilder(_focus, _changed, _manual),
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Text(message, style: text.caption),
              ),
              if (selected)
                _CompanyResult(
                  name: widget.controller.text,
                  subtitle: _selected?.countryLabel ?? 'Identitas direktori',
                ),
              if (!selected && options != null && widget.enabled)
                for (var index = 0; index < options.length; index++)
                  _CompanyResult(
                    key: ValueKey('company-option-' + options[index].id),
                    name: options[index].name,
                    subtitle: options[index].countryLabel,
                    highlighted: index == _highlight,
                    onTap: () => _choose(options[index]),
                  ),
              Center(
                child: TextButton(
                  key: const ValueKey('company-manual-entry'),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: widget.enabled ? _toggleManual : null,
                  child: Text(
                    _manual
                        ? 'Cari di direktori'
                        : 'Masukkan nama secara manual',
                  ),
                ),
              ),
              if (_unavailable && widget.enabled)
                Center(
                  child: TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: () => _query(widget.controller.text),
                    child: const Text('Coba lagi'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompanyResult extends StatelessWidget {
  const _CompanyResult({
    super.key,
    required this.name,
    required this.subtitle,
    this.onTap,
    this.highlighted = false,
  });

  final String name;
  final String subtitle;
  final VoidCallback? onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    return Material(
      color: highlighted ? colors.primaryContainer : colors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colors.fallbackSurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const ExcludeSemantics(
                  child: Icon(Icons.business, size: 24),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: colors.typography.cardTitle),
                    Text(subtitle, style: colors.typography.caption),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
