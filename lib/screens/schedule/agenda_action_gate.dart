import 'package:flutter/foundation.dart';

import '../../data/jobtrail_store.dart';

/// Local/demo activation is explicit. A connected build also needs the
/// server's revision contract and a currently writable account snapshot.
abstract final class AgendaActionGate {
  static const _localActivation = bool.fromEnvironment(
    'JOBTRAIL_ENABLE_CONNECTED_AGENDA_ACTIONS',
  );

  @visibleForTesting
  static bool? debugRemoteApprovedOverride;

  static bool get remoteApproved =>
      debugRemoteApprovedOverride ?? _localActivation;

  static bool canChange(JobTrailStore store, String id) {
    final agenda = store.agendaById(id);
    if (agenda == null || store.applicationById(agenda.applicationId) == null) {
      return false;
    }
    return store.allowsLocalWrites ||
        (remoteApproved &&
            store.hasCurrentAgendaSnapshot &&
            (agenda.revision ?? 0) > 0 &&
            !store.agendaMutationPending(id));
  }

  static const gatedNote =
      'Aksi agenda tersedia setelah data server terbaru siap.';
}
