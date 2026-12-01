import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:grom/l10n/app_localizations.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/garmin_api_client.dart';
import '../services/garmin_sync_service.dart';

String garminProblemMessage(AppLocalizations l10n, GarminProblem problem) =>
    switch (problem) {
      GarminProblem.authorization => l10n.garminKeyRejected,
      GarminProblem.rateLimit => l10n.garminRateLimited,
      GarminProblem.track => l10n.garminTrackFailed,
      GarminProblem.storage => l10n.garminStorageFailed,
      GarminProblem.grom => l10n.garminUploadFailed,
      GarminProblem.request => l10n.garminRequestFailed,
    };

class GarminSettingsSection extends StatefulWidget {
  const GarminSettingsSection({super.key, required this.service});

  final GarminSyncService service;

  @override
  State<GarminSettingsSection> createState() => _GarminSettingsSectionState();
}

class _GarminSettingsSectionState extends State<GarminSettingsSection> {
  final _keyController = TextEditingController();
  late final _limitController =
      TextEditingController(text: '${_service.limit}');
  GarminSyncService get _service => widget.service;

  @override
  void initState() {
    super.initState();
    _service.addListener(_onChanged);
  }

  @override
  void dispose() {
    _service.removeListener(_onChanged);
    _keyController.dispose();
    _limitController.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _showProblem(GarminProblem? problem) {
    if (!mounted || problem == null) return;
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(garminProblemMessage(l10n, problem))),
    );
  }

  Future<void> _openKeyPage() async {
    final launched = await launchUrl(
      Uri.parse('https://connect.garmin.com/app/settings/personalApiToken'),
      mode: LaunchMode.externalApplication,
    );
    if (!launched) _showProblem(GarminProblem.request);
  }

  Future<void> _saveLimit() async {
    final limit = garminSyncLimit(int.tryParse(_limitController.text));
    _showProblem(await _service.setLimit(limit));
    if (mounted) _limitController.text = '${_service.limit}';
  }

  Future<void> _connect() async {
    final limit = garminSyncLimit(int.tryParse(_limitController.text));
    final problem = await _service.connect(_keyController.text, limit);
    if (!mounted) return;
    _showProblem(problem);
    if (problem == null) {
      _keyController.clear();
      _limitController.text = '${_service.limit}';
    }
  }

  Future<void> _disconnect() async {
    final problem = await _service.disconnect();
    if (!mounted) return;
    _showProblem(problem);
    if (problem == null) {
      _keyController.clear();
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = _service;
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final loadProblem = service.loadProblem;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Garmin', style: theme.textTheme.titleLarge),
        const SizedBox(height: 16),
        if (service.loading)
          const LinearProgressIndicator()
        else if (loadProblem != null) ...[
          Text(garminProblemMessage(l10n, loadProblem)),
          TextButton(
            onPressed: service.busy ? null : service.retryLoad,
            child: Text(l10n.retry),
          ),
        ] else ...[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.garminImportToggle),
            value: service.enabled,
            onChanged: service.busy
                ? null
                : (enabled) async {
                    final problem = await service.setEnabled(enabled);
                    if (!mounted) return;
                    _showProblem(problem);
                    if (problem == null) {
                      _keyController.clear();
                      _limitController.text = '${service.limit}';
                    }
                  },
          ),
          if (service.enabled) ...[
            Text(l10n.garminVisibilityInfo, style: theme.textTheme.bodyMedium),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: _openKeyPage,
                child: Text(l10n.garminGetKey),
              ),
            ),
            TextField(
              controller: _keyController,
              enabled: !service.busy,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: l10n.garminPersonalKey),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _limitController,
                    enabled: !service.busy,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onSubmitted: (_) => _saveLimit(),
                    decoration:
                        InputDecoration(labelText: l10n.garminSyncLimit),
                  ),
                ),
                IconButton(
                  onPressed: service.busy ? null : _saveLimit,
                  tooltip: l10n.save,
                  icon: const Icon(Icons.save_outlined),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              service.connected
                  ? l10n.garminConnected
                  : l10n.garminDisconnected,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: service.busy || _keyController.text.trim().isEmpty
                      ? null
                      : _connect,
                  child: Text(l10n.garminConnect),
                ),
                if (service.connected)
                  OutlinedButton(
                    onPressed: service.busy ? null : _disconnect,
                    child: Text(l10n.garminDisconnect),
                  ),
              ],
            ),
          ] else if (service.connected)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton(
                onPressed: service.busy ? null : _disconnect,
                child: Text(l10n.garminDisconnect),
              ),
            ),
          if (service.busy) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],
        ],
        const SizedBox(height: 32),
        const Divider(),
        const SizedBox(height: 32),
      ],
    );
  }
}
