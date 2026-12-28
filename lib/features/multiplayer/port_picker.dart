import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:prism_ui/prism_ui.dart' as ui;

import '../../app/feedback.dart';
import '../../core/storage_manager.dart';
import '../../l10n/localization.dart';
import 'port_plan.dart';

typedef ScanListeningPorts = Future<List<Map<String, dynamic>>> Function();

Future<Map<String, dynamic>?> showPortPicker(
  BuildContext context, {
  required Map<String, dynamic> initial,
  List<Map<String, dynamic>> primary = const [],
  required ScanListeningPorts scan,
  required Set<String> protocols,
  required int maxPorts,
  required bool allowEmpty,
  String? title,
  bool hideTemporary = false,
}) {
  PortPlan plan;
  try {
    plan = PortPlan.fromJson(initial);
  } on FormatException {
    showAppError(context, context.l10n.mpPickerInvalid);
    plan = PortPlan();
  }
  return ui.showModalSideSheet<Map<String, dynamic>>(
    context: context,
    builder: (_) => _PortPicker(
      title: title,
      plan: plan,
      primary: primary,
      scan: scan,
      protocols: protocols,
      maxPorts: maxPorts,
      allowEmpty: allowEmpty,
      hideTemporary: hideTemporary,
    ),
  );
}

Future<int?> showSinglePortPicker(
  BuildContext context, {
  required ScanListeningPorts scan,
}) => ui.showModalSideSheet<int>(
  context: context,
  builder: (_) => _PortPicker(numberOnly: true, plan: PortPlan(), scan: scan),
);

class _PortPicker extends StatefulWidget {
  const _PortPicker({
    required this.plan,
    required this.scan,
    this.primary = const [],
    this.title,
    this.protocols = const {'tcp', 'udp'},
    this.maxPorts = PortPlan.maxPorts,
    this.allowEmpty = true,
    this.numberOnly = false,
    this.hideTemporary = false,
  });

  final PortPlan plan;
  final List<Map<String, dynamic>> primary;
  final ScanListeningPorts scan;
  final String? title;
  final Set<String> protocols;
  final int maxPorts;
  final bool allowEmpty;
  final bool numberOnly;
  final bool hideTemporary;

  @override
  State<_PortPicker> createState() => _PortPickerState();
}

class _PortPickerState extends State<_PortPicker> {
  final _address = TextEditingController(text: '127.0.0.1');
  final _port = TextEditingController();
  final _exposed = TextEditingController();
  bool get _onePort => widget.maxPorts == 1;
  bool get _bothProtocols => !_onePort && widget.protocols.length == 2;
  late String _protocol = _bothProtocols ? 'both' : widget.protocols.first;
  bool _mapPort = false;
  bool _review = false;
  late bool _hideTemporary = widget.hideTemporary;
  bool _showBackground = false;
  bool _loading = false;
  bool _scanFailed = false;
  List<ListeningProcess> _processes = [];
  String _query = '';
  late final _search = flapp.AppBarSearchState(
    onSearch: (value) => setState(() => _query = value.trim().toLowerCase()),
  );

