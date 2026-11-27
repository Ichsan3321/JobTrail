import 'package:flutter/foundation.dart';

import '../../data/jobtrail_store.dart';

/// W13-024 single gate for S05 agenda "Ubah"/"Hapus".
///
/// Mock mode always allows them (in-memory store). Backend mode additionally
/// needs a loaded snapshot, a captured server revision for the agenda
/// (`store.agendaRevision(id)`, null before the revision migration) and the
/// lead's separate activation approval below.
abstract final class AgendaActionGate {
  // ACTIVATION POINT (W13-024): flip to `true` only after the lead approves
  // hosted agenda update/delete (contract deployed, smoke and two-account
  // scenario passed, S05 UI reviewed; docs/ENTITY_REVISION_CONTRACT.md).
  // Nothing else needs to change: the remote paths
  // (`saveAgendaRemote(…, SaveMode.update, expectedRevision:)` and
  // `deleteAgendaRemote(id, expectedRevision)`) are already wired and tested.
  static const bool _remoteApproved = false;

  /// Test-only override of [_remoteApproved]. Production code never sets it;
  /// tests must reset it to null in tearDown.
  @visibleForTesting
  static bool? debugRemoteApprovedOverride;

  static bool get remoteApproved =>
      debugRemoteApprovedOverride ?? _remoteApproved;

  /// Whether the agenda [id] may be edited or deleted right now.
  static bool canChange(JobTrailStore store, String id) {
    if (store.allowsLocalWrites) return true;
    return remoteApproved &&
        store.isConnected &&
        store.hasSnapshot &&
        store.agendaRevision(id) != null;
  }

  /// Shown in the ⋮ menu while backend actions are gated.
  static const gatedNote =
      'Ubah dan hapus agenda belum tersedia untuk data server.';
}
