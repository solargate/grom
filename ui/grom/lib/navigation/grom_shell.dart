import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:grom/l10n/app_localizations.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../api_request.dart';
import '../auth_storage.dart';
import '../login.dart';
import '../models/my_workouts_layout.dart';
import '../models/workout.dart';
import '../pages/about_page.dart';
import '../pages/equipment_page.dart';
import '../pages/home_page.dart';
import '../pages/integration_page.dart';
import '../pages/profile_page.dart';
import '../pages/settings_page.dart';
import '../pages/user_profile_page.dart';
import '../pages/user_search_page.dart';
import '../platform/is_mobile_client.dart';
import '../platform/file_download.dart';
import '../platform/shared_track_intent.dart';
import '../registration.dart';
import '../server_storage.dart';
import '../session.dart';
import '../services/garmin_sync_service.dart';
import '../services/notifications/notification_service.dart';
import '../services/strava_api_sync_service.dart';
import '../services/track_recording_service.dart';
import '../widgets/add_workout_sheet.dart';
import '../widgets/garmin_settings_section.dart';
import '../widgets/profile_menu.dart';
import '../widgets/track_recording_recovery_dialog.dart';
import '../widgets/workout_detail_menu.dart';
import 'grom_destination.dart';
import 'grom_shell_scope.dart';
import 'grom_side_menu.dart';
import 'open_user_profile.dart';

const kWideLayoutBreakpoint = 600.0;

class GromShell extends StatefulWidget {
  const GromShell({
    super.key,
    required this.locale,
    required this.onLocaleChanged,
  });

  final Locale locale;
  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<GromShell> createState() => _GromShellState();
}