  PortPlan get _plan => widget.plan;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  @override
  void dispose() {
    _address.dispose();
    _port.dispose();
    _exposed.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _scanFailed = false;
    });
    try {
      final data = await widget.scan();
      if (mounted) _processes = data.map(ListeningProcess.fromJson).toList();
    } catch (_) {
      if (!mounted) return;
      if (_processes.isEmpty) {
        _scanFailed = true;
      } else {
        showAppError(context, context.l10n.mpPickerScanFailed);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _clearSelection() {
    _plan.manual.clear();
    _plan.tracked.clear();
  }

  bool _isPrimary(PortRule rule) => widget.primary.any(
    (port) =>
        port['protocol'] == rule.protocol &&
        (port['exposed'] == rule.exposed ||
            port['port'] == rule.port && port['address'] == rule.address),
  );

  bool _add(List<PortRule> rules) {
    if (rules.any(_isPrimary)) {
      showAppError(context, context.l10n.mpPrimaryConflict);
      return false;
    }
    if (_onePort && rules.length == 1) _clearSelection();
    final error = {..._plan.manual, ...rules}.length > widget.maxPorts
        ? PortPlanError.limit
        : _plan.add(rules);
    if (error != null) {
      showAppError(context, switch (error) {
        PortPlanError.conflict => context.l10n.mpPickerConflict,
        PortPlanError.limit => context.l10n.mpPortsLimit(widget.maxPorts),
      });
      return false;
    }
    setState(() {});
    return true;
  }

  Future<void> _addManual() async {
    var address = _address.text.trim();
    if (InternetAddress.tryParse(address) == null && address.isNotEmpty) {
      try {
        final result = await InternetAddress.lookup(
          address,
          type: InternetAddressType.IPv4,
        );
        if (!mounted) return;
        address =
            result
                .map((ip) => ip.address)
                .where(isLocalPortAddress)
                .firstOrNull ??
            '';
      } on SocketException {
        if (!mounted) return;
        address = '';
      }
    }
    if (!isLocalPortAddress(address)) {
      showAppError(context, context.l10n.mpPickerAddressInvalid);
      return;
    }
    final port = parsePortNumber(_port.text);
    final exposed = _mapPort ? parsePortNumber(_exposed.text) : port;
    if (port == null || exposed == null) {
      showAppError(context, context.l10n.lanPortInvalid);
      return;
    }
    final added = _add([
      for (final protocol in widget.protocols)
        if (_protocol == 'both' || _protocol == protocol)
          (protocol: protocol, address: address, port: port, exposed: exposed),
    ]);
    if (added) {
      _port.clear();
      _exposed.clear();
    }
  }

  void _togglePort(PortRule rule) {
    if (widget.numberOnly) {
      Navigator.of(context).pop(rule.port);
    } else if (_plan.manual.contains(rule)) {
      setState(() {
        _plan.manual.remove(rule);
        if (_plan.count == 0) _review = false;
      });
    } else {
      _add([rule]);
    }
  }

  void _toggleTracking(String path) {
    final key = path.toLowerCase();
    if (_plan.tracked.containsKey(key)) {
      setState(() {
        _plan.tracked.remove(key);
        if (_plan.count == 0) _review = false;
      });
    } else if (!_onePort && _plan.tracked.length >= PortPlan.maxPrograms) {
      showAppError(context, context.l10n.mpPickerLimit);
    } else {
      setState(() {
        if (_onePort) _clearSelection();
        _plan.tracked[key] = path;
      });
    }
  }

  Future<void> _trackExecutable() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['exe'],
    );
    final path = result?.files.single.path;
    if (mounted &&
        path != null &&
        !_plan.tracked.containsKey(path.toLowerCase())) {
      _toggleTracking(path);
    }
  }

  String? _selectionIssue(AppLocalizations text) {
    if (_plan.manual.length > widget.maxPorts) {
      return text.mpPortsLimit(widget.maxPorts);
    }
    if (_plan.manual.any((rule) => !widget.protocols.contains(rule.protocol))) {
      return text.mpPickerUnsupported;
    }
    if (!widget.allowEmpty && _plan.count == 0) return text.mpPortsRequired;
    return null;
  }

  void _finish() {
    if (widget.numberOnly) {
      final port = parsePortNumber(_port.text);
      if (port == null) {
        showAppError(context, context.l10n.lanPortInvalid);
        return;
      }
      Navigator.of(context).pop(port);
      return;
    }
    if (!validPortExclusions(_plan.exclude)) {
      showAppError(context, context.l10n.mpPickerExcludeInvalid);
      return;
    }
    Navigator.of(context).pop(_plan.toJson());
  }

  Widget _manualForm() {
    final text = context.l10n;
    return Column(
      children: [
        ui.ListHeader(
          title: text.mpPickerManual,
          atTop: true,
          trailing: widget.numberOnly
              ? null
              : ui.TextButton.icon(
                  onPressed: _addManual,
                  icon: const ui.GlyphIcon(flapp.AppGlyphs.add),
                  label: Text(text.add),
                ),
        ),
        ui.generateGroup([
          if (!widget.numberOnly) ...[
            flapp.FormRowSelect<String>(
              title: text.mpPickerProtocol,
              value: _protocol,
              enabled: widget.protocols.length > 1,
              options: [
                if (_bothProtocols) ('both', 'TCP + UDP'),
                for (final protocol in widget.protocols)
                  (protocol, protocol.toUpperCase()),
              ],
              onChanged: (value) => setState(() => _protocol = value!),
            ),
            flapp.FormRow(
              title: text.mpPickerAddress,
              trailing: flapp.FormRowTextField(controller: _address),
            ),
          ],
          flapp.FormRow(
            title: text.listenPort,
            trailing: flapp.FormRowTextField(
              controller: _port,
              keyboardType: TextInputType.number,
              hintText: '1–65535',
              onFieldSubmitted: (_) =>
                  widget.numberOnly ? _finish() : _addManual(),
            ),
          ),
          if (!widget.numberOnly)
            flapp.FormRowSwitch(
              title: text.mpPickerMap,
              value: _mapPort,
              onChanged: (value) => setState(() => _mapPort = value),
            ),
          if (_mapPort)
            flapp.FormRow(
              title: text.mpPickerExposed,
              trailing: flapp.FormRowTextField(
                controller: _exposed,
                keyboardType: TextInputType.number,
                hintText: '1–65535',
                onFieldSubmitted: (_) => _addManual(),
              ),
            ),
        ]),
      ],
    );
  }

  Widget _filters() {
    final text = context.l10n;
    final background = _processes.where((process) => process.background).length;
    return ui.generateSection(
      title: text.mpPickerProcesses,
      atTop: _query.isNotEmpty,
      items: [
        if (!widget.numberOnly)
          ui.DecorationListItem(
            title: Text(text.mpTrackExecutable),
            onPressed: _trackExecutable,
            trailing: const ui.GlyphIcon(flapp.AppGlyphs.folder),
          ),
        flapp.FormRowSwitch(
          title: text.mpPickerHideTemporary,
          value: _hideTemporary,
          onChanged: (value) => setState(() => _hideTemporary = value),
        ),
        flapp.FormRowSwitch(
          title: text.mpPickerBackground(background),
          value: _showBackground,
          onChanged: (value) => setState(() => _showBackground = value),
        ),
        if (!widget.numberOnly)
          flapp.FormRow(
            title: text.mpPickerExclude,
            help: text.mpPickerTrackHelp,
            trailing: flapp.FormRowTextField(
              initialValue: _plan.exclude,
              hintText: '80,443,9000-9010',
              onChanged: (value) => _plan.exclude = value,
            ),
          ),
      ],
    );
  }

  String _label(PortRule port) =>
      '${port.protocol.toUpperCase()} ${port.port} · ${port.address}';

  Widget _processRow(ListeningProcess process, List<PortRule> ports) {
    final text = context.l10n;
    final tracked = _plan.tracked.containsKey(process.path.toLowerCase());
    final bulk =
        !widget.numberOnly && !_onePort && ports.length <= widget.maxPorts;
    final canAdd = bulk && !ports.every(_plan.manual.contains);
    return Padding(
      key: ValueKey(process.pid),
      padding: const EdgeInsets.only(top: 12),
      child: ui.generateGroup([
        ui.DecorationListItem(
          title: ui.Tooltip(
            message: process.path,
            child: Text(
              process.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          subtitle: Text(
            text.mpPickerProcessInfo(
              process.pid,
              formatStorageBytes(process.memory),
            ),
          ),
          onPressed: canAdd ? () => _add(ports) : null,
          trailing: widget.numberOnly || !bulk && !process.canTrack
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (process.canTrack)
                      Flexible(
                        child: ui.Tooltip(
                          message: text.mpPickerTrackHelp,
                          child: ui.Chip(
                            label: text.mpPickerTrack,
                            selected: tracked,
                            onPressed: () => _toggleTracking(process.path),
                          ),
                        ),
                      ),
                    if (bulk)
                      ui.IconButton(
                        tooltip: text.mpPickerAddAll,
                        onPressed: canAdd ? () => _add(ports) : null,
                        icon: ui.GlyphIcon(
                          canAdd ? flapp.AppGlyphs.add : flapp.AppGlyphs.check,
                        ),
                      ),
                  ],
                ),
        ),
        ui.DecorationListItem(
          title: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final port in ports)
                ui.Chip(
                  label: _label(port),
                  selected: _plan.manual.contains(port),
                  onPressed: () => _togglePort(port),
                ),
            ],
          ),
        ),
      ]),
    );
  }

  Widget _processList() {
    final text = context.l10n;
    final rows = <(ListeningProcess, List<PortRule>)>[];
    for (final process in _processes) {
      if (process.background && !_showBackground) continue;
      final ports = process.matchingPorts(_query, _hideTemporary)
        ..removeWhere(
          (port) =>
              !widget.protocols.contains(port.protocol) || _isPrimary(port),
        );
      if (ports.isNotEmpty) rows.add((process, ports));
    }
    return ListView.builder(
      key: PageStorageKey(_query.isNotEmpty),
      padding: _padding,
      itemCount: rows.length + 1,
      itemBuilder: (context, index) {
        if (index > 0) {
          final (process, ports) = rows[index - 1];
          return _processRow(process, ports);
        }
        return Column(
          children: [
            if (_query.isEmpty) _manualForm(),
            _filters(),
            if (rows.isEmpty && !_loading)
              ui.NullStatus(
                scrollable: false,
                label: _scanFailed
                    ? text.mpPickerScanFailed
                    : text.mpPickerNoPorts,
                illustration: _scanFailed
                    ? flapp.AppIllustration.error
                    : _query.isNotEmpty
                    ? flapp.AppIllustration.search
                    : flapp.AppIllustration.data,
                action: _scanFailed
                    ? ui.TonalButton(label: text.refresh, onPressed: _refresh)
                    : null,
              ),
          ],
        );
      },
    );
  }

  Widget _selected() {
    final text = context.l10n;
    return ListView(
      key: const PageStorageKey('selected'),
      padding: _padding,
      children: [
        ui.AnimatedEntries(
          grouped: true,
          children: [
            for (final rule in _plan.manual)
              ui.DecorationListItem(
                key: ValueKey(rule),
                invalid: !widget.protocols.contains(rule.protocol),
                title: Text(_label(rule)),
                subtitle: rule.exposed == rule.port
                    ? null
                    : Text(text.mpPickerMappedTo(rule.exposed)),
                trailing: ui.IconButton(
                  tooltip: text.remove,
                  icon: const ui.GlyphIcon(flapp.AppGlyphs.removeCircle),
                  onPressed: () => _togglePort(rule),
                ),
              ),
            for (final path in _plan.tracked.values)
              ui.DecorationListItem(
                key: ValueKey(path),
                title: Text(text.mpPickerTracking(p.windows.basename(path))),
                subtitle: Text(path),
                trailing: ui.IconButton(
                  tooltip: text.remove,
                  icon: const ui.GlyphIcon(flapp.AppGlyphs.removeCircle),
                  onPressed: () => _toggleTracking(path),
                ),
              ),
          ],
        ),
      ],
    );
  }

  static const _padding = EdgeInsets.fromLTRB(
    16,
    flapp.SideSheetScaffold.headerHeight + 12,
    16,
    flapp.FadeEdge.defaultExtent,
  );

  @override
  Widget build(BuildContext context) {
    final text = context.l10n;
    final issue = _selectionIssue(text);
    return flapp.SideSheetScaffold(
      title: _review
          ? text.selectedPatch
          : widget.title ??
                (widget.numberOnly || _onePort
                    ? text.mpPickSinglePort
                    : text.mpPickPorts),
      isLoading: _loading,
      fadeBottom: false,
      searchHint: text.mpPickerSearch,
      searchState: _review ? null : _search,
      actions: [
        if (!_review)
          flapp.SideSheetHeaderButton(
            tooltip: text.refresh,
            icon: const ui.GlyphIcon(flapp.AppGlyphs.refresh),
            onPressed: _loading ? null : _refresh,
          ),
      ],
      body: Column(
        children: [
          Expanded(
            child: flapp.FadeEdge(
              side: flapp.FadeEdgeSide.bottom,
              child: ui.Scrollbar(
                controller: null,
                child: _review ? _selected() : _processList(),
              ),
            ),
          ),
          if (issue != null)
            ui.ListFooter(text: issue, last: true)
          else if (_onePort && !_review)
            ui.ListFooter(text: text.mpPickerOnePort, last: true),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: widget.numberOnly
                        ? null
                        : ui.TextButton(
                            onPressed: _plan.count == 0
                                ? null
                                : () => setState(() {
                                    _review = !_review;
                                    _query = '';
                                  }),
                            child: Text(
                              _review
                                  ? text.back
                                  : text.mpPickerSelected(_plan.count),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                  ),
                ),
                ui.TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(text.cancel),
                ),
                ui.FilledButton(
                  onPressed: issue == null ? _finish : null,
                  child: Text(text.done),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
