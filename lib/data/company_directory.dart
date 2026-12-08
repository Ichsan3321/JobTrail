import 'dart:convert';

import 'package:flutter/services.dart';

/// A legal entity backed by GLEIF. Logo art is only supplied when separately
/// licensed and reviewed. The registry data does not grant logo rights.
class CompanyIdentity {
  const CompanyIdentity({
    required this.id,
    required this.name,
    required this.country,
    this.aliases = const [],
  });

  final String id;
  final String name;
  final String country;
  final List<String> aliases;

  String get countryLabel => switch (country) {
    'ID' => 'Indonesia',
    'SG' => 'Singapura',
    'MY' => 'Malaysia',
    'TH' => 'Thailand',
    'PH' => 'Filipina',
    'AU' => 'Australia',
    _ => country,
  };
}

abstract interface class CompanyDirectory {
  Future<List<CompanyIdentity>> search(String input);
}

class BundledCompanyDirectory implements CompanyDirectory {
  BundledCompanyDirectory({AssetBundle? bundle})
    : _bundle = bundle ?? rootBundle;
  static final instance = BundledCompanyDirectory();
  static const assetPath = 'assets/companies/gleif_directory.json';

  final AssetBundle _bundle;
  Future<List<_DirectoryEntry>>? _pending;
  List<_DirectoryEntry>? _entries;

  Future<List<_DirectoryEntry>> _load() async {
    final raw = jsonDecode(await _bundle.loadString(assetPath));
    if (raw is! Map<String, dynamic> || raw['companies'] is! List<dynamic>) {
      throw const FormatException('Invalid company directory');
    }
    final result = <_DirectoryEntry>[];
    final ids = <String>{};
    for (final item in raw['companies'] as List<dynamic>) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Invalid company directory record');
      }
      final id = item['id'];
      final name = item['name'];
      final country = item['country'];
      final aliases = item['aliases'];
      if (id is! String ||
          !RegExp(r'^[A-Z0-9]{18}[0-9]{2}$').hasMatch(id) ||
          !ids.add(id) ||
          name is! String ||
          name.trim().isEmpty ||
          country is! String ||
          !RegExp(r'^[A-Z]{2}$').hasMatch(country) ||
          aliases is! List<dynamic> ||
          !aliases.every(
            (alias) => alias is String && alias.trim().isNotEmpty,
          )) {
        throw const FormatException('Invalid company directory record');
      }
      result.add(
        _DirectoryEntry(
          CompanyIdentity(
            id: id,
            name: name,
            country: country,
            aliases: List.unmodifiable(aliases.cast<String>()),
          ),
        ),
      );
    }
    if (result.isEmpty) throw const FormatException('Empty company directory');
    return List.unmodifiable(result);
  }

  Future<List<_DirectoryEntry>> _index() async {
    final cached = _entries;
    if (cached != null) return cached;
    final pending = _pending ??= _load();
    try {
      return _entries = await pending;
    } finally {
      if (identical(_pending, pending)) _pending = null;
    }
  }

  @override
  Future<List<CompanyIdentity>> search(String input) async {
    final query = _normalize(input);
    if (query.length < 2) return const [];
    final entries = await _index();
    final matches = <({CompanyIdentity company, int rank})>[];
    for (final entry in entries) {
      final rank = entry.rank(query);
      if (rank != null) matches.add((company: entry.company, rank: rank));
    }
    matches.sort((left, right) {
      final relevance = left.rank.compareTo(right.rank);
      if (relevance != 0) return relevance;
      if (left.company.country != right.company.country) {
        if (left.company.country == 'ID') return -1;
        if (right.company.country == 'ID') return 1;
      }
      final name = left.company.name.toLowerCase().compareTo(
        right.company.name.toLowerCase(),
      );
      return name != 0 ? name : left.company.id.compareTo(right.company.id);
    });
    return List.unmodifiable(matches.take(6).map((match) => match.company));
  }
}

String _normalize(String value) => value
    .toLowerCase()
    .replaceAll(RegExp(r'[\s.,/&()\u2019\u2013\u2014-]+'), ' ')
    .trim();

class _DirectoryEntry {
  _DirectoryEntry(this.company)
    : names = {
        _normalize(company.name),
        _normalize(company.name)
            .replaceFirst(RegExp(r'^(pt|perseroan terbatas) '), '')
            .replaceFirst(RegExp(r' (persero|tbk)$'), ''),
        ...company.aliases.map(_normalize),
        company.id.toLowerCase(),
      };

  final CompanyIdentity company;
  final Set<String> names;

  int? rank(String query) {
    if (names.contains(query)) return 0;
    if (names.any((name) => name.startsWith(query))) return 1;
    if (names.any((name) => name.contains(' $query'))) return 2;
    if (names.any((name) => name.contains(query))) return 3;
    return null;
  }
}
