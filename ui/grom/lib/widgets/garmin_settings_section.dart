import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:grom/l10n/app_localizations.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/garmin_messages.dart';
import '../services/garmin_api_client.dart';
import '../services/garmin_settings.dart';
import '../services/garmin_sync_service.dart';

class GarminSettingsSection extends StatefulWidget {
  const GarminSettingsSection({super.key, required this.service});

  final GarminSyncService service;

  @override
  State<GarminSettingsSection> createState() => _GarminSettingsSectionState();
}

class _GarminSettingsSectionState extends State<GarminSettingsSection> {
  final _keyController = TextEditingController();
  final _limitFocus = FocusNode();
  late ({GarminAccount? account, String? key}) _savedCredentials;
  late final _limitController =
      TextEditingController(text: '${_service.limit}');
  GarminSyncService get _service => widget.service;

  @override
  void initState() {
    super.initState();
    _restoreKey();
    _limitFocus.addListener(_onLimitFocusChanged);
    _service.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(covariant GarminSettingsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.service != _service) {
      oldWidget.service.removeListener(_onChanged);
      _service.addListener(_onChanged);
      _restoreKey();
      _limitController.text = '${_service.limit}';
    }
  }

  @override
  void dispose() {
    _service.removeListener(_onChanged);
    _limitFocus.dispose();
    _keyController.dispose();
    _limitController.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    if (_savedCredentials != _credentials) _restoreKey();
    setState(() {});
  }

  ({GarminAccount? account, String? key}) get _credentials =>
      (account: _service.account, key: _service.savedPersonalKey);

  void _restoreKey() {
    _savedCredentials = _credentials;
    _keyController.text = _savedCredentials.key ?? '';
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

  void _onLimitFocusChanged() {
    if (!_limitFocus.hasFocus) _saveLimit();
  }

  Future<void> _saveLimit() async {
    if (_service.busy || !_service.enabled) return;
    final limit = garminSyncLimit(int.tryParse(_limitController.text));
    if (limit != _service.limit) _showProblem(await _service.setLimit(limit));
    if (mounted) _limitController.text = '${_service.limit}';
  }

  Future<void> _connect() async {
    final limit = garminSyncLimit(int.tryParse(_limitController.text));
    final problem = await _service.connect(_keyController.text, limit);
    if (!mounted) return;
    _showProblem(problem);
    if (problem == null) {
      _restoreKey();
      _limitController.text = '${_service.limit}';
    }
  }

  Future<void> _disconnect() async {
    final problem = await _service.disconnect();
    if (!mounted) return;
    _showProblem(problem);
    if (problem == null) {
      _restoreKey();
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = _service;
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final loadProblem = service.loadProblem;
    final statusColor = service.connected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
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
                      _restoreKey();
                      _limitController.text = '${service.limit}';
                    }
                  },
          ),
          if (service.enabled) ...[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: _openKeyPage,
                child: Text(l10n.garminGetKey),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _keyController,
              enabled: !service.busy,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: l10n.garminPersonalKey,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _limitController,
              focusNode: _limitFocus,
              enabled: !service.busy,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onTapOutside: (_) => _limitFocus.unfocus(),
              decoration: InputDecoration(
                labelText: l10n.apiSyncLimitLabel,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(Icons.circle, size: 12, color: statusColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    service.connected
                        ? l10n.garminConnected
                        : l10n.garminDisconnected,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: statusColor),
                  ),
                ),
              ],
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
