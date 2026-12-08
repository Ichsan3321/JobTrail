import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobtrail/core/theme/app_theme.dart';
import 'package:jobtrail/data/company_directory.dart';
import 'package:jobtrail/data/supabase_jobtrail_repository.dart';
import 'package:jobtrail/models/application.dart';
import 'package:jobtrail/models/recruitment_status.dart';
import 'package:jobtrail/screens/application_form/company_directory_field.dart';

import 'jobtrail_repository_test.dart' as repository_fixture show appId, wire;

const _company = CompanyIdentity(
  id: '254900BR956G2OHVOM21',
  name: 'PT Bank Central Asia Tbk.',
  country: 'ID',
  aliases: ['Bank Central Asia'],
);

class _Directory implements CompanyDirectory {
  final pending = <String, Completer<List<CompanyIdentity>>>{};

  @override
  Future<List<CompanyIdentity>> search(String input) =>
      pending.putIfAbsent(input, Completer.new).future;
}

Future<void> _widget(
  WidgetTester tester,
  _Directory directory,
  TextEditingController controller, {
  Brightness brightness = Brightness.light,
  ValueChanged<String?>? onSelected,
}) async {
  String? current;
  await tester.pumpWidget(
    MaterialApp(
      theme: brightness == Brightness.light
          ? AppTheme.light
          : AppTheme.midnight,
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => SingleChildScrollView(
            child: CompanyDirectoryField(
              controller: controller,
              directory: directory,
              selectedId: current,
              onSelected: (value) {
                setState(() => current = value);
                onSelected?.call(value);
              },
              enabled: true,
              inputBuilder: (focus, onChanged, manual) => TextFormField(
                controller: controller,
                focusNode: focus,
                onChanged: onChanged,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextFormField), text);
  await tester.pump(const Duration(milliseconds: 250));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('real licensed asset exceeds coverage and searches deterministic legal names', () async {
    final bundle = jsonDecode(
      await rootBundle.loadString(BundledCompanyDirectory.assetPath),
    ) as Map<String, dynamic>;
    final companies = (bundle['companies'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    expect(bundle['license'], 'CC0-1.0');
    expect(companies.length, greaterThanOrEqualTo(2000));
    expect(
      companies.where((item) => item['country'] == 'ID').length,
      greaterThan(500),
    );
    final ids = companies.map((item) => item['id'] as String).toSet();
    expect(ids.length, companies.length);
    for (final id in ids) {
      final digits = id
          .split('')
          .map(
            (char) =>
                int.tryParse(char)?.toString() ??
                (char.codeUnitAt(0) - 55).toString(),
          )
          .join();
      expect(BigInt.parse(digits) % BigInt.from(97), BigInt.one);
    }
    final withAliases = companies.firstWhere(
      (item) => (item['aliases'] as List).isNotEmpty,
    );
    final directory = BundledCompanyDirectory();
    expect((await directory.search(_company.id)).single.id, _company.id);
    expect((await directory.search('BANK CENTRAL ASIA')).first.id, _company.id);
    expect((await directory.search('central asia')).first.id, _company.id);
    final aliasMatch = await directory.search(
      (withAliases['aliases'] as List).first as String,
    );
    expect(aliasMatch.map((result) => result.id), contains(withAliases['id']));
    expect(await directory.search('no such registry entity 83125'), isEmpty);
  });

  testWidgets(
    'stale results cannot replace the current query and keyboard selects',
    (tester) async {
      final directory = _Directory();
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      String? selected;
      await _widget(
        tester,
        directory,
        controller,
        onSelected: (value) => selected = value,
      );
      await _type(tester, 'Bank');
      expect(find.text('Mencari perusahaan…'), findsOneWidget);
      final previous = directory.pending['Bank']!;
      await _type(tester, 'Central');
      directory.pending['Central']!.complete(const [_company]);
      await tester.pump();
      expect(find.text(_company.name), findsOneWidget);
      previous.complete(const []);
      await tester.pump();
      expect(find.text(_company.name), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(selected, _company.id);
      expect(controller.text, _company.name);
      expect(find.text('Perusahaan dipilih'), findsOneWidget);
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets(
      'empty, unavailable and manual fallback are usable in ' + brightness.name,
      (tester) async {
        final directory = _Directory();
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await _widget(tester, directory, controller, brightness: brightness);
        await _type(tester, 'No match');
        directory.pending['No match']!.complete(const []);
        await tester.pump();
        expect(find.text('Tidak ada perusahaan yang cocok.'), findsOneWidget);
        await _type(tester, 'Unavailable');
        directory.pending['Unavailable']!.completeError(
          StateError('offline asset unavailable'),
        );
        await tester.pump();
        expect(
          find.text('Pencarian perusahaan belum tersedia.'),
          findsOneWidget,
        );
        expect(find.text('Coba lagi'), findsOneWidget);
        final manual = find.byKey(const ValueKey('company-manual-entry'));
        await tester.tap(manual);
        expect(controller.text, 'Unavailable');
        await _type(tester, 'Perusahaan Manual');
        expect(directory.pending.containsKey('Perusahaan Manual'), isFalse);
        expect(
          find.text('Masukkan nama perusahaan secara manual.'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  test(
    'repository selects company-aware writes only after advertised snapshot',
    () async {
      final rpcCalls = <String>[];
      Map<String, Object?> lastArguments = {};
      var capable = false;
      final repository = SupabaseJobTrailRepository((name, arguments) async {
        rpcCalls.add(name);
        lastArguments = arguments;
        if (name == 'jobtrail_load_snapshot') {
          final wire = repository_fixture.wire(company: _company.name);
          if (capable) {
            wire['company_identity_version'] = 1;
            final application = (wire['applications'] as List).single as Map;
            application['company_lei'] = _company.id;
          }
          return wire;
        }
        return {
          'id': repository_fixture.appId,
          'revision': 8,
          'replayed': false,
        };
      }, isActive: () => true);
      final draft = ApplicationDraft(
        company: _company.name,
        companyId: _company.id,
        position: 'Engineer',
        source: 'Lainnya',
        appliedAt: DateTime.utc(2026, 11, 23),
        status: RecruitmentStatus.applied,
        location: 'Surabaya',
        workType: WorkType.hybrid,
      );
      await repository.loadSnapshot();
      await repository.createApplication(repository_fixture.appId, draft);
      expect(rpcCalls.last, 'jobtrail_create_application');
      expect(lastArguments, isNot(contains('p_company_lei')));
      capable = true;
      final snapshot = await repository.loadSnapshot();
      expect(snapshot.applications.single.companyId, _company.id);
      await repository.updateApplication(repository_fixture.appId, 7, draft);
      expect(rpcCalls.last, 'jobtrail_update_application_company');
      expect(lastArguments['p_company_lei'], _company.id);
      expect(lastArguments['p_source'], 'Lainnya');
      expect(lastArguments['p_expected_revision'], 7);
    },
  );
}
