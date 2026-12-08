import 'package:jobtrail/data/jobtrail_repository.dart';
import 'package:jobtrail/models/agenda.dart';
import 'package:jobtrail/models/app_document.dart';
import 'package:jobtrail/models/application.dart';
import 'package:jobtrail/models/recruitment_status.dart';
import 'package:jobtrail/models/status_history.dart';

/// Offline visual and acceptance fixture from the design freeze.
JobTrailSnapshot frozenV2Snapshot() {
  const applied = RecruitmentStatus.applied;
  const screening = RecruitmentStatus.screening;
  const interview = RecruitmentStatus.interview;
  final day = DateTime.utc(2026, 11, 16);
  final records = [
    (
      'bi',
      'Bank Indonesia',
      'Data Analyst Intern',
      12,
      applied,
      'Situs perusahaan',
      <String>[],
    ),
    (
      'gojek',
      'Gojek',
      'Product Management Intern',
      11,
      screening,
      'LinkedIn',
      ['doc-legacy'],
    ),
    (
      'google',
      'Google',
      'Product Design Intern',
      10,
      interview,
      'LinkedIn',
      ['doc-cv'],
    ),
    (
      'traveloka',
      'Traveloka',
      'UI/UX Designer Intern',
      10,
      RecruitmentStatus.test,
      'Glints',
      ['doc-portfolio'],
    ),
    (
      'bca',
      'BCA',
      'IT Business Analyst Intern',
      8,
      RecruitmentStatus.offering,
      'Jobstreet',
      ['doc-cv'],
    ),
    (
      'telkom',
      'Telkom Indonesia',
      'Data Scientist Intern',
      7,
      applied,
      'Situs perusahaan',
      ['doc-data'],
    ),
    (
      'shopee',
      'Shopee',
      'Business Intelligence Intern',
      5,
      RecruitmentStatus.rejected,
      'LinkedIn',
      <String>[],
    ),
    (
      'arunika',
      'Arunika Data Nusantara',
      'Data Analyst Intern',
      4,
      screening,
      'Lainnya',
      ['doc-missing'],
    ),
  ];
  final applications = [
    for (final (id, company, position, appliedDay, status, source, links)
        in records)
      Application(
        id: id,
        company: company,
        position: position,
        source: source,
        appliedAt: DateTime.utc(2026, 11, appliedDay),
        status: status,
        location: 'Jakarta',
        workType: WorkType.hybrid,
        documentIds: links,
      ),
  ];

  return JobTrailSnapshot(
    referenceDate: day,
    referenceInstantUtc: DateTime.utc(2026, 11, 16, 2),
    applications: applications,
    agendas: [
      Agenda(
        id: 'interview',
        applicationId: 'google',
        type: AgendaType.interview,
        scheduledAt: DateTime.utc(2026, 11, 18, 3),
        locationOrLink: 'Google Meet',
        revision: 1,
      ),
      Agenda(
        id: 'test',
        applicationId: 'traveloka',
        type: AgendaType.test,
        scheduledAt: DateTime.utc(2026, 11, 19, 7),
        locationOrLink: 'Daring',
        revision: 1,
      ),
    ],
    documents: [
      for (final (id, name, category, version) in const [
        ('doc-cv', 'CV_Nara_2026.pdf', DocumentCategory.cvResume, '2'),
        (
          'doc-portfolio',
          'Portofolio_Nara.pdf',
          DocumentCategory.portfolio,
          '1',
        ),
        ('doc-data', 'CV_Data_Analyst.pdf', DocumentCategory.cvResume, '1'),
        (
          'doc-legacy',
          'Portofolio_Magang_2024',
          DocumentCategory.portfolio,
          '—',
        ),
        ('doc-missing', 'CV_Lama.pdf', DocumentCategory.cvResume, '—'),
      ])
        // The model requires a date. Use the fixture anchor for metadata with
        // no confirmed update timestamp. No corresponding PDF bytes exist.
        AppDocument(
          id: id,
          title: name,
          category: category,
          fileName: name,
          version: version,
          updatedAt: day,
          revision: 1,
        ),
    ],
    history: [
      for (final (status, historyDay) in [
        (interview, 16),
        (screening, 13),
        (applied, 10),
      ])
        StatusHistory(
          id: 'google-$historyDay',
          applicationId: 'google',
          status: status,
          changedAt: DateTime.utc(2026, 11, historyDay, 2),
        ),
    ],
    applicationRevisions: {for (final app in applications) app.id: 1},
    hasEntityRevisions: true,
  );
}
