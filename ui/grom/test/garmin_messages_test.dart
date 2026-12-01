import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grom/l10n/app_localizations.dart';
import 'package:grom/l10n/garmin_messages.dart';
import 'package:grom/services/garmin_api_client.dart';
import 'package:grom/services/garmin_sync_service.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('ru'));

  test('matches the Strava success and empty-result wording', () {
    expect(
      garminSyncMessage(l10n, const GarminSyncResult(created: 3, summaries: 1)),
      'Импортировано тренировок: 3',
    );
    for (final skipped in [0, 10]) {
      expect(
        garminSyncMessage(l10n, GarminSyncResult(skipped: skipped)),
        'Новых тренировок не найдено',
      );
    }
  });

  test('describes failures and preserves the partial import count', () {
    const problem = GarminProblem.track;
    expect(
      garminSyncMessage(l10n, const GarminSyncResult(problem: problem)),
      l10n.garminTrackFailed,
    );
    expect(
      garminSyncMessage(
        l10n,
        const GarminSyncResult(created: 2, skipped: 5, problem: problem),
      ),
      'Импортировано тренировок: 2. ${l10n.garminTrackFailed}',
    );
  });

  test('does not show a sync result after cancellation', () {
    expect(
      garminSyncMessage(l10n, const GarminSyncResult(cancelled: true)),
      isNull,
    );
  });
}
