import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../auth_storage.dart';
import '../l10n/app_localizations.dart';
import '../server_storage.dart';

typedef WorkoutSyncResult = ({int imported, String? message});
typedef WorkoutSyncSource = ({
  String name,
  Future<WorkoutSyncResult> Function() run,
});

class WorkoutSyncButton extends StatefulWidget {
  const WorkoutSyncButton({
    super.key,
    required this.sources,
    required this.busy,
    required this.onWorkoutsImported,
  });

  final List<WorkoutSyncSource> sources;
  final bool busy;
  final VoidCallback onWorkoutsImported;

  @override
  State<WorkoutSyncButton> createState() => _WorkoutSyncButtonState();
}

class _WorkoutSyncButtonState extends State<WorkoutSyncButton> {
  bool _syncing = false;

  Future<void> _sync() async {
    if (_syncing || widget.busy || widget.sources.isEmpty) return;
    final sources = List.of(widget.sources);
    final server = ServerStorage.cachedBaseUrl;
    final navigator = Navigator.of(context, rootNavigator: true);
    final activeSource = ValueNotifier(sources.first.name);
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
              Expanded(
                child: ValueListenableBuilder<String>(
                  valueListenable: activeSource,
                  builder: (context, name, _) => Text(
                      AppLocalizations.of(context)!.workoutSyncProgress(name)),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    setState(() => _syncing = true);
    unawaited(navigator.push(progress));
    final messages = <String>[];
    var imported = 0;
    try {
      final token = await AuthStorage.getToken();
      Future<bool> sameSession() async {
        final current = await AuthStorage.getToken();
        return mounted &&
            progress.isActive &&
            token != null &&
            token.isNotEmpty &&
            current == token &&
            ServerStorage.cachedBaseUrl == server;
      }

      for (final source in sources) {
        if (!await sameSession()) return;
        activeSource.value = source.name;
        final result = await source.run();
        final message = result.message;
        if (message == null) return;
        imported += result.imported;
        if (!mounted) return;
        messages.add(AppLocalizations.of(context)!
            .workoutSyncResult(source.name, message));
      }

      if (!await sameSession() || !mounted) return;
      if (imported > 0) widget.onWorkoutsImported();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(messages.join('\n'))),
      );
    } finally {
      if (navigator.mounted && progress.isActive) {
        navigator.removeRoute(progress);
      }
      activeSource.dispose();
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.sources.isEmpty) return const SizedBox.shrink();
    return IconButton(
      tooltip: AppLocalizations.of(context)!.workoutSync,
      onPressed: widget.busy || _syncing ? null : _sync,
      icon: const Icon(Symbols.directory_sync),
    );
  }
}
