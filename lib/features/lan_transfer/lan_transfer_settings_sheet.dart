import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:prism_ui/prism_ui.dart' as ui;

import '../../app/feedback.dart' as appui;
import '../../l10n/localization.dart';
import 'lan_transfer_models.dart';
import 'lan_transfer_service.dart';

Future<void> showLanTransferSettingsSheet(
  BuildContext context, {
  required LanTransferService service,
}) async {
  await ui.showFormSheet<void>(
    context: context,
    builder: (_) => _LanTransferSettingsSheet(service: service),
  );
}

class _LanTransferSettingsSheet extends StatefulWidget {
  const _LanTransferSettingsSheet({required this.service});

  final LanTransferService service;

  @override
  State<_LanTransferSettingsSheet> createState() =>
      _LanTransferSettingsSheetState();
}

class _LanTransferSettingsSheetState extends State<_LanTransferSettingsSheet> {
  late final TextEditingController _displayName;
  late final TextEditingController _port;
  late final TextEditingController _discoveryPort;
  late final TextEditingController _multicastAddress;
  late int _parallelStreams;
  late bool _autoAcceptTrusted;
  late bool _reportEnabled;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final value = widget.service.transferSettings;
    _displayName = TextEditingController(text: value.displayName);
    _port = TextEditingController(text: '${value.port}');
    _discoveryPort = TextEditingController(text: '${value.discoveryPort}');
    _multicastAddress = TextEditingController(text: value.multicastAddress);
    _parallelStreams = value.parallelStreams;
    _autoAcceptTrusted = value.autoAcceptTrusted;
    _reportEnabled = value.reportEnabled;
  }

  @override
  void dispose() {
    _displayName.dispose();
    _port.dispose();
    _discoveryPort.dispose();
    _multicastAddress.dispose();
    super.dispose();
  }

  bool get _networkDraftChanged {
    final value = widget.service.transferSettings;
    return int.tryParse(_port.text.trim()) != value.port ||
        int.tryParse(_discoveryPort.text.trim()) != value.discoveryPort ||
        _multicastAddress.text.trim() != value.multicastAddress;
  }

  Future<void> _save() async {
    final displayName = _displayName.text.trim();
    final port = int.tryParse(_port.text.trim());
    final discoveryPort = int.tryParse(_discoveryPort.text.trim());
    final multicast = InternetAddress.tryParse(_multicastAddress.text.trim());
    if (displayName.isEmpty) {
      appui.showAppError(context, context.l10n.lanDeviceNameRequired);
      return;
    }
    if (port == null ||
        port < 1 ||
        port > 65535 ||
        discoveryPort == null ||
        discoveryPort < 1 ||
        discoveryPort > 65535) {
      appui.showAppError(context, context.l10n.lanPortInvalid);
      return;
    }
    if (multicast == null ||
        multicast.type != InternetAddressType.IPv4 ||
        multicast.rawAddress.first < 224 ||
        multicast.rawAddress.first > 239) {
      appui.showAppError(context, context.l10n.lanMulticastInvalid);
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.service.saveTransferSettings(
        LanTransferSettings(
          displayName: displayName,
          port: port,
          discoveryPort: discoveryPort,
          multicastAddress: multicast.address,
          parallelStreams: _parallelStreams,
          autoAcceptTrusted: _autoAcceptTrusted,
          reportEnabled: _reportEnabled,
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _portRow({
    required String title,
    required TextEditingController controller,
    required bool enabled,
  }) => flapp.FormRow(
    title: title,
    trailing: flapp.FormRowTextField(
      controller: controller,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(5),
      ],
      enabled: enabled,
      onChanged: (_) => setState(() {}),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.service,
    builder: (context, _) {
      final networkBusy = widget.service.activeSessions.isNotEmpty;
      final networkEditable = !_saving && !networkBusy;
      return flapp.FormPage(
        title: context.l10n.lanConnectionSettings,
        onSave: _save,
        saving: _saving,
        canSave: !networkBusy || !_networkDraftChanged,
        children: [
          ui.generateSection(
            title: context.l10n.lanTransferSettings,
            items: [
              flapp.FormRow(
                title: context.l10n.lanDeviceName,
                trailing: flapp.FormRowTextField(
                  controller: _displayName,
                  enabled: !_saving,
                  textInputAction: TextInputAction.next,
                ),
              ),
            ],
          ),
          ui.generateSection(
            title: context.l10n.lanNetworkSettings,
            items: [
              _portRow(
                title: context.l10n.lanListenPort,
                controller: _port,
                enabled: networkEditable,
              ),
              _portRow(
                title: context.l10n.lanDiscoveryPort,
                controller: _discoveryPort,
                enabled: networkEditable,
              ),
              flapp.FormRow(
                title: context.l10n.lanMulticastAddress,
                trailing: flapp.FormRowTextField(
                  controller: _multicastAddress,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.done,
                  autocorrect: false,
                  enableSuggestions: false,
                  enabled: networkEditable,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
            footer: [
              if (networkBusy) context.l10n.lanNetworkSettingsBusy,
              context.l10n.lanNetworkSettingsDescription,
            ].join('\n'),
          ),
          ui.generateSection(
            title: context.l10n.lanTransferOptions,
            items: [
              flapp.FormRowSelect<int>(
                title: context.l10n.lanParallelStreams,
                value: _parallelStreams,
                options: [
                  for (var count = 1; count <= 16; count++) (count, '$count'),
                ],
                enabled: !_saving,
                onChanged: (value) => setState(() => _parallelStreams = value!),
              ),
              flapp.FormRow(
                title: context.l10n.lanAutoAcceptTrusted,
                help: context.l10n.lanAutoAcceptTrustedDescription,
                onPressed: _saving
                    ? null
                    : () => setState(
                        () => _autoAcceptTrusted = !_autoAcceptTrusted,
                      ),
                trailing: ui.Switch(
                  value: _autoAcceptTrusted,
                  semanticLabel: context.l10n.lanAutoAcceptTrusted,
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _autoAcceptTrusted = value),
                ),
              ),
              flapp.FormRow(
                title: context.l10n.lanReportEnabled,
                help: context.l10n.lanReportEnabledDescription,
                onPressed: _saving
                    ? null
                    : () => setState(() => _reportEnabled = !_reportEnabled),
                trailing: ui.Switch(
                  value: _reportEnabled,
                  semanticLabel: context.l10n.lanReportEnabled,
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _reportEnabled = value),
                ),
              ),
            ],
            footer: context.l10n.lanParallelStreamsDescription,
          ),
        ],
      );
    },
  );
}
