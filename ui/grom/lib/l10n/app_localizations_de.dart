// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'Grom';

  @override
  String get home => 'Startseite';

  @override
  String get homeTabFeed => 'Feed';

  @override
  String get homeTabMyWorkouts => 'Meine Trainings';

  @override
  String get filterWorkouts => 'Filter';

  @override
  String get myWorkoutsLayoutList => 'Liste';

  @override
  String get myWorkoutsLayoutCards => 'Karten';

  @override
  String get noWorkoutsMatchSportFilter =>
      'Keine Trainings für die ausgewählten Sportarten';

  @override
  String get welcomeDescription =>
      'Trainings, Ausrüstung und Freundes-Feed auf dem eigenen Server.';

  @override
  String get welcomeInstructions =>
      'Melden Sie sich an oder registrieren Sie sich, um zu beginnen.';

  @override
  String get welcomeMobileServerHint =>
      'Auf dem Mobiltelefon geben Sie die Adresse des Grom-Servers ein.';

  @override
  String get signIn => 'Anmelden';

  @override
  String get register => 'Registrieren';

  @override
  String get signOut => 'Abmelden';

  @override
  String get settings => 'Einstellungen';

  @override
  String get add => 'Hinzufügen';

  @override
  String welcomeUser(String nickname) {
    return 'Willkommen, $nickname!';
  }

  @override
  String get registrationSuccessful =>
      'Registrierung erfolgreich. Bitte melden Sie sich an.';

  @override
  String get signedOut => 'Sie haben sich abgemeldet';

  @override
  String get sessionExpired =>
      'Ihre Sitzung ist abgelaufen. Bitte melden Sie sich erneut an.';

  @override
  String signedInAs(String nickname) {
    return 'Angemeldet als $nickname';
  }

  @override
  String get failedToSignIn => 'Anmeldung fehlgeschlagen';

  @override
  String get failedToRegister => 'Registrierung fehlgeschlagen';

  @override
  String get enterEmail => 'E-Mail eingeben';

  @override
  String get enterValidEmail => 'Gültige E-Mail eingeben';

  @override
  String get emailLabel => 'E-Mail *';

  @override
  String get enterPassword => 'Passwort eingeben';

  @override
  String get passwordLabel => 'Passwort *';

  @override
  String get enterNickname => 'Nickname eingeben';

  @override
  String get nicknameLabel => 'Nickname *';

  @override
  String get nameLabel => 'Vollständiger Name';

  @override
  String get passwordMinLength =>
      'Passwort muss mindestens 8 Zeichen lang sein';

  @override
  String get confirmPasswordLabel => 'Passwort bestätigen *';

  @override
  String get confirmPassword => 'Passwort bestätigen';

  @override
  String get passwordsDoNotMatch => 'Passwörter stimmen nicht überein';

  @override
  String get forgotPasswordLink => 'Passwort vergessen?';

  @override
  String get forgotPasswordTitle => 'Passwort zurücksetzen';

  @override
  String get forgotPasswordHint =>
      'Geben Sie die E-Mail Ihres Kontos ein. Falls sie registriert ist, senden wir einen Reset-Link. Öffnen Sie den Link im Browser, um ein neues Passwort zu wählen.';

  @override
  String get forgotPasswordSubmit => 'Reset-Link senden';

  @override
  String get forgotPasswordCheckEmail =>
      'Falls ein Konto mit dieser E-Mail existiert, wurde ein Reset-Link gesendet. Öffnen Sie ihn im Browser und melden Sie sich danach hier an.';

  @override
  String get forgotPasswordFailed =>
      'Passwort-Reset konnte nicht angefordert werden';

  @override
  String get captchaRequired => 'Bitte die Captcha-Prüfung abschließen';

  @override
  String get captchaNotRobot => 'Ich bin kein Roboter';

  @override
  String get resetPasswordTitle => 'Neues Passwort wählen';

  @override
  String get resetPasswordHint =>
      'Geben Sie ein neues Passwort für Ihr Konto ein.';

  @override
  String get resetPasswordSubmit => 'Passwort speichern';

  @override
  String get resetPasswordSuccess =>
      'Passwort aktualisiert. Bitte melden Sie sich an.';

  @override
  String get resetPasswordFailed =>
      'Passwort konnte nicht zurückgesetzt werden';

  @override
  String get resetPasswordInvalidToken =>
      'Dieser Reset-Link fehlt oder ist ungültig.';

  @override
  String get serverUrlLabel => 'Server-URL *';

  @override
  String get enterServerUrl => 'Server-URL eingeben';

  @override
  String get enterValidServerUrl => 'Gültigen Server-Host oder URL eingeben';

  @override
  String get serverUrlHint => 'example.com';

  @override
  String get chooseServerTooltip => 'Server wählen';

  @override
  String get chooseServerTitle => 'Server wählen';

  @override
  String get approvedServersSection => 'Freigegebene Server';

  @override
  String get recentServersSection => 'Zuletzt verwendete Server';

  @override
  String get serverPickerEmpty =>
      'Noch keine Server. Geben Sie eine URL ein oder melden Sie sich an, um eine zu merken.';

  @override
  String get language => 'Sprache';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageRussian => 'Русский';

  @override
  String get languageGerman => 'Deutsch';

  @override
  String get addWorkout => 'Training hinzufügen';

  @override
  String get workoutName => 'Trainingsname';

  @override
  String get workoutDescription => 'Beschreibung';

  @override
  String get workoutType => 'Trainingstyp';

  @override
  String get workoutDate => 'Datum';

  @override
  String get workoutStartTime => 'Startzeit';

  @override
  String get workoutDuration => 'Zeit';

  @override
  String get weeklyStatsAllSports => 'Alle Sportarten';

  @override
  String weeklyStatsDateRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String weeklyStatsHours(String value) {
    return '$value Std.';
  }

  @override
  String get weeklyStatsLoadFailed =>
      'Die wöchentliche Trainingsstatistik konnte nicht geladen werden.';

  @override
  String get weeklyStatsUnavailable =>
      'Die wöchentliche Trainingsstatistik ist nicht verfügbar.';

  @override
  String get workoutDistance => 'Distanz';

  @override
  String get workoutPace => 'Tempo';

  @override
  String get workoutPaceAvg => 'Ø Tempo';

  @override
  String get workoutPaceBest => 'Bestes Tempo';

  @override
  String get workoutElevationGain => 'Höhenmeter';

  @override
  String get workoutSpeedAvg => 'Ø Geschwindigkeit';

  @override
  String get workoutSpeedMax => 'Max. Geschwindigkeit';

  @override
  String get workoutSpeedChartTitle => 'Geschwindigkeit';

  @override
  String get workoutHeartRateChartTitle => 'Puls';

  @override
  String get workoutCadenceChartTitle => 'Kadenz';

  @override
  String get workoutTotalTime => 'Gesamtzeit';

  @override
  String get workoutHeartRateAvg => 'Ø Puls';

  @override
  String get workoutHeartRateMax => 'Max. Puls';

  @override
  String get workoutCadenceAvg => 'Ø Kadenz';

  @override
  String get workoutCadenceMax => 'Max. Kadenz';

  @override
  String cadenceRpm(String value) {
    return '$value U/min';
  }

  @override
  String cadenceStepsPerMin(String value) {
    return '$value Schritte/min';
  }

  @override
  String chartMinutes(String value) {
    return '$value Min';
  }

  @override
  String get workoutSteps => 'Schritte';

  @override
  String get workoutCalories => 'Kalorien';

  @override
  String elevationMeters(String value) {
    return '$value m';
  }

  @override
  String heartRateBpm(String value) {
    return '$value';
  }

  @override
  String stepsCount(String value) {
    return '$value';
  }

  @override
  String caloriesKcal(String value) {
    return '$value';
  }

  @override
  String get save => 'Speichern';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get ok => 'OK';

  @override
  String get selectWorkoutType => 'Trainingstyp auswählen';

  @override
  String get enterWorkoutName => 'Trainingsname eingeben';

  @override
  String get workoutSaved => 'Training gespeichert';

  @override
  String get failedToSaveWorkout => 'Training konnte nicht gespeichert werden';

  @override
  String get failedToLoadWorkouts => 'Trainings konnten nicht geladen werden';

  @override
  String get failedToLoadWorkoutLikes =>
      'Workout-Likes konnten nicht geladen werden';

  @override
  String get failedToUpdateWorkoutLike =>
      'Workout-Like konnte nicht aktualisiert werden';

  @override
  String get workoutLikeAction => 'Training liken';

  @override
  String get workoutNoLikesYet => 'Noch keine Likes';

  @override
  String workoutLikesTitle(String count) {
    return 'Likes ($count)';
  }

  @override
  String get failedToLoadWorkoutComments =>
      'Kommentare konnten nicht geladen werden';

  @override
  String get failedToAddWorkoutComment =>
      'Kommentar konnte nicht hinzugefügt werden';

  @override
  String get failedToDeleteWorkoutComment =>
      'Kommentar konnte nicht gelöscht werden';

  @override
  String get workoutCommentAction => 'Kommentare';

  @override
  String get workoutNoCommentsYet => 'Noch keine Kommentare';

  @override
  String workoutCommentsTitle(String count) {
    return 'Kommentare ($count)';
  }

  @override
  String get workoutCommentHint => 'Kommentar schreiben';

  @override
  String get addWorkoutCommentAction => 'Kommentar hinzufügen';

  @override
  String get deleteWorkoutCommentAction => 'Kommentar löschen';

  @override
  String get deleteWorkoutCommentTitle => 'Kommentar löschen?';

  @override
  String get deleteWorkoutCommentConfirm => 'Diesen Kommentar löschen?';

  @override
  String get retry => 'Erneut versuchen';

  @override
  String get expandMap => 'Karte vergrößern';

  @override
  String get addPhotos => 'Fotos hinzufügen';

  @override
  String photosSelected(int count) {
    return '$count Fotos ausgewählt';
  }

  @override
  String get removePhoto => 'Foto entfernen';

  @override
  String get failedToUploadPhotos => 'Fotos konnten nicht hochgeladen werden';

  @override
  String get closePhotoViewer => 'Schließen';

  @override
  String get collapseMap => 'Karte verkleinern';

  @override
  String get noWorkoutsYet => 'Sie haben noch keine Trainings';

  @override
  String get durationZero => '0 s';

  @override
  String get distanceZero => '0 km';

  @override
  String durationHours(int hours) {
    return '$hours Std';
  }

  @override
  String durationMinutes(int minutes) {
    return '$minutes Min';
  }

  @override
  String durationSeconds(int seconds) {
    return '$seconds s';
  }

  @override
  String distanceKilometers(String value) {
    return '$value km';
  }

  @override
  String distanceMeters(int value) {
    return '$value m';
  }

  @override
  String get selectDuration => 'Dauer auswählen';

  @override
  String get selectDistance => 'Distanz auswählen';

  @override
  String get hoursLabel => 'Stunden';

  @override
  String get minutesLabel => 'Minuten';

  @override
  String get secondsLabel => 'Sekunden';

  @override
  String get kilometersLabel => 'Kilometer';

  @override
  String get sportCategoryFoot => 'Laufsport';

  @override
  String get sportCategoryCycle => 'Radsport';

  @override
  String get sportCategoryStrength => 'Kraftsport';

  @override
  String get sportCategoryWater => 'Wassersport';

  @override
  String get sportCategoryWinter => 'Wintersport';

  @override
  String get sportCategoryTeam => 'Mannschaftssport';

  @override
  String get sportCategoryRacket => 'Schlägersport';

  @override
  String get sportCategoryOther => 'Andere Sportarten';

  @override
  String get sportTypeRun => 'Laufen';

  @override
  String get sportTypeHike => 'Hiking';

  @override
  String get sportTypeTrailRun => 'Trailrunning';

  @override
  String get sportTypeWheelchair => 'Rollstuhl';

  @override
  String get sportTypeWalk => 'Gehen';

  @override
  String get sportTypeNordicWalk => 'Nordic Walking';

  @override
  String get sportTypeRide => 'Radfahren';

  @override
  String get sportTypeEBikeRide => 'E-Bike';

  @override
  String get sportTypeMountainBikeRide => 'Mountainbike';

  @override
  String get sportTypeEMountainBikeRide => 'E-Mountainbike';

  @override
  String get sportTypeGravelRide => 'Gravel';

  @override
  String get sportTypeVelomobile => 'Velomobil';

  @override
  String get sportTypeHandcycle => 'Handbike';

  @override
  String get sportTypeCanoeing => 'Kanu';

  @override
  String get sportTypeStandUpPaddling => 'SUP';

  @override
  String get sportTypeKayaking => 'Kajak';

  @override
  String get sportTypePackraft => 'Packraft';

  @override
  String get sportTypeSurfing => 'Surfen';

  @override
  String get sportTypeKitesurf => 'Kitesurfen';

  @override
  String get sportTypeSwim => 'Schwimmen';

  @override
  String get sportTypeRowing => 'Rudern';

  @override
  String get sportTypeWindsurf => 'Windsurfen';

  @override
  String get sportTypeSail => 'Segeln';

  @override
  String get sportTypeIceSkate => 'Eislaufen';

  @override
  String get sportTypeNordicSki => 'Skilanglauf';

  @override
  String get sportTypeAlpineSki => 'Skifahren';

  @override
  String get sportTypeSnowboard => 'Snowboard';

  @override
  String get sportTypeBackcountrySki => 'Skitour';

  @override
  String get sportTypeIceHockey => 'Eishockey';

  @override
  String get sportTypeSnowshoe => 'Schneeschuhwandern';

  @override
  String get sportTypeWorkout => 'Workout';

  @override
  String get sportTypeGolf => 'Golf';

  @override
  String get sportTypeBadminton => 'Badminton';

  @override
  String get sportTypeElliptical => 'Crosstrainer';

  @override
  String get sportTypeBasketball => 'Basketball';

  @override
  String get sportTypeInlineSkate => 'Inlineskaten';

  @override
  String get sportTypeSkateboard => 'Skateboard';

  @override
  String get sportTypeTennis => 'Tennis';

  @override
  String get sportTypeStairStepper => 'Stepper';

  @override
  String get sportTypePadel => 'Padel';

  @override
  String get sportTypeRockClimbing => 'Klettern';

  @override
  String get sportTypeSoccer => 'Fußball';

  @override
  String get sportTypePickleball => 'Pickleball';

  @override
  String get sportTypeWeightTraining => 'Krafttraining';

  @override
  String get sportTypeVolleyball => 'Volleyball';

  @override
  String get sportTypeRollerSki => 'Rollerski';

  @override
  String get sportTypeSquash => 'Squash';

  @override
  String get sportTypeCrossfit => 'Crossfit';

  @override
  String get sportTypeYoga => 'Yoga';

  @override
  String get sportTypeDance => 'Tanz';

  @override
  String get sportTypeTableTennis => 'Tischtennis';

  @override
  String get sportTypePilates => 'Pilates';

  @override
  String get sportTypeRacquetball => 'Racquetball';

  @override
  String get sportTypeHiit => 'HIIT';

  @override
  String get sportTypeCricket => 'Cricket';

  @override
  String get workoutTrack => 'Track';

  @override
  String get selectTrackFile => 'FIT- oder GPX-Datei auswählen';

  @override
  String trackFileSelected(String filename) {
    return '$filename';
  }

  @override
  String get removeTrack => 'Track entfernen';

  @override
  String get invalidTrackFormat =>
      'Nur FIT- und GPX-Dateien werden unterstützt';

  @override
  String get failedToParseTrack => 'Trackdatei konnte nicht gelesen werden';

  @override
  String get trackMetadataApplied => 'Werte aus dem Track übernommen';

  @override
  String get shareTrackLoginRequired =>
      'Melden Sie sich an, um einen geteilten Track zu importieren';

  @override
  String get shareTrackReadFailed =>
      'Geteilte Datei konnte nicht gelesen werden';

  @override
  String get tabRecord => 'Aufzeichnen';

  @override
  String get tabManual => 'Manuell';

  @override
  String get recordStart => 'Aufzeichnen';

  @override
  String get recordPause => 'Pause';

  @override
  String get recordFinish => 'Beenden';

  @override
  String get recordingDuration => 'Dauer';

  @override
  String get currentSpeed => 'Geschwindigkeit';

  @override
  String speedKmh(String speed) {
    return '$speed km/h';
  }

  @override
  String paceMinKm(String pace) {
    return '$pace /km';
  }

  @override
  String get speedUnavailable => '—';

  @override
  String get locationPermissionDenied =>
      'Standortberechtigung ist für die Trackaufzeichnung erforderlich';

  @override
  String get notificationPermissionDenied =>
      'Benachrichtigungsberechtigung ist für die Aufzeichnung erforderlich';

  @override
  String get locationServicesDisabled =>
      'Aktivieren Sie die Ortungsdienste für die Trackaufzeichnung';

  @override
  String get openSettings => 'Einstellungen öffnen';

  @override
  String get discardRecordingTitle => 'Aufzeichnung verwerfen?';

  @override
  String get discardRecordingMessage =>
      'Die aktuelle Trackaufzeichnung geht verloren.';

  @override
  String get discardRecordingConfirm => 'Verwerfen';

  @override
  String get recordingNotificationTitle => 'Training wird aufgezeichnet';

  @override
  String get recordingNotificationText => 'Tippen, um zu Grom zurückzukehren';

  @override
  String get recordingNotificationChannelName => 'Trainingsaufzeichnung';

  @override
  String get recordingPausedNotificationText =>
      'Trainingsaufzeichnung pausiert';

  @override
  String get recordingAutoPausedNotificationText =>
      'Trainingsaufzeichnung automatisch pausiert';

  @override
  String get autoPauseEnabled => 'Autopause ein';

  @override
  String get autoPauseDisabled => 'Autopause aus';

  @override
  String get backgroundLocationRationale =>
      'Hintergrundstandort ermöglicht die Aufzeichnung, wenn Sie die App wechseln.';

  @override
  String get doNotDismissNotification =>
      'Benachrichtigung während der Aufzeichnung nicht entfernen';

  @override
  String get pushSocialChannelName => 'Sozial';

  @override
  String pushWorkoutLikedBody(String name) {
    return 'Benutzer $name hat ein Like gegeben';
  }

  @override
  String pushWorkoutLikedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Likes',
      one: '$count Like',
    );
    return '$_temp0';
  }

  @override
  String pushWorkoutCommentedBody(String name) {
    return 'Benutzer $name hat kommentiert';
  }

  @override
  String pushWorkoutCommentedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Kommentare',
      one: '$count Kommentar',
    );
    return '$_temp0';
  }

  @override
  String pushNewFollowerTitle(String name) {
    return 'Neuer Follower: $name';
  }

  @override
  String get recordingInProgress => 'Aufzeichnung läuft';

  @override
  String get restoreRecordingTitle => 'Aufzeichnung fortsetzen?';

  @override
  String get restoreRecordingMessage =>
      'Eine unvollständige Trainingsaufzeichnung wurde gefunden. Fortsetzen oder verwerfen?';

  @override
  String get restoreRecordingConfirm => 'Fortsetzen';

  @override
  String get restoreRecordingDiscard => 'Verwerfen';

  @override
  String get editWorkout => 'Bearbeiten';

  @override
  String get editWorkoutTitle => 'Training bearbeiten';

  @override
  String get deleteWorkout => 'Löschen';

  @override
  String get deleteWorkoutConfirm =>
      'Die Trainingseinheit wird endgültig gelöscht und kann nicht wiederhergestellt werden.';

  @override
  String get workoutDeleted => 'Trainingseinheit gelöscht';

  @override
  String get failedToDeleteWorkout =>
      'Trainingseinheit konnte nicht gelöscht werden';

  @override
  String get workoutActions => 'Trainingsaktionen';

  @override
  String get downloadTrackAsGpx => 'Track als GPX herunterladen';

  @override
  String get downloadTrackOriginal => 'Track (Original) herunterladen';

  @override
  String get downloadingTrack => 'Track wird heruntergeladen…';

  @override
  String get failedToDownloadTrack =>
      'Track konnte nicht heruntergeladen werden';

  @override
  String get trackSaved => 'Track gespeichert';

  @override
  String get failedToLoadWorkoutTrack =>
      'Trainingsstrecke konnte nicht geladen werden';

  @override
  String get userSearch => 'Benutzersuche';

  @override
  String get profile => 'Profil';

  @override
  String get searchUsersHint => 'Nickname oder @user@server';

  @override
  String get search => 'Suchen';

  @override
  String get follow => 'Folgen';

  @override
  String get unfollow => 'Entfolgen';

  @override
  String get following => 'Abonniert';

  @override
  String get followers => 'Follower';

  @override
  String followersCount(int count) {
    return 'Follower: $count';
  }

  @override
  String totalWorkouts(int count) {
    return 'Trainingseinheiten insgesamt: $count';
  }

  @override
  String followingCount(int count) {
    return 'Abonniert: $count';
  }

  @override
  String get followPending => 'Ausstehend';

  @override
  String get noUsersFound => 'Keine Benutzer gefunden';

  @override
  String get noOtherUsersOnServer =>
      'Auf diesem Server gibt es noch keine anderen Benutzer';

  @override
  String get noFollowingYet => 'Nichts abonniert';

  @override
  String get noFollowersYet => 'Keine Follower';

  @override
  String get searchByNicknameOrHandle =>
      'Suche nach Nickname oder Federations-Adresse (@user@server)';

  @override
  String workoutByAuthor(String author) {
    return 'Von $author';
  }

  @override
  String get failedToSearchUsers => 'Benutzersuche fehlgeschlagen';

  @override
  String get failedToLoadUsers => 'Benutzer konnten nicht geladen werden';

  @override
  String get failedToLoadProfile => 'Profil konnte nicht geladen werden';

  @override
  String get failedToLoadUserProfile =>
      'Benutzerprofil konnte nicht geladen werden';

  @override
  String get noWorkoutsFromUser => 'Noch keine Workouts';

  @override
  String get editProfile => 'Profil bearbeiten';

  @override
  String get profileActions => 'Profilaktionen';

  @override
  String get deleteWorkoutData => 'Trainings löschen';

  @override
  String get deleteWorkoutDataWarning =>
      'Alle Ihre gespeicherten Trainings samt Tracks, Fotos, Likes und Kommentaren werden dauerhaft von diesem Server gelöscht. Sie können Ihr Konto und Ihre Ausrüstung weiter nutzen.';

  @override
  String get deleteWorkoutDataSuccess => 'Trainingsdaten gelöscht';

  @override
  String get deleteWorkoutDataFailed =>
      'Es konnten nicht alle Trainingsdaten gelöscht werden';

  @override
  String get deleteAccount => 'Konto löschen';

  @override
  String get deleteAccountWarning =>
      'Alle Kontodaten, einschließlich Anmeldedaten für den Server, Trainings, Ausrüstung und verwandte Daten, werden unwiderruflich vom Server gelöscht.';

  @override
  String get deleteAccountPasswordLabel => 'Passwort';

  @override
  String get deleteAccountConfirm => 'Löschen';

  @override
  String get deleteAccountGoodbye => 'Auf Wiedersehen';

  @override
  String get deleteAccountFailed => 'Konto konnte nicht gelöscht werden';

  @override
  String get deleteAccountInvalidPassword => 'Ungültiges Passwort';

  @override
  String get profileSaved => 'Profil gespeichert';

  @override
  String get avatarUpdated => 'Avatar aktualisiert';

  @override
  String get failedToUploadAvatar => 'Avatar konnte nicht hochgeladen werden';

  @override
  String get cropAvatarTitle => 'Avatar zuschneiden';

  @override
  String get cropAvatarDone => 'Fertig';

  @override
  String get failedToSaveProfile => 'Profil konnte nicht gespeichert werden';

  @override
  String get equipment => 'Ausrüstung';

  @override
  String get addEquipment => 'Hinzufügen';

  @override
  String get selectEquipment => 'Ausrüstung auswählen';

  @override
  String get equipmentType => 'Typ';

  @override
  String get equipmentName => 'Bezeichnung';

  @override
  String get equipmentBrand => 'Marke';

  @override
  String get equipmentModel => 'Modell';

  @override
  String get equipmentWeight => 'Gewicht (kg)';

  @override
  String get equipmentNotes => 'Notizen';

  @override
  String get workoutEquipment => 'Ausrüstung';

  @override
  String get workoutDevice => 'Gerät';

  @override
  String get bikeType => 'Fahrradtyp';

  @override
  String get waterEquipmentType => 'Wasserausrüstungstyp';

  @override
  String get deleteEquipment => 'Löschen';

  @override
  String get deleteEquipmentConfirm =>
      'Diese Ausrüstung löschen? Sie wird aus allen Trainingseinheiten entfernt.';

  @override
  String get noEquipmentYet => 'Sie haben noch keine Ausrüstung';

  @override
  String get equipmentSaved => 'Ausrüstung gespeichert';

  @override
  String get equipmentDeleted => 'Ausrüstung gelöscht';

  @override
  String get failedToLoadEquipment => 'Ausrüstung konnte nicht geladen werden';

  @override
  String get failedToSaveEquipment =>
      'Ausrüstung konnte nicht gespeichert werden';

  @override
  String get enterEquipmentName => 'Bezeichnung eingeben';

  @override
  String get equipmentTypeBike => 'Fahrrad';

  @override
  String get equipmentTypeShoes => 'Schuhe';

  @override
  String get equipmentTypeWater => 'Wasserausrüstung';

  @override
  String get equipmentTypeOther => 'Sonstiges';

  @override
  String get equipmentSubtypeEmpty => 'Nicht ausgewählt';

  @override
  String get bikeTypeMountain => 'Mountainbike';

  @override
  String get bikeTypeGravel => 'Gravelbike';

  @override
  String get bikeTypeRoad => 'Rennrad';

  @override
  String get bikeTypeTouring => 'Tourenrad';

  @override
  String get bikeTypeTriathlon => 'Triathlonrad';

  @override
  String get bikeTypeCyclocross => 'Cyclocross';

  @override
  String get bikeTypeFixie => 'Fixie';

  @override
  String get bikeTypeFolding => 'Faltrad';

  @override
  String get bikeTypeBmx => 'BMX';

  @override
  String get waterTypeSup => 'SUP';

  @override
  String get waterTypeKayak => 'Kajak';

  @override
  String get waterTypeCanoe => 'Kanu';

  @override
  String get waterTypeCanoeDouble => 'Zweier-Kanu';

  @override
  String get waterTypePackraft => 'Packraft';

  @override
  String get waterTypeSurf => 'Surfen';

  @override
  String get about => 'Über';

  @override
  String get aboutAuthorLabel => 'Autor';

  @override
  String get aboutSourceCodeLabel => 'Quellcode';

  @override
  String get aboutPrivacyPolicyLabel => 'Datenschutzrichtlinie';

  @override
  String get aboutLicenseLabel => 'Lizenz';

  @override
  String get mapDataAttributionTitle => 'Kartendaten';

  @override
  String get openStreetMapAttribution => '© OpenStreetMap-Mitwirkende';

  @override
  String get openStreetMapLicense =>
      'Kartenvorschauen und interaktive Karten nutzen Daten von OpenStreetMap unter der Open Database License (ODbL).';

  @override
  String get openStreetMapCopyrightLink =>
      'OpenStreetMap Urheberrecht und Lizenz';

  @override
  String get integration => 'Integration';

  @override
  String get strava => 'Strava';

  @override
  String get stravaApiImportToggle => 'Trainings aus Strava importieren';

  @override
  String get stravaApiClientIdLabel => 'Strava client id';

  @override
  String get stravaApiClientSecretLabel => 'Strava client secret';

  @override
  String get stravaApiSyncLimitLabel => 'Trainings pro Sync';

  @override
  String get stravaApiConnectStatusDisconnected => 'Nein';

  @override
  String get stravaApiConnectStatusConnected => 'OK';

  @override
  String get stravaApiConnectStatusFailed => 'Fehler';

  @override
  String get stravaApiConnectMissingCredentials =>
      'Client ID und Client Secret eingeben';

  @override
  String get stravaApiConnectCancelled => 'Strava-Autorisierung abgebrochen';

  @override
  String get stravaApiConnectDenied => 'Strava-Autorisierung abgelehnt';

  @override
  String get stravaApiConnectMissingScope =>
      'Berechtigungen read und activity:read in Strava erteilen';

  @override
  String stravaApiConnectError(String message) {
    return 'Strava-Verbindung fehlgeschlagen: $message';
  }

  @override
  String get stravaApiSyncing => 'Synchronisiere…';

  @override
  String stravaApiImported(int count) {
    return '$count Trainings importiert';
  }

  @override
  String get stravaApiNoNewWorkouts => 'Keine neuen Trainings gefunden';

  @override
  String get stravaApiNotConnected =>
      'Zuerst auf dem Integrationsbildschirm mit Strava verbinden';

  @override
  String get stravaApiNotEnabled =>
      'Strava-API-Import auf dem Integrationsbildschirm aktivieren';

  @override
  String get stravaApiAuthFailed => 'Strava-Authentifizierung fehlgeschlagen';

  @override
  String get stravaApiSyncCancelled => 'Strava-Synchronisation abgebrochen';

  @override
  String stravaApiSyncError(String message) {
    return 'Strava-Synchronisation fehlgeschlagen: $message';
  }

  @override
  String get stravaImportDescriptionBefore =>
      'Sie können ein Archiv Ihrer Aktivitäten auf der ';

  @override
  String get stravaImportDescriptionLink => 'Strava-Website';

  @override
  String get stravaDownloadArchiveUrl =>
      'https://www.strava.com/athlete/download_my_account';

  @override
  String get stravaImportDescriptionAfter =>
      ' herunterladen. Das ZIP-Archiv können Sie in Grom hochladen. Alle Trainingseinheiten werden mit Tracks, Ausrüstung und Fotos importiert.';

  @override
  String get importStravaArchive => 'Strava-Archiv importieren';

  @override
  String get uploading => 'Hochladen';

  @override
  String get importing => 'Importieren';

  @override
  String stravaImportCompleted(int imported, int skipped, int parseSkipped,
      int mediaMissing, int errors) {
    return 'Strava-Import abgeschlossen: $imported importiert, $skipped übersprungen, $parseSkipped CSV nicht gelesen, $mediaMissing Mediendateien fehlen im Archiv, $errors Fehler';
  }

  @override
  String stravaImportFailed(String message) {
    return 'Strava-Import fehlgeschlagen: $message';
  }

  @override
  String get stravaImportInProgress => 'Ein Import läuft bereits';

  @override
  String get importTracksTitle => 'Tracks importieren';

  @override
  String get importTracksDescription =>
      'Wählen Sie eine oder mehrere GPX- oder FIT-Dateien auf dem Gerät. Im System-Dateidialog können Sie bei Bedarf auch Google Drive oder andere Anbieter öffnen. Jede Datei wird zu einem Workout; Duplikate werden übersprungen.';

  @override
  String get importTracksButton => 'Tracks importieren';

  @override
  String importTracksResult(int created, int skipped, int invalid, int failed) {
    return 'Import abgeschlossen: $created erstellt, $skipped übersprungen, $invalid ungültig, $failed fehlgeschlagen';
  }

  @override
  String get integrationTabGrom => 'Grom';

  @override
  String get integrationTabExternal => 'Externe Dienste';

  @override
  String get gromApiTitle => 'Grom API';

  @override
  String get gromApiDescription =>
      'Erstellen Sie persönliche Zugriffstoken, um externe Apps und Skripte mit Ihren Trainingseinheiten und Ausrüstung zu verbinden.';

  @override
  String get patCreateToken => 'Token erstellen';

  @override
  String get patNoTokens => 'Noch keine persönlichen Zugriffstoken';

  @override
  String get patNameLabel => 'Tokenname';

  @override
  String get patScopesLabel => 'Berechtigungen';

  @override
  String get patScopeWorkoutsRead => 'Trainingseinheiten lesen';

  @override
  String get patScopeWorkoutsWrite => 'Trainingseinheiten schreiben';

  @override
  String get patScopeEquipmentRead => 'Ausrüstung lesen';

  @override
  String get patScopeEquipmentWrite => 'Ausrüstung schreiben';

  @override
  String get patExpiryLabel => 'Ablauf';

  @override
  String get patExpiry90Days => '90 Tage';

  @override
  String get patExpiry180Days => '180 Tage';

  @override
  String get patExpiryCustomDays => 'Benutzerdefiniert (Tage)';

  @override
  String get patExpiryNone => 'Kein Ablauf';

  @override
  String get patNoExpiryWarning =>
      'Token ohne Ablauf bleiben gültig, bis Sie sie widerrufen. Nur verwenden, wenn Sie das Risiko verstehen.';

  @override
  String get patSelectScope => 'Wählen Sie mindestens eine Berechtigung';

  @override
  String get patTokenCreatedTitle => 'Token erstellt';

  @override
  String get patTokenCreatedWarning =>
      'Kopieren Sie dieses Token jetzt. Es wird nicht erneut angezeigt.';

  @override
  String get patCopyToken => 'Token kopieren';

  @override
  String get patTokenCopied => 'Token kopiert';

  @override
  String get patClose => 'Schließen';

  @override
  String get patRevoke => 'Widerrufen';

  @override
  String get patRevokeConfirmTitle => 'Token widerrufen?';

  @override
  String patRevokeConfirmMessage(String name) {
    return '„$name“ widerrufen? Apps mit diesem Token verlieren sofort den Zugriff.';
  }

  @override
  String get patExpiresNever => 'Läuft nicht ab';

  @override
  String patExpiresAt(String date) {
    return 'Läuft ab am $date';
  }

  @override
  String patLastUsedAt(String date) {
    return 'Zuletzt verwendet $date';
  }

  @override
  String get patLastUsedNever => 'Nie verwendet';

  @override
  String patCreatedAt(String date) {
    return 'Erstellt $date';
  }

  @override
  String get patFailedToLoad => 'Token konnten nicht geladen werden';

  @override
  String get patFailedToCreate => 'Token konnte nicht erstellt werden';

  @override
  String get patFailedToRevoke => 'Token konnte nicht widerrufen werden';

  @override
  String get garminImportToggle => 'Workouts aus Garmin importieren';

  @override
  String get garminVisibilityInfo =>
      'Grom importiert öffentliche Garmin-Aktivitäten. Originaltracks können genaue Standortdaten enthalten. Für importierte Workouts gelten die Freigabe- und Föderationseinstellungen Ihres Grom-Servers.';

  @override
  String get garminGetKey => 'Persönlichen Garmin-API-Schlüssel erstellen';

  @override
  String get garminPersonalKey => 'Persönlicher API-Schlüssel';

  @override
  String get garminSyncLimit => 'Anzahl der neuesten Aktivitäten (1–200)';

  @override
  String get garminConnected => 'Garmin verbunden';

  @override
  String get garminDisconnected => 'Garmin getrennt';

  @override
  String get garminConnect => 'Verbinden';

  @override
  String get garminDisconnect => 'Trennen';

  @override
  String get garminKeyRejected =>
      'Garmin hat den Schlüssel abgelehnt oder der Zugriff ist abgelaufen. Geben Sie zum Verbinden einen gültigen persönlichen API-Schlüssel ein.';

  @override
  String get garminRateLimited =>
      'Garmin begrenzt die Anfragen. Versuchen Sie es später erneut.';

  @override
  String get garminTrackFailed =>
      'Die Garmin-Originaldatei konnte nicht gelesen werden. Versuchen Sie erneut zu synchronisieren.';

  @override
  String get garminStorageFailed =>
      'Auf die Garmin-Einstellungen auf diesem Gerät konnte nicht zugegriffen werden.';

  @override
  String get garminUploadFailed =>
      'Der Garmin-Import auf dem Grom-Server konnte nicht abgeschlossen werden. Versuchen Sie erneut zu synchronisieren.';

  @override
  String get garminRequestFailed =>
      'Die Garmin-Anfrage konnte nicht abgeschlossen werden. Versuchen Sie es erneut.';

  @override
  String get garminSync => 'Garmin synchronisieren';

  @override
  String get garminSyncing => 'Workouts werden von Garmin synchronisiert…';

  @override
  String get garminNoWorkouts => 'Garmin hat keine neuen Workouts geliefert.';

  @override
  String garminSyncResult(int created, int skipped, int summaries) {
    return 'Aus Garmin importierte Workouts: $created, davon ohne Track: $summaries. Übersprungen: $skipped.';
  }
}
