import '../services/garmin_api_client.dart';
import '../services/garmin_sync_service.dart';
import 'app_localizations.dart';

String garminProblemMessage(AppLocalizations l10n, GarminProblem problem) =>
    switch (problem) {
      GarminProblem.authorization => l10n.garminKeyRejected,
      GarminProblem.rateLimit => l10n.garminRateLimited,
      GarminProblem.track => l10n.garminTrackFailed,
      GarminProblem.storage => l10n.garminStorageFailed,
      GarminProblem.grom => l10n.garminUploadFailed,
      GarminProblem.request => l10n.garminRequestFailed,
    };

String? garminSyncMessage(AppLocalizations l10n, GarminSyncResult result) {
  if (result.cancelled) return null;

  final problem = result.problem;
  if (problem != null) {
    final message = garminProblemMessage(l10n, problem);
    return result.created > 0
        ? l10n.apiSyncPartialImport(
            l10n.apiSyncImported(result.created), message)
        : message;
  }

  return result.created > 0
      ? l10n.apiSyncImported(result.created)
      : l10n.apiSyncNoNewWorkouts;
}