class _GromShellState extends State<GromShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _homePageKey = GlobalKey<HomePageState>();
  final _profilePageKey = GlobalKey<ProfilePageState>();
  final ApiRequest _api = ApiRequest();
  final NotificationService _notifications = NotificationService();
  late final GarminSyncService? _garmin =
      _isAndroid ? GarminSyncService(grom: _api) : null;

  String _title = 'Grom Home';
  bool _federationEnabled = false;
  String? _nickname;
  GromDestination _selectedDestination = GromDestination.home;
  int _workoutRefreshToken = 0;
  bool _deletingWorkoutData = false;
  Workout? _viewingWorkout;
  bool _isWorkoutMapExpanded = false;
  int? _workoutPhotoViewerIndex;
  Workout? _feedPhotoViewerWorkout;

  final List<ViewingUser> _viewingUserStack = [];
  GromDestination? _profileReturnDestination;

  bool _isShellReady = false;
  StreamSubscription<SharedTrackReceiveResult>? _sharedTrackSub;
  SharedTrackPayload? _pendingSharedTrack;
  bool _isProcessingSharedTrack = false;

  bool _sportFilterVisible = false;
  bool _sportFilterExpanded = false;
  VoidCallback? _onToggleSportFilter;

  bool _myWorkoutsLayoutVisible = false;
  MyWorkoutsLayout _myWorkoutsLayout = MyWorkoutsLayout.cards;
  VoidCallback? _onToggleMyWorkoutsLayout;

  bool _stravaApiEnabled = false;
  bool _stravaApiConnected = false;

  StreamSubscription<SessionEndReason>? _sessionSub;

  bool get _isLoggedIn => _nickname != null;
  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool get _showStravaApiSyncButton =>
      _isAndroid &&
      _stravaApiEnabled &&
      _stravaApiConnected &&
      _selectedDestination == GromDestination.home &&
      !_isViewingWorkout &&
      !_isViewingFeedPhoto &&
      _isLoggedIn;
  bool get _showSportFilterButton =>
      _selectedDestination == GromDestination.home &&
      _sportFilterVisible &&
      !_isViewingWorkout &&
      !_isViewingFeedPhoto &&
      _isLoggedIn;
  bool get _showMyWorkoutsLayoutButton =>
      _selectedDestination == GromDestination.home &&
      _myWorkoutsLayoutVisible &&
      !_isViewingWorkout &&
      !_isViewingFeedPhoto &&
      _isLoggedIn;
  bool get _isViewingOtherUser => _viewingUserStack.isNotEmpty;
  bool get _isViewingWorkout => _viewingWorkout != null;
  bool get _isViewingSelfOnStack {
    if (_viewingUserStack.isEmpty) {
      return false;
    }
    final top = _viewingUserStack.last;
    return isSelfProfile(
      handle: top.handle,
      nickname: top.nickname,
      selfNickname: _nickname,
    );
  }

  bool get _isViewingOwnProfile =>
      _selectedDestination == GromDestination.profile &&
      !_isViewingWorkout &&
      (!_isViewingOtherUser || _isViewingSelfOnStack);
  bool get _isViewingFeedPhoto =>
      _selectedDestination == GromDestination.home &&
      _viewingWorkout == null &&
      _feedPhotoViewerWorkout != null &&
      _workoutPhotoViewerIndex != null;
  bool get _shouldShowHeaderBackButton =>
      _isViewingWorkout || _isViewingFeedPhoto || _isViewingOtherUser;
  bool get _shouldInterceptPop =>
      _isViewingWorkout ||
      _isViewingFeedPhoto ||
      _isViewingOtherUser ||
      !_selectedDestination.isHome;

  @override
  void initState() {
    super.initState();
    StravaApiSyncService.instance.addListener(_onStravaApiChanged);
    unawaited(_loadStravaApiState());
    if (isMobileClient) {
      _sharedTrackSub = watchSharedTracks().listen(_handleSharedTrackResult);
    }
    _sessionSub =
        SessionCoordinator.instance.events.listen(_onSessionEndReason);
    _loadInitialData();
  }

  @override
  void dispose() {
    _garmin?.dispose();
    StravaApiSyncService.instance.removeListener(_onStravaApiChanged);
    _sharedTrackSub?.cancel();
    _sessionSub?.cancel();
    SessionCoordinator.instance.emitExpiredEvents = false;
    super.dispose();
  }

  Future<void> _loadStravaApiState() async {
    await StravaApiSyncService.instance.loadFromStorage();
    if (!mounted) {
      return;
    }
    setState(() {
      _stravaApiEnabled = StravaApiSyncService.instance.enabled;
      _stravaApiConnected = StravaApiSyncService.instance.connected;
    });
  }

  void _onStravaApiChanged() {
    if (!mounted) {
      return;
    }
    setState(() {
      _stravaApiEnabled = StravaApiSyncService.instance.enabled;
      _stravaApiConnected = StravaApiSyncService.instance.connected;
    });
  }

  Future<void> _runStravaApiSync() async {
    final l10n = AppLocalizations.of(context)!;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 24),
            Expanded(child: Text(l10n.stravaApiSyncing)),
          ],
        ),
      ),
    );

    final result = await StravaApiSyncService.instance.syncWorkouts();

    if (!mounted) {
      return;
    }
    // Session expiry dismisses overlays via the coordinator; skip local dialog/snack.
    if (result.kind == StravaApiSyncResultKind.cancelled && !_isLoggedIn) {
      return;
    }
    Navigator.of(context, rootNavigator: true).pop();

    final message = stravaApiSyncResultSnackBarMessage(
      result,
      imported: l10n.stravaApiImported,
      noNewWorkouts: l10n.stravaApiNoNewWorkouts,
      notConnected: l10n.stravaApiNotConnected,
      notEnabled: l10n.stravaApiNotEnabled,
      authFailed: l10n.stravaApiAuthFailed,
      cancelled: l10n.stravaApiSyncCancelled,
      syncError: l10n.stravaApiSyncError,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );

    if (result.kind == StravaApiSyncResultKind.imported) {
      setState(() => _workoutRefreshToken++);
    }
  }

  Widget? _buildStravaApiSyncHeaderButton() {
    if (!_showStravaApiSyncButton) {
      return null;
    }
    final l10n = AppLocalizations.of(context)!;
    return IconButton(
      tooltip: l10n.stravaApiImportToggle,
      onPressed:
          StravaApiSyncService.instance.syncing ? null : _runStravaApiSync,
      icon: const Icon(Symbols.directory_sync),
    );
  }

  void _useGarminAccount(String? userId) {
    final service = _garmin;
    if (service == null) return;
    final server = ServerStorage.cachedBaseUrl;
    unawaited(service.useAccount(
      server == null || userId == null ? null : (server: server, userId: userId),
    ));
  }

  Widget _buildGarminSyncHeaderButton() {
    final service = _garmin;
    if (service == null ||
        !_isLoggedIn ||
        _selectedDestination != GromDestination.home ||
        _isViewingWorkout ||
        _isViewingFeedPhoto) {
      return const SizedBox.shrink();
    }

    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        if (!service.enabled || !service.connected) {
          return const SizedBox.shrink();
        }
        return IconButton(
          tooltip: AppLocalizations.of(context)!.garminSync,
          onPressed: service.busy ? null : () => _runGarminSync(service),
          icon: const Icon(Icons.watch_outlined),
        );
      },
    );
  }

  Future<void> _runGarminSync(GarminSyncService service) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final progress = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 24),
              Expanded(child: Text(AppLocalizations.of(context)!.garminSyncing)),
            ],
          ),
        ),
      ),
    );
    unawaited(navigator.push(progress));
    final result = await service.syncWorkouts();
    if (!mounted) return;
    if (progress.isActive) navigator.removeRoute(progress);
    if (result.cancelled) return;

    if (result.created > 0) setState(() => _workoutRefreshToken++);
    final l10n = AppLocalizations.of(context)!;
    final problem = result.problem;
    final messages = [
      if (result.created > 0 || result.skipped > 0)
        l10n.garminSyncResult(result.created, result.skipped, result.summaries)
      else if (problem == null)
        l10n.garminNoWorkouts,
      if (problem != null) garminProblemMessage(l10n, problem),
    ];
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(messages.join('\n'))),
    );
  }

  Widget? _buildSportFilterHeaderButton() {
    if (!_showSportFilterButton) {
      return null;
    }

    final l10n = AppLocalizations.of(context)!;
    return IconButton(
      tooltip: l10n.filterWorkouts,
      isSelected: _sportFilterExpanded,
      onPressed: _onToggleSportFilter,
      icon: const Icon(Icons.filter_list),
      selectedIcon: Icon(
        Icons.filter_list,
        color: Theme.of(context).colorScheme.primary,
      ),
    );
  }

  Widget? _buildMyWorkoutsLayoutHeaderButton() {
    if (!_showMyWorkoutsLayoutButton) {
      return null;
    }

    final l10n = AppLocalizations.of(context)!;
    final isList = _myWorkoutsLayout == MyWorkoutsLayout.list;
    return IconButton(
      tooltip: isList ? l10n.myWorkoutsLayoutCards : l10n.myWorkoutsLayoutList,
      onPressed: _onToggleMyWorkoutsLayout,
      icon: Icon(
        isList ? Icons.calendar_view_day : Icons.format_list_bulleted,
      ),
    );
  }

  void _onSportFilterChromeChanged(SportFilterChrome chrome) {
    if (_sportFilterVisible == chrome.visible &&
        _sportFilterExpanded == chrome.expanded &&
        identical(_onToggleSportFilter, chrome.onToggle)) {
      return;
    }
    setState(() {
      _sportFilterVisible = chrome.visible;
      _sportFilterExpanded = chrome.expanded;
      _onToggleSportFilter = chrome.onToggle;
    });
  }

  void _onMyWorkoutsLayoutChromeChanged(MyWorkoutsLayoutChrome chrome) {
    if (_myWorkoutsLayoutVisible == chrome.visible &&
        _myWorkoutsLayout == chrome.layout &&
        identical(_onToggleMyWorkoutsLayout, chrome.onToggle)) {
      return;
    }
    setState(() {
      _myWorkoutsLayoutVisible = chrome.visible;
      _myWorkoutsLayout = chrome.layout;
      _onToggleMyWorkoutsLayout = chrome.onToggle;
    });
  }

  Future<({String name, bool federationEnabled})> _fetchServerInfo() async {
    var name = 'Grom';
    var federationEnabled = false;
    if (!isMobileClient || ServerStorage.cachedBaseUrl != null) {
      try {
        final serverInfo = await _api.getServerInfo();
        name = serverInfo.name;
        federationEnabled = serverInfo.federationEnabled;
      } catch (_) {
        // Network or server errors: keep default title.
      }
    }
    return (name: name, federationEnabled: federationEnabled);
  }

  Future<void> _loadInitialData() async {
    final serverInfo = await _fetchServerInfo();

    final token = await AuthStorage.getToken();

    String? nickname;
    String? userId;
    if (token != null) {
      try {
        final user = await _api.getMe(token, notifyOnUnauthorized: false);
        nickname = user.nickname;
        userId = user.id;
      } on ApiException catch (e) {
        if (e.statusCode == 401) {
          await clearLocalSession();
        }
      } catch (_) {
        // Network or server errors: keep token. Nickname stays null until a later
        // successful /me; shared-track import still proceeds when a JWT exists.
      }
    }

    if (isMobileClient) {
      await _maybeRecoverRecording();
      final initialTrackResult = await takePendingSharedTrack();
      if (initialTrackResult.readFailed && mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.shareTrackReadFailed)),
        );
      } else if (initialTrackResult.unsupportedFormat && mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.invalidTrackFormat)),
        );
      }
      final initialTrack = initialTrackResult.payload;
      if (initialTrack != null) {
        _pendingSharedTrack = initialTrack;
      }
    }

    if (!mounted) return;
    setState(() {
      _title = serverInfo.name;
      _federationEnabled = serverInfo.federationEnabled;
      _nickname = nickname;
      _isShellReady = true;
    });

    _useGarminAccount(userId);
    // Enable mid-session expiry UI only after cold-start /me handling.
    SessionCoordinator.instance.emitExpiredEvents = true;

    if (isMobileClient && mounted) {
      final l10n = AppLocalizations.of(context)!;
      await _notifications.start(
        l10n: l10n,
        onOpenWorkout: _openWorkoutFromPush,
        onOpenUserProfile: _openUserProfileInShell,
      );
      if (nickname != null) {
        unawaited(_notifications.enableForSession());
      }
    }

    await _processPendingSharedTrack();
  }

  void _handleSharedTrackResult(SharedTrackReceiveResult result) {
    if (!mounted) {
      return;
    }
    if (result.readFailed) {
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.shareTrackReadFailed)),
      );
    } else if (result.unsupportedFormat) {
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.invalidTrackFormat)),
      );
    }
    final payload = result.payload;
    if (payload == null) {
      return;
    }
    _pendingSharedTrack = payload;
    if (_isShellReady) {
      unawaited(_processPendingSharedTrack());
    }
  }

  Future<void> _processPendingSharedTrack() async {
    if (_isProcessingSharedTrack || !_isShellReady || !mounted) {
      return;
    }

    final payload = _pendingSharedTrack;
    if (payload == null) {
      return;
    }

    _isProcessingSharedTrack = true;
    try {
      if (!sharedTrackImportAllowed(
            isLoggedIn: _isLoggedIn,
            token: await AuthStorage.getToken(),
          )) {
        if (!mounted) {
          return;
        }
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.shareTrackLoginRequired)),
        );
        setState(() => _selectedDestination = GromDestination.login);
        return;
      }

      if (isMobileClient && TrackRecordingService.instance.isActive) {
        if (!mounted) {
          return;
        }
        final l10n = AppLocalizations.of(context)!;
        final discard = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(l10n.discardRecordingTitle),
            content: Text(l10n.discardRecordingMessage),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(l10n.discardRecordingConfirm),
              ),
            ],
          ),
        );
        if (discard != true) {
          return;
        }
        await TrackRecordingService.instance.discardRecording();
      }

      _pendingSharedTrack = null;

      setState(() {
        _selectedDestination = GromDestination.home;
        _viewingWorkout = null;
        _isWorkoutMapExpanded = false;
        _workoutPhotoViewerIndex = null;
        _feedPhotoViewerWorkout = null;
      });

      if (!mounted) {
        return;
      }

      final saved = await showAddWorkoutSheet(context, initialTrack: payload);
      if (saved != null && mounted) {
        setState(() => _workoutRefreshToken++);
      }
    } finally {
      _isProcessingSharedTrack = false;
    }
  }

  Future<void> _maybeRecoverRecording() async {
    final needsRecovery = await TrackRecordingService.instance.needsRecovery();
    if (!needsRecovery || !mounted) {
      return;
    }
    await showTrackRecordingRecoveryDialog(
      context,
      TrackRecordingService.instance,
    );
  }

  void _onDestinationSelected(GromDestination destination) {
    setState(() {
      if (destination == GromDestination.profile &&
          _selectedDestination == GromDestination.profile &&
          _isViewingOtherUser) {
        _clearOtherUserView();
        _clearWorkoutView();
        _feedPhotoViewerWorkout = null;
        return;
      }
      if (destination == GromDestination.home &&
          _selectedDestination == GromDestination.home) {
        if (_viewingWorkout != null) {
          _viewingWorkout = null;
          _isWorkoutMapExpanded = false;
          _workoutPhotoViewerIndex = null;
          _feedPhotoViewerWorkout = null;
          return;
        }
        if (_isViewingFeedPhoto) {
          _workoutPhotoViewerIndex = null;
          _feedPhotoViewerWorkout = null;
          return;
        }
        _homePageKey.currentState?.scrollActiveTabToTop();
        return;
      }
      _selectedDestination = destination;
      _clearOtherUserView();
      _viewingWorkout = null;
      _isWorkoutMapExpanded = false;
      _workoutPhotoViewerIndex = null;
      _feedPhotoViewerWorkout = null;
    });
  }

  void _clearOtherUserView() {
    _viewingUserStack.clear();
    _profileReturnDestination = null;
  }

  void _clearWorkoutView() {
    _viewingWorkout = null;
    _isWorkoutMapExpanded = false;
    _workoutPhotoViewerIndex = null;
  }

  void _openUserProfileInShell({
    required String handle,
    required String nickname,
  }) {
    final self = isSelfProfile(
      handle: handle,
      nickname: nickname,
      selfNickname: _nickname,
    );
    // Already on the side-menu own Profile (no stack entry).
    if (self &&
        !_isViewingOtherUser &&
        _selectedDestination == GromDestination.profile) {
      return;
    }
    // Already showing this profile (or own Profile via stack).
    if (_viewingWorkout == null &&
        ((self && _isViewingSelfOnStack) ||
            (_isViewingOtherUser &&
                _viewingUserStack.isNotEmpty &&
                _viewingUserStack.last.handle == handle))) {
      return;
    }
    setState(() {
      _clearWorkoutView();
      _feedPhotoViewerWorkout = null;
      if (!_isViewingOtherUser) {
        _profileReturnDestination = _selectedDestination;
      }
      if (_viewingUserStack.isEmpty ||
          _viewingUserStack.last.handle != handle) {
        _viewingUserStack.add(ViewingUser(handle: handle, nickname: nickname));
      }
      _selectedDestination = GromDestination.profile;
    });
  }

  void _openWorkoutInShell(Workout workout) {
    final owner = workout.ownerNickname.isNotEmpty
        ? workout.ownerNickname
        : (_nickname ?? '');
    if (owner.isNotEmpty) {
      _notifications.clearWorkoutSlots(owner: owner, workoutId: workout.id);
    }
    setState(() {
      _viewingWorkout = workout;
      _isWorkoutMapExpanded = false;
      _workoutPhotoViewerIndex = null;
      _feedPhotoViewerWorkout = null;
    });
  }

  Future<void> _openWorkoutFromPush({
    required String workoutId,
    required String owner,
  }) async {
    final token = await AuthStorage.getToken();
    if (token == null || token.isEmpty) {
      return;
    }
    try {
      final workout = await _api.getWorkout(
        token: token,
        workoutId: workoutId,
        owner: owner,
      );
      if (!mounted) {
        return;
      }
      _openWorkoutInShell(workout);
    } catch (_) {
      // Ignore: user can open the workout from the feed.
    }
  }

  void _closeWorkoutDetail() {
    setState(() {
      _clearWorkoutView();
      _feedPhotoViewerWorkout = null;
    });
  }

  void _closeFeedPhotoViewer() {
    setState(() {
      _workoutPhotoViewerIndex = null;
      _feedPhotoViewerWorkout = null;
    });
  }

  void _handleWorkoutDetailBack() {
    if (_workoutPhotoViewerIndex != null) {
      setState(() => _workoutPhotoViewerIndex = null);
    } else if (_isWorkoutMapExpanded) {
      setState(() => _isWorkoutMapExpanded = false);
    } else {
      _closeWorkoutDetail();
    }
  }

  void _handleShellBack() {
    if (_isViewingWorkout) {
      _handleWorkoutDetailBack();
      return;
    }
    if (_isViewingFeedPhoto) {
      _closeFeedPhotoViewer();
      return;
    }
    if (_isViewingOtherUser) {
      setState(() {
        _viewingUserStack.removeLast();
        if (_viewingUserStack.isEmpty) {
          final returnTo =
              _profileReturnDestination ?? GromDestination.home;
          _profileReturnDestination = null;
          _selectedDestination = returnTo;
        }
      });
      return;
    }
    if (!_selectedDestination.isHome) {
      _onDestinationSelected(GromDestination.home);
    }
  }

  bool _isOwnWorkout(Workout workout) {
    final nickname = _nickname;
    if (nickname == null) {
      return false;
    }
    return workout.ownerNickname == nickname;
  }

  Future<void> _handleWorkoutMenuAction(WorkoutDetailMenuAction action) async {
    final workout = _viewingWorkout;
    if (workout == null) {
      return;
    }

    switch (action) {
      case WorkoutDetailMenuAction.downloadGpx:
        await _downloadWorkoutTrack(workout: workout, format: 'gpx');
      case WorkoutDetailMenuAction.downloadOriginal:
        await _downloadWorkoutTrack(workout: workout);
      case WorkoutDetailMenuAction.delete:
        await _confirmDeleteWorkout(workout);
      case WorkoutDetailMenuAction.edit:
        await _editWorkout(workout);
    }
  }

  Future<void> _editWorkout(Workout workout) async {
    final updated = await showAddWorkoutSheet(context, workout: workout);
    if (updated == null || !mounted) {
      return;
    }
    setState(() {
      _viewingWorkout = Workout(
        id: updated.id,
        name: updated.name,
        description: updated.description,
        sportType: updated.sportType,
        startDate: updated.startDate,
        durationSeconds: updated.durationSeconds,
        distance: updated.distance,
        durationTotalSeconds: updated.durationTotalSeconds,
        tempAvgKmm: updated.tempAvgKmm,
        speedMaxKmh: updated.speedMaxKmh,
        speedAvgKmh: updated.speedAvgKmh,
        elevationGain: updated.elevationGain,
        heartRateAvg: updated.heartRateAvg,
        heartRateMax: updated.heartRateMax,
        cadenceAvg: updated.cadenceAvg,
        cadenceMax: updated.cadenceMax,
        stepsTotal: updated.stepsTotal,
        calories: updated.calories,
        owner: workout.owner.isNotEmpty ? workout.owner : updated.owner,
        device: updated.device,
        track: updated.track,
        hasMapPreview: updated.hasMapPreview,
        hasMedia: updated.hasMedia,
        mediaFiles: updated.mediaFiles,
        author: workout.author ?? updated.author,
        equipment: updated.equipment,
      );
      _workoutRefreshToken++;
    });
  }

  Future<void> _confirmDeleteWorkout(Workout workout) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteWorkout),
        content: Text(l10n.deleteWorkoutConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.deleteWorkout),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    try {
      final token = await AuthStorage.getToken();
      if (token == null) {
        if (!mounted) {
          return;
        }
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.failedToDeleteWorkout)),
        );
        return;
      }

      await _api.deleteWorkout(token: token, workoutId: workout.id);
      if (!mounted) {
        return;
      }
      _closeWorkoutDetail();
      setState(() => _workoutRefreshToken++);
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.workoutDeleted)),
      );
    } on SessionExpiredException {
      if (!mounted) return;
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.failedToDeleteWorkout)),
      );
    }
  }

  Future<void> _downloadWorkoutTrack({
    required Workout workout,
    String? format,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(content: Text(l10n.downloadingTrack)));

    try {
      final token = await AuthStorage.getToken();
      if (token == null) {
        if (!mounted) {
          return;
        }
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.failedToDownloadTrack)),
        );
        return;
      }

      final owner = _isOwnWorkout(workout) ? null : workout.apiOwnerQuery;
      final downloaded = await _api.downloadWorkoutTrack(
        token: token,
        workoutId: workout.id,
        fallbackFilename: workout.track,
        owner: owner != null && owner.isNotEmpty ? owner : null,
        format: format,
      );
      await saveDownloadedFile(
        bytes: downloaded.bytes,
        filename: downloaded.filename,
      );
      if (!mounted) {
        return;
      }
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.trackSaved)),
      );
    } on SaveDownloadedFileCancelled {
      if (!mounted) {
        return;
      }
      messenger.hideCurrentSnackBar();
    } on SessionExpiredException {
      if (!mounted) return;
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.failedToDownloadTrack)),
      );
    }
  }

  Widget _buildWorkoutDetailMenu() {
    final workout = _viewingWorkout;
    if (workout == null) {
      return const SizedBox.shrink();
    }

    return WorkoutDetailMenu(
      hasTrack: workout.track.isNotEmpty,
      canDownloadOriginal: _isOwnWorkout(workout),
      canEdit: _isOwnWorkout(workout),
      canDelete: _isOwnWorkout(workout),
      onSelected: _handleWorkoutMenuAction,
    );
  }

  Widget _buildProfileMenu() {
    return ProfileMenu(
      onSelected: _handleProfileMenuAction,
      deletingWorkoutData: _deletingWorkoutData,
    );
  }

  void _handleProfileMenuAction(ProfileMenuAction action) {
    switch (action) {
      case ProfileMenuAction.edit:
        unawaited(_profilePageKey.currentState?.openEditProfile());
      case ProfileMenuAction.deleteWorkoutData:
        unawaited(_confirmDeleteWorkoutData());
      case ProfileMenuAction.deleteAccount:
        unawaited(_confirmDeleteAccount());
    }
  }

  Future<String?> _confirmDeletionWithPassword({
    required String title,
    required String warning,
  }) {
    final l10n = AppLocalizations.of(context)!;
    var password = '';

    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(warning),
              const SizedBox(height: 16),
              TextField(
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                decoration: InputDecoration(
                  labelText: l10n.deleteAccountPasswordLabel,
                ),
                onChanged: (value) => password = value,
                onSubmitted: (value) => Navigator.pop(dialogContext, value),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, password),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(dialogContext).colorScheme.error,
                foregroundColor: Theme.of(dialogContext).colorScheme.onError,
              ),
              child: Text(l10n.deleteAccountConfirm),
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmDeleteWorkoutData() async {
    if (_deletingWorkoutData) return;

    final l10n = AppLocalizations.of(context)!;
    final password = await _confirmDeletionWithPassword(
      title: l10n.deleteWorkoutData,
      warning: l10n.deleteWorkoutDataWarning,
    );
    if (password == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    if (password.trim().isEmpty) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.deleteAccountInvalidPassword)),
      );
      return;
    }

    setState(() => _deletingWorkoutData = true);
    var refresh = false;
    try {
      final token = await AuthStorage.getToken();
      if (!mounted) return;
      if (token == null) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.deleteWorkoutDataFailed)),
        );
        return;
      }
      await _api.deleteWorkoutData(token: token, password: password);
      refresh = true;
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.deleteWorkoutDataSuccess)),
      );
    } on SessionExpiredException {
      return;
    } on ApiException catch (e) {
      refresh = (e.statusCode ?? 0) >= 500;
      if (!mounted) return;
      final message = e.statusCode == 403
          ? l10n.deleteAccountInvalidPassword
          : l10n.deleteWorkoutDataFailed;
      messenger.showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      // A lost response can leave part or all of the deletion committed.
      refresh = true;
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.deleteWorkoutDataFailed)),
      );
    } finally {
      if (mounted) {
        setState(() {
          _deletingWorkoutData = false;
          if (refresh) _workoutRefreshToken++;
        });
      }
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final l10n = AppLocalizations.of(context)!;
    final password = await _confirmDeletionWithPassword(
      title: l10n.deleteAccount,
      warning: l10n.deleteAccountWarning,
    );
    if (password == null || !mounted) {
      return;
    }
    if (password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.deleteAccountInvalidPassword)),
      );
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    try {
      final token = await AuthStorage.getToken();
      if (token == null) {
        if (!mounted) return;
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.deleteAccountFailed)),
        );
        return;
      }
      await _api.deleteAccount(token: token, password: password);
    } on SessionExpiredException {
      if (!mounted) return;
    } on ApiException catch (e) {
      if (!mounted) return;
      final message = e.statusCode == 403
          ? l10n.deleteAccountInvalidPassword
          : (e.message.isNotEmpty ? e.message : l10n.deleteAccountFailed);
      messenger.showSnackBar(SnackBar(content: Text(message)));
      return;
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.deleteAccountFailed)),
      );
      return;
    }

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteAccountGoodbye),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.ok),
          ),
        ],
      ),
    );
    if (!mounted) return;
    await _logout(showSignedOutSnack: false);
  }

  String _contentHeaderTitle(AppLocalizations l10n) {
    if (_isViewingWorkout) {
      return _viewingWorkout!.name;
    }
    if (_isViewingOtherUser && !_isViewingSelfOnStack) {
      return _viewingUserStack.last.nickname;
    }
    return _sectionTitle(l10n);
  }

  void _onMenuDestinationSelected(GromDestination destination) {
    _onDestinationSelected(destination);
    _scaffoldKey.currentState?.closeDrawer();
  }

  Future<void> _onLoggedIn(UserInfo user) async {
    SessionCoordinator.instance.resetUnauthorizedGuard();
    final serverInfo = await _fetchServerInfo();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _title = serverInfo.name;
      _federationEnabled = serverInfo.federationEnabled;
      _nickname = user.nickname;
      _selectedDestination = GromDestination.home;
      _clearOtherUserView();
      _clearWorkoutView();
      _feedPhotoViewerWorkout = null;
    });
    _useGarminAccount(user.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.welcomeUser(user.nickname))),
    );
    if (isMobileClient) {
      _notifications.updateLocalizations(l10n);
      await _notifications.start(
        l10n: l10n,
        onOpenWorkout: _openWorkoutFromPush,
        onOpenUserProfile: _openUserProfileInShell,
      );
      unawaited(_notifications.enableForSession());
    }
    await _processPendingSharedTrack();
  }

  void _onRegistered() {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() => _selectedDestination = GromDestination.login);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.registrationSuccessful)),
    );
  }

  void _onSessionEndReason(SessionEndReason reason) {
    if (reason != SessionEndReason.expired) {
      return;
    }
    unawaited(_handleSessionExpired());
  }

  Future<void> _handleSessionExpired() async {
    _useGarminAccount(null);
    if (isMobileClient) {
      await _notifications.disableForSession();
    }
    if (!mounted) {
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    // Dismiss dialogs/sheets above the shell so Sign In is visible.
    Navigator.of(context, rootNavigator: true)
        .popUntil((route) => route.isFirst);
    if (!mounted) {
      return;
    }
    setState(() {
      _nickname = null;
      _selectedDestination = GromDestination.login;
      _viewingWorkout = null;
      _isWorkoutMapExpanded = false;
      _workoutPhotoViewerIndex = null;
      _feedPhotoViewerWorkout = null;
      _clearOtherUserView();
      _sportFilterVisible = false;
      _sportFilterExpanded = false;
      _onToggleSportFilter = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.sessionExpired)),
    );
  }

  Future<void> _logout({bool showSignedOutSnack = true}) async {
    _useGarminAccount(null);
    if (isMobileClient) {
      await _notifications.disableForSession();
    }
    await clearLocalSession();
    SessionCoordinator.instance.resetUnauthorizedGuard();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _nickname = null;
      _selectedDestination = GromDestination.home;
      _viewingWorkout = null;
      _isWorkoutMapExpanded = false;
      _workoutPhotoViewerIndex = null;
      _feedPhotoViewerWorkout = null;
      _clearOtherUserView();
      _sportFilterVisible = false;
      _sportFilterExpanded = false;
      _onToggleSportFilter = null;
    });
    if (showSignedOutSnack) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.signedOut)),
      );
    }
  }

  String _sectionTitle(AppLocalizations l10n) {
    switch (_selectedDestination) {
      case GromDestination.home:
        return l10n.home;
      case GromDestination.userSearch:
        return l10n.userSearch;
      case GromDestination.profile:
        return l10n.profile;
      case GromDestination.equipment:
        return l10n.equipment;
      case GromDestination.integration:
        return l10n.integration;
      case GromDestination.login:
        return l10n.signIn;
      case GromDestination.register:
        return l10n.register;
      case GromDestination.about:
        return l10n.about;
      case GromDestination.settings:
        return l10n.settings;
    }
  }

  Widget _buildSideMenu() {
    return GromSideMenu(
      selectedDestination: _selectedDestination,
      onDestinationSelected: _onMenuDestinationSelected,
      serverTitle: _title,
      nickname: _nickname,
      isLoggedIn: _isLoggedIn,
      onLogout: _logout,
    );
  }

  Widget _buildContent() {
    switch (_selectedDestination) {
      case GromDestination.home:
        return HomePage(
          key: _homePageKey,
          nickname: _nickname,
          federationEnabled: _federationEnabled,
          refreshToken: _workoutRefreshToken,
          viewingWorkout: _viewingWorkout,
          isMapExpanded: _isWorkoutMapExpanded,
          onViewingWorkoutChanged: (workout) {
            setState(() {
              _viewingWorkout = workout;
              _isWorkoutMapExpanded = false;
              if (workout == null) {
                _workoutPhotoViewerIndex = null;
              } else {
                _feedPhotoViewerWorkout = null;
              }
            });
          },
          onMapExpandedChanged: (expanded) {
            setState(() => _isWorkoutMapExpanded = expanded);
          },
          photoViewerIndex: _workoutPhotoViewerIndex,
          onPhotoViewerIndexChanged: (index) {
            setState(() {
              _workoutPhotoViewerIndex = index;
              if (index == null && _viewingWorkout == null) {
                _feedPhotoViewerWorkout = null;
              }
            });
          },
          feedPhotoViewerWorkout: _feedPhotoViewerWorkout,
          onFeedPhotoViewerWorkoutChanged: (workout) {
            setState(() => _feedPhotoViewerWorkout = workout);
          },
          onSportFilterChromeChanged: _onSportFilterChromeChanged,
          onMyWorkoutsLayoutChromeChanged: _onMyWorkoutsLayoutChromeChanged,
          onSignIn: () {
            setState(() => _selectedDestination = GromDestination.login);
          },
          onRegister: () {
            setState(() => _selectedDestination = GromDestination.register);
          },
        );
      case GromDestination.userSearch:
        return UserSearchPage(
          selfNickname: _nickname,
          federationEnabled: _federationEnabled,
        );
      case GromDestination.profile:
        if (_isViewingOtherUser && !_isViewingSelfOnStack) {
          final viewing = _viewingUserStack.last;
          return UserProfilePage(
            key: ValueKey(viewing.handle),
            handle: viewing.handle,
            viewerNickname: _nickname,
            federationEnabled: _federationEnabled,
            viewingWorkout: _viewingWorkout,
            isMapExpanded: _isWorkoutMapExpanded,
            onViewingWorkoutChanged: (workout) {
              if (workout == null) {
                _closeWorkoutDetail();
              } else {
                _openWorkoutInShell(workout);
              }
            },
            onMapExpandedChanged: (expanded) {
              setState(() => _isWorkoutMapExpanded = expanded);
            },
            photoViewerIndex: _workoutPhotoViewerIndex,
            onPhotoViewerIndexChanged: (index) {
              setState(() => _workoutPhotoViewerIndex = index);
            },
          );
        }
        return ProfilePage(
          key: _profilePageKey,
          nickname: _nickname!,
          workoutRefreshToken: _workoutRefreshToken,
        );
      case GromDestination.equipment:
        return const EquipmentPage();
      case GromDestination.integration:
        return IntegrationPage(
          garmin: _garmin,
          onWorkoutsImported: () {
            setState(() => _workoutRefreshToken++);
          },
        );
      case GromDestination.login:
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: LoginForm(onLoggedIn: _onLoggedIn),
        );
      case GromDestination.register:
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: RegistrationForm(onRegistered: _onRegistered),
        );
      case GromDestination.about:
        return const AboutPage();
      case GromDestination.settings:
        return SettingsPage(
          locale: widget.locale,
          onLocaleChanged: widget.onLocaleChanged,
        );
    }
  }

  Widget? _buildFab(AppLocalizations l10n) {
    if (_selectedDestination != GromDestination.home ||
        !_isLoggedIn ||
        _isViewingWorkout ||
        _isViewingFeedPhoto) {
      return null;
    }

    return FloatingActionButton(
      onPressed: () async {
        final saved = await showAddWorkoutSheet(context);
        if (saved != null && mounted) {
          setState(() => _workoutRefreshToken++);
        }
      },
      tooltip: l10n.add,
      child: const Icon(Icons.add),
    );
  }

  Widget _buildNarrowLayout(AppLocalizations l10n) {
    return Scaffold(
      key: _scaffoldKey,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        leading: _shouldShowHeaderBackButton
            ? BackButton(onPressed: _handleShellBack)
            : null,
        title: Text(_contentHeaderTitle(l10n)),
        actions: [
          if (_showSportFilterButton) _buildSportFilterHeaderButton()!,
          if (_showMyWorkoutsLayoutButton) _buildMyWorkoutsLayoutHeaderButton()!,
          if (_showStravaApiSyncButton) _buildStravaApiSyncHeaderButton()!,
          _buildGarminSyncHeaderButton(),
          if (_isViewingWorkout) _buildWorkoutDetailMenu(),
          if (_isViewingOwnProfile) _buildProfileMenu(),
        ],
      ),
      drawer: _isViewingWorkout ? null : _buildSideMenu(),
      body: _buildContent(),
      floatingActionButton: _buildFab(l10n),
    );
  }

  Widget _buildWideLayout(AppLocalizations l10n) {
    return Scaffold(
      body: Row(
        children: [
          SizedBox(
            width: kSideMenuWidth,
            child: _buildSideMenu(),
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Material(
                  color: Theme.of(context).colorScheme.inversePrimary,
                  child: SafeArea(
                    bottom: false,
                    child: SizedBox(
                      height: kToolbarHeight,
                      child: Row(
                        children: [
                          if (_shouldShowHeaderBackButton)
                            BackButton(onPressed: _handleShellBack),
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                child: Text(
                                  _contentHeaderTitle(l10n),
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ),
                            ),
                          ),
                          if (_showSportFilterButton)
                            _buildSportFilterHeaderButton()!,
                          if (_showMyWorkoutsLayoutButton)
                            _buildMyWorkoutsLayoutHeaderButton()!,
                          if (_showStravaApiSyncButton)
                            _buildStravaApiSyncHeaderButton()!,
                          _buildGarminSyncHeaderButton(),
                          if (_isViewingWorkout) _buildWorkoutDetailMenu(),
                          if (_isViewingOwnProfile) _buildProfileMenu(),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(child: _buildContent()),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: _buildFab(l10n),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return GromShellScope(
      openUserProfile: _openUserProfileInShell,
      openWorkout: _openWorkoutInShell,
      child: PopScope(
        canPop: !_shouldInterceptPop,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) {
            _handleShellBack();
          }
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= kWideLayoutBreakpoint;
            if (isWide) {
              return _buildWideLayout(l10n);
            }
            return _buildNarrowLayout(l10n);
          },
        ),
      ),
    );
  }
}
