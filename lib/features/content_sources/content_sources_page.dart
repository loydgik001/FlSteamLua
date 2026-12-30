import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/routes.dart' as appui;

import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';

import '../../app/presentation/collection_groups.dart';
import '../../core/settings_store.dart';
import '../../core/task_center.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../key_cache/key_cache_service.dart';
import '../editor/editor_development_guide.dart';
import '../manifests/manifest_source_service.dart';
import '../manifests/manifest_script_parser.dart';
import 'content_source_registry.dart';
import 'content_source_authorization.dart';
import 'content_source_authorization_form.dart';
import 'database_source_details_sheet.dart';
import 'script_source_editor_page.dart';

class ContentSourcesPage extends StatefulWidget {
  const ContentSourcesPage({
    super.key,
    required this.registry,
    required this.tasks,
    this.initialSourceId,
  });
  final ContentSourceRegistry registry;
  final TaskCenter tasks;
  final String? initialSourceId;

  @override
  State<ContentSourcesPage> createState() => _ContentSourcesPageState();
}

class _ContentSourcesPageState extends State<ContentSourcesPage>
    with GroupedPage<ContentSourcesPage> {
  @override
  GroupScope get groupScope => GroupScope.contentSources;
  @override
  SettingsStore get groupSettings => widget.registry.settings;

  String _filter = 'all';
  String _density = 'standard';
  String _search = '';
  bool _busy = false;
  late final flapp.AppBarSearchState _searchState;

  @override
  void initState() {
    super.initState();
    _searchState = flapp.AppBarSearchState(
      onSearch: (value) => setState(() => _search = value),
    );
    _run(() async {
      await widget.registry.initialize();
      if (mounted && widget.initialSourceId != null) {
        await _edit(widget.registry.source(widget.initialSourceId!));
      }
    });
  }

  Future<bool> _run(Future<void> Function() action) async {
    if (mounted) setState(() => _busy = true);
    try {
      await action();
      return true;
    } catch (error) {
      if (mounted) {
        appui.showAppError(context, error);
      }
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _edit(ContentSourceDefinition source) async {
    final authorization = widget.registry.authorizationFor(source.id);
    final script = source.kind == ContentSourceKind.query
        ? widget.registry.manifests.sources
              .where((definition) => definition.id == _nativeId(source))
              .firstOrNull
        : null;
    if (authorization != null &&
        source.builtIn &&
        (script == null ||
            script.parameters.every((parameter) => parameter.isAppId))) {
      await ui.showFormSheet<void>(
        context: context,
        builder: (_) => ContentSourceAuthorizationForm(
          name: source.name,
          authorization: authorization,
        ),
      );
      return authorization.authorized;
    }
    final id = _nativeId(source);
    if (source.kind == ContentSourceKind.database) {
      final existing = widget.registry.keyCache.subscriptions
          .where((subscription) => subscription.id == id)
          .firstOrNull;
      if (existing == null) {
        if (mounted) {
          appui.showAppError(
            context,
            StateError(context.l10n.sourceDefinitionNotFound(id)),
          );
        }
        return false;
      }
      final result = await ui.showFormSheet<KeyCacheSubscription>(
        context: context,
        builder: (_) => SubscriptionSourceEditor(
          source: existing,
          settings: widget.registry.settings,
        ),
      );
      if (result == null) return false;
      final saved = await _run(() => widget.registry.keyCache.upsert(result));
      if (saved) await _run(() => widget.registry.initialize());
      return saved;
    }
    if (script == null) {
      if (mounted) {
        appui.showAppError(
          context,
          StateError(context.l10n.sourceDefinitionNotFound(id)),
        );
      }
      return false;
    }
    final saved = await ui.showFormSheet<bool>(
      context: context,
      builder: (_) => ScriptSourceEditor(
        service: widget.registry.manifests,
        source: script,
        authorization: authorization,
      ),
    );
    await _run(() => widget.registry.initialize());
    return saved == true;
  }

  String _nativeId(ContentSourceDefinition source) =>
      source.id.substring(source.id.indexOf(':') + 1);

  Future<void> _editScript(ContentSourceDefinition source) async {
    if (source.kind == ContentSourceKind.database) {
      final existing = widget.registry.keyCache.subscriptions.singleWhere(
        (value) => value.id == _nativeId(source),
      );
      final script = await Navigator.of(context).push<String>(
        appui.buildAppPageRoute<String>(
          context: context,
          builder: (_) =>
              DynamicSubscriptionScriptPage(script: existing.script),
        ),
      );
      if (script != null) {
        await _run(
          () => widget.registry.keyCache.upsert(
            existing.copyWith(script: script),
          ),
        );
      }
      return;
    }
    await Navigator.of(context).push(
      appui.buildAppPageRoute<void>(
        context: context,
        builder: (_) => ScriptSourceEditorPage(
          service: widget.registry.manifests,
          sourceId: _nativeId(source),
          title: source.name,
        ),
      ),
    );
    await _run(() => widget.registry.initialize());
  }

  void _validateScript(ContentSourceDefinition source) {
    try {
      final definition = ManifestScriptParser.parse(
        source.kind == ContentSourceKind.database
            ? widget.registry.keyCache.subscriptions
                  .singleWhere((value) => value.id == _nativeId(source))
                  .script
            : widget.registry.manifests.scriptFor(_nativeId(source)),
      );
      if (definition.kind != source.kind) {
        throw FormatException('Script type changed to ${definition.kind.name}');
      }
      if (source.kind == ContentSourceKind.query &&
          definition.id != _nativeId(source)) {
        throw FormatException('Script ID changed to ${definition.id}');
      }
      appui.showAppSuccess(context, context.l10n.scriptIsValid);
    } catch (error) {
      appui.showAppError(context, error);
    }
  }

  Future<void> _restoreScript(ContentSourceDefinition source) async {
    final accepted = await ui.showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (context) => ui.AlertDialog(
          title: context.l10n.restoreBuiltInScript,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.l10n.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(context.l10n.restore),
            ),
          ],
          child: Text(source.name),
        ),
      ),
    );
    if (accepted == true) {
      await _run(() async {
        if (source.kind == ContentSourceKind.database) {
          await widget.registry.keyCache.restoreBuiltInScript(
            _nativeId(source),
          );
        } else {
          await widget.registry.manifests.restoreBuiltInScript(
            _nativeId(source),
          );
        }
        await widget.registry.initialize();
      });
    }
  }

  Future<void> _importScriptFile() async {
    final selection = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['js'],
    );
    final path = selection?.files.single.path;
    if (path != null) {
      await _importSource(() => widget.registry.importScriptFile(File(path)));
    }
  }

  Future<void> _importScriptUrl() async {
    final url = await ui.showFormSheet<String>(
      context: context,
      builder: (_) => const _ScriptUrlImportForm(),
    );
    if (url != null) {
      await _importSource(() => widget.registry.importScriptUrl(url));
    }
  }

  Future<void> _importSource(
    Future<ContentSourceDefinition> Function() importSource,
  ) async {
    ContentSourceDefinition? imported;
    await _run(() async {
      imported = await importSource();
    });
    if (imported != null && mounted) await _edit(imported!);
  }

  Future<void> _createFromTemplate(String asset) async {
    ContentSourceDefinition? created;
    await _run(() async {
      created = await widget.registry.createFromTemplate(asset);
    });
    final definition = created;
    if (definition == null) return;
    var saved = false;
    try {
      if (mounted) {
        saved = await _edit(definition);
      }
    } finally {
      if (!saved) {
        if (mounted) {
          await _run(() => widget.registry.remove(definition.id));
        } else {
          await widget.registry.remove(definition.id);
        }
      }
    }
  }

  Future<void> _delete(ContentSourceDefinition source) async {
    final accepted = await ui.showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (context) => ui.AlertDialog(
          title: context.l10n.deleteSource,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.l10n.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(context.l10n.deleteSource),
            ),
          ],
          child: Text(context.l10n.deleteSourceConfirm),
        ),
      ),
    );
    if (accepted == true) await _run(() => widget.registry.remove(source.id));
  }

  List<ui.PopupMenuItem> _actions(ContentSourceDefinition source) => [
    ?membershipItem(source.id),
    if (source.kind == ContentSourceKind.database)
      ui.PopupMenuItem(
        glyph: flapp.AppGlyphs.drive,
        label: context.l10n.databaseDetails,
        onPressed: () => showDatabaseSourceDetailsSheet(
          context,
          service: widget.registry.keyCache,
          sourceId: _nativeId(source),
        ),
      ),
    ui.PopupMenuItem(
      glyph: flapp.AppGlyphs.code,
      label: context.l10n.editScript,
      onPressed: () => _editScript(source),
    ),
    ui.PopupMenuItem(
      glyph: flapp.AppGlyphs.settings,
      label: context.l10n.configureSource,
      onPressed: () => _edit(source),
    ),
    ui.PopupMenuItem(
      glyph: flapp.AppGlyphs.verified,
      label: context.l10n.validateScript,
      onPressed: () => _validateScript(source),
    ),
    if (source.builtIn)
      ui.PopupMenuItem(
        glyph: flapp.AppGlyphs.undo,
        label: context.l10n.restoreBuiltInScript,
        onPressed: () => _restoreScript(source),
      ),
    if (source.kind == ContentSourceKind.database ||
        (source.kind == ContentSourceKind.query &&
            widget.registry.manifests.supportsTest(_nativeId(source))))
      ui.PopupMenuItem(
        glyph: flapp.AppGlyphs.verified,
        label: source.kind == ContentSourceKind.database
            ? context.l10n.testAndUpdateSubscription
            : context.l10n.testSource,
        onPressed: () => _run(() async {
          await widget.tasks.run(context.l10n.testSource, (task) async {
            final result = await widget.registry.testSource(
              source.id,
              task: task,
            );
            if (!result.success) throw StateError(result.message);
            return result;
          });
          if (mounted) {
            appui.showAppSuccess(
              context,
              context.l10n.sourceTestPassed(source.name),
            );
          }
        }),
      ),
    if (source.kind == ContentSourceKind.database)
      ui.PopupMenuItem(
        glyph: flapp.AppGlyphs.refresh,
        label: context.l10n.updateSource,
        onPressed: () => _run(() async {
          await widget.tasks.run(
            context.l10n.updateSource,
            (task) => widget.registry.update(source.id, task: task),
          );
        }),
      ),
    ui.PopupMenuItem(
      glyph: source.enabled ? flapp.AppGlyphs.toggleOn : flapp.AppGlyphs.toggle,
      label: source.enabled
          ? context.l10n.disableSource
          : context.l10n.enableSource,
      onPressed: () =>
          _run(() => widget.registry.setEnabled(source.id, !source.enabled)),
    ),
    if (!source.builtIn)
      ui.PopupMenuItem(
        glyph: flapp.AppGlyphs.delete,
        label: context.l10n.deleteSource,
        danger: true,
        onPressed: () => _delete(source),
      ),
  ];

  bool _matches(ContentSourceDefinition source) {
    if (!matchesGroup(source.id)) return false;
    final query = _search.trim().toLowerCase();
    final matchesSearch =
        query.isEmpty ||
        '${source.name} ${source.description}'.toLowerCase().contains(query);
    return matchesSearch &&
        switch (_filter) {
          'database' => source.kind == ContentSourceKind.database,
          'query' => source.kind == ContentSourceKind.query,
          'lua' => source.capabilities.contains(ContentCapability.lua),
          'manifest' => source.providesManifests,
          'enabled' => source.enabled,
          'error' => source.hasError,
          _ => true,
        };
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.registry,
    builder: (_, _) => _page(),
  );

  List<ui.PopupMenuItem> get _newSourceItems => [
    ui.PopupMenuItem(
      glyph: flapp.AppGlyphs.drive,
      label: context.l10n.newDatabaseSource,
      onPressed: () =>
          _createFromTemplate('assets/content_source_templates/database.js'),
    ),
    ui.PopupMenuItem(
      glyph: flapp.AppGlyphs.search,
      label: context.l10n.newQuerySource,
      onPressed: () =>
          _createFromTemplate('assets/content_source_templates/query.js'),
    ),
  ];

  List<ui.PopupMenuItem> get _addItems => [
    ui.PopupMenuItem(
      glyph: flapp.AppGlyphs.add,
      label: context.l10n.newContentSource,
      subItems: _newSourceItems,
    ),
    ui.PopupMenuItem(
      glyph: flapp.AppGlyphs.rulePresets,
      label: context.l10n.createSourceFromTemplate,
      subItems: [
        ui.PopupMenuItem(
          glyph: flapp.AppGlyphs.drive,
          label: context.l10n.databaseTemplate,
          onPressed: () => _createFromTemplate(
            'assets/content_source_templates/key_subscription.js',
          ),
        ),
        ui.PopupMenuItem(
          glyph: flapp.AppGlyphs.branch,
          label: context.l10n.repositoryContentSource,
          onPressed: () => _createFromTemplate(
            'assets/content_source_templates/repository.js',
          ),
        ),
      ],
    ),
    ui.PopupMenuItem(
      glyph: flapp.AppGlyphs.importFile,
      label: context.l10n.importScriptSource,
      section: const ui.PopupMenuSection(),
      onPressed: _importScriptFile,
    ),
    ui.PopupMenuItem(
      glyph: flapp.AppGlyphs.link,
      label: context.l10n.importScriptFromUrl,
      onPressed: _importScriptUrl,
    ),
    createGroupItem,
  ];

  Widget _page() => flapp.AppScaffold(
    title: context.l10n.contentSources,
    bottom: groupHeader(),
    isLoading: _busy,
    searchState: _searchState,
    trailingAction: ui.PopupAnchor(
      key: const ValueKey('content-source-add'),
      targetBuilder: (open) => flapp.DashboardIconButton(
        glyph: flapp.AppGlyphs.add,
        tooltip: context.l10n.addContentSource,
        onPressed: _busy ? null : open,
      ),
      popupBuilder: (_) => ui.PopupMenu(items: _addItems),
    ),
    actionGroups: [
      [
        flapp.DashboardIconButton(
          glyph: flapp.AppGlyphs.refresh,
          tooltip: context.l10n.refresh,
          onPressed: _busy
              ? null
              : () => _run(() => widget.registry.initialize()),
        ),
        ui.PopupAnchor(
          key: const ValueKey('content-source-filter'),
          targetBuilder: (open) => flapp.DashboardIconButton(
            glyph: flapp.AppGlyphs.filter,
            tooltip: context.l10n.filter,
            onPressed: open,
          ),
          popupBuilder: (_) => ui.PopupMenu(
            items: [
              for (final item in [
                ('all', context.l10n.allSources),
                ('database', context.l10n.databaseSource),
                ('query', context.l10n.querySource),
                ('lua', context.l10n.luaSources),
                ('manifest', context.l10n.manifestSources),
                ('enabled', context.l10n.enabledSources),
                ('error', context.l10n.failedSources),
              ])
                ui.PopupMenuItem(
                  label: item.$2,
                  checked: _filter == item.$1,
                  onPressed: () => setState(() => _filter = item.$1),
                ),
            ],
          ),
        ),
      ],
      [
        ui.PopupAnchor(
          targetBuilder: (open) => flapp.DashboardIconButton(
            glyph: flapp.AppGlyphs.sort,
            tooltip: context.l10n.layout,
            onPressed: _busy ? null : open,
          ),
          popupBuilder: (_) => ui.PopupMenu(
            items: [
              for (final option in [
                ('comfortable', context.l10n.comfortable),
                ('standard', context.l10n.standard),
                ('compact', context.l10n.compact),
              ])
                ui.PopupMenuItem(
                  label: option.$2,
                  checked: _density == option.$1,
                  onPressed: () => setState(() => _density = option.$1),
                ),
            ],
          ),
        ),
      ],
    ],
    body: ui.WidthBuilder(builder: _grid),
  );

  Widget _grid(BuildContext context, double width) {
    final sources = widget.registry.sources.where(_matches).toList();
    final (minWidth, gap, lines) = switch (_density) {
      'comfortable' => (440.0, 24.0, 3),
      'compact' => (280.0, 8.0, 1),
      _ => (360.0, 16.0, 2),
    };
    final padding = ui.Scrollbar.pageContentPadding(
      context,
      top: context.contentTopPadding,
      bottom: 24,
    );
    final measure = ui.MeasureScope.of(context);
    final scale = math.max(
      1.0,
      measure.textHeight(ui.AppTextStyle.caption1) /
          ui.AppTextStyle.caption1.leading,
    );
    final available =
        width - padding.horizontal - ui.Scrollbar.gutterOf(context);
    final columns = math.max(
      1,
      ((available + gap) / (minWidth * scale + gap)).floor(),
    );
    return ui.NullStatusSwitcher(
      isEmpty: sources.isEmpty,
      isSearching: _search.trim().isNotEmpty || _filter != 'all',
      nullStatus: ui.NullStatus(
        label: groupSelected
            ? context.l10n.emptyGroup
            : context.l10n.noContentSources,
        illustration: flapp.AppIllustration.data,
        action: groupSelected
            ? null
            : ui.PopupAnchor(
                targetBuilder: (open) => FilledButton.icon(
                  onPressed: _busy ? null : open,
                  icon: const ui.GlyphIcon(flapp.AppGlyphs.addCircle, size: 18),
                  label: Text(context.l10n.newContentSource),
                ),
                popupBuilder: (_) => ui.PopupMenu(items: _newSourceItems),
              ),
      ),
      searchStatus: ui.NullStatus(
        label: context.l10n.noSearchResults,
        illustration: flapp.AppIllustration.search,
      ),
      child: GridView.builder(
        padding: padding,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisExtent: _SourceCard.height(measure, lines),
          crossAxisSpacing: gap,
          mainAxisSpacing: gap,
        ),
        itemCount: sources.length,
        itemBuilder: (context, index) {
          final source = sources[index];
          return ui.ContextMenuRegion(
            key: ValueKey(source.id),
            menuBuilder: (_) => _actions(source),
            child: _SourceCard(
              source: source,
              authorized: widget.registry
                  .authorizationFor(source.id)
                  ?.authorized,
              descriptionLines: lines,
              onPressed: () => _edit(source),
            ),
          );
        },
      ),
    );
  }
}

class _SourceCard extends StatelessWidget {
  const _SourceCard({
    required this.source,
    required this.authorized,
    required this.descriptionLines,
    required this.onPressed,
  });

  final ContentSourceDefinition source;
  final bool? authorized;
  final int descriptionLines;
  final VoidCallback onPressed;

  static const _inset = 10.0;
  static const _gap = 6.0;
  static const _chipHeight = 24.0;
  static const _detailInset = 4.0;

  bool get _compact => descriptionLines == 1;

  static double height(ui.Measure measure, int lines) =>
      2 * (_inset + _detailInset) +
      measure.cardHeaderHeight +
      2 * _gap +
      _chipHeight +
      lines * measure.textHeight(ui.AppTextStyle.caption1);

  Widget _type(BuildContext context) {
    final colors = context.colorScheme;
    final labels = context.l10n;
    final (glyph, label) = switch (source.kind) {
      ContentSourceKind.database => (
        flapp.AppGlyphs.drive,
        labels.databaseSource,
      ),
      ContentSourceKind.query => (flapp.AppGlyphs.search, labels.querySource),
    };
    final foreground = source.enabled
        ? colors.onPrimaryContainer
        : colors.onSurfaceVariant;
    final icon = ui.GlyphIcon(
      glyph,
      size: 28,
      color: source.enabled && colors.brightness == Brightness.light
          ? colors.primary
          : foreground,
    );
    return ui.Surface(
      shape: ui.AppShape.all(ui.AppCorner.listGroup - _inset),
      color: source.enabled
          ? colors.primaryContainer.withValues(alpha: .48)
          : ui.SurfaceLevel.block.colorOf(colors),
      child: SizedBox(
        width: _compact ? 52 : MediaQuery.textScalerOf(context).scale(84),
        child: _compact
            ? ui.Tooltip(
                message: label,
                child: Center(child: icon),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 6,
                children: [
                  icon,
                  Text(
                    label,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: ui.AppTextStyle.caption1
                        .of(context, emphasized: true)
                        .copyWith(color: foreground),
                  ),
                ],
              ),
      ),
    );
  }

  Widget? _status(AppLocalizations labels) {
    if (!source.enabled) return flapp.DashboardChip(label: labels.disabled2);
    if (!source.configurationComplete) {
      return flapp.DashboardChip(
        label: authorized == false
            ? labels.sourceAuthorizationRequired
            : labels.sourceConfigurationRequired,
        tone: flapp.DashboardChipTone.warn,
        dot: true,
      );
    }
    if (source.lastTestSucceeded case final passed?) {
      final chip = flapp.DashboardChip(
        label: passed ? labels.sourceTestSucceeded : labels.sourceTestFailed,
        tone: passed
            ? flapp.DashboardChipTone.ok
            : flapp.DashboardChipTone.warn,
        dot: true,
      );
      final message = source.lastTestMessage;
      return message == null ? chip : ui.Tooltip(message: message, child: chip);
    }
    if (source.kind == ContentSourceKind.database) {
      if (source.lastUpdated == null) {
        return flapp.DashboardChip(label: labels.sourceNeverUpdated);
      }
      return flapp.DashboardChip(
        label: labels.sourceUpdateComplete,
        tone: flapp.DashboardChipTone.ok,
        dot: true,
      );
    }
    if (authorized == true) {
      return flapp.DashboardChip(
        label: labels.sourceAuthorized,
        tone: flapp.DashboardChipTone.ok,
        dot: true,
      );
    }
    return null;
  }

  Widget _title(BuildContext context) {
    final updated = source.lastUpdated;
    final style = ui.AppTextStyle.headline.of(context, emphasized: true);
    final title = ui.TooltipLabel(source.name, maxLines: 1, style: style);
    if (source.kind != ContentSourceKind.database || updated == null) {
      return title;
    }
    final locale = context.l10n.localeName;
    final date = _compact ? DateFormat.yMd(locale) : DateFormat.yMMMd(locale);
    final color = context.colorScheme.onSurfaceVariant;
    return Row(
      spacing: 6,
      children: [
        Expanded(child: title),
        ui.GlyphIcon(
          flapp.AppGlyphs.clock,
          size: ui.footnoteGlyphSize,
          color: color,
        ),
        Text(
          date.format(updated.toLocal()),
          style: ui.AppTextStyle.caption1.of(context).copyWith(color: color),
        ),
      ],
    );
  }

  Widget _tags(BuildContext context) {
    final labels = context.l10n;
    final capabilities = source.capabilities
        .map(
          (capability) => switch (capability) {
            ContentCapability.lua => 'Lua',
            ContentCapability.manifestIds => labels.manifestIds,
            ContentCapability.manifestFiles => labels.manifestFiles,
            ContentCapability.manifestRequestCodes =>
              labels.manifestRequestCodes,
          },
        )
        .join(' · ');
    return Row(
      spacing: _gap,
      children: [
        ?_status(labels),
        if (capabilities.isNotEmpty)
          Flexible(
            child: ui.HoverTooltip(
              message: capabilities,
              child: flapp.DashboardChip(label: capabilities),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final description =
        source.description.isEmpty && source.kind == ContentSourceKind.database
        ? context.l10n.dynamicSubscriptionSource
        : source.description;
    return ui.Card(
      key: ValueKey('content-source-${source.id}'),
      radius: ui.AppCorner.listGroup,
      enterActionsOnRight: true,
      onPressed: onPressed,
      child: Padding(
        padding: const EdgeInsets.all(_inset),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            _type(context),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: _gap,
                children: [
                  _title(context),
                  _tags(context),
                  if (description.isNotEmpty)
                    ui.TooltipLabel(
                      description,
                      maxLines: descriptionLines,
                      style: ui.AppTextStyle.caption1
                          .of(context)
                          .copyWith(
                            color: context.colorScheme.onSurfaceVariant,
                          ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SubscriptionSourceEditor extends StatefulWidget {
  const SubscriptionSourceEditor({
    super.key,
    required this.source,
    this.settings,
  });

  final SettingsStore? settings;
  final KeyCacheSubscription source;

  @override
  State<SubscriptionSourceEditor> createState() =>
      _SubscriptionSourceEditorState();
}

class _SubscriptionSourceEditorState extends State<SubscriptionSourceEditor> {
  late final _name = TextEditingController(text: widget.source.name);
  late final _interval = TextEditingController(
    text: '${widget.source.intervalHours}',
  );
  final _controllers = <String, TextEditingController>{};
  final _invalid = <String>{};
  late String _script;
  ManifestSourceDefinition? _definition;
  late bool _enabled = widget.source.enabled;
  var _nameInvalid = false;
  var _scriptInvalid = false;
  var _intervalInvalid = false;

  @override
  void initState() {
    super.initState();
    _script = widget.source.script;
    _readParameters();
  }

  void _readParameters() {
    try {
      final definition = ManifestScriptParser.parse(_script);
      if (definition.kind != ContentSourceKind.database) {
        throw const FormatException('This source is not a database source');
      }
      _definition = definition;
      _scriptInvalid = false;
      for (final parameter in _definition!.parameters.where(
        (p) => !p.isAppId,
      )) {
        _controllers.putIfAbsent(
          parameter.key,
          () => TextEditingController(
            text: widget.source.values[parameter.key] ?? parameter.defaultValue,
          ),
        );
      }
    } on FormatException {
      _definition = null;
      _scriptInvalid = true;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _interval.dispose();
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _editScript() async {
    final value = await ui
        .sheetNavigatorOf(context)
        .push<String>(
          appui.buildAppPageRoute<String>(
            context: context,
            builder: (_) => DynamicSubscriptionScriptPage(script: _script),
          ),
        );
    if (value == null || !mounted) return;
    setState(() {
      _script = value;
      _invalid.clear();
      _readParameters();
    });
  }

  void _save() {
    final name = _name.text.trim();
    final definition = _definition;
    final scriptInvalid =
        definition == null ||
        !['update', 'query', 'download'].every(
          (entrypoint) =>
              RegExp('\\bfunction\\s+$entrypoint\\s*\\(').hasMatch(_script),
        );
    final invalidParameters = {
      for (final parameter in definition?.parameters ?? <ManifestParameter>[])
        if (!parameter.isAppId &&
            parameter.required &&
            _controllers[parameter.key]!.text.trim().isEmpty)
          parameter.key,
    };
    final interval = int.tryParse(_interval.text.trim());
    final intervalInvalid = interval == null || interval < 0 || interval > 8760;
    if (name.isEmpty ||
        definition == null ||
        scriptInvalid ||
        invalidParameters.isNotEmpty ||
        intervalInvalid) {
      setState(() {
        _nameInvalid = name.isEmpty;
        _scriptInvalid = scriptInvalid;
        _intervalInvalid = intervalInvalid;
        _invalid
          ..clear()
          ..addAll(invalidParameters);
      });
      appui.showAppError(
        context,
        scriptInvalid
            ? context.l10n.invalidSubscriptionScript
            : intervalInvalid
            ? context.l10n.invalidUpdateInterval
            : context.l10n.requiredField,
      );
      return;
    }
    Navigator.pop(
      context,
      widget.source.copyWith(
        name: name,
        script: _script.trim(),
        values: {
          for (final parameter in definition.parameters.where(
            (p) => !p.isAppId,
          ))
            parameter.key: _controllers[parameter.key]!.text.trim(),
        },
        intervalHours: interval,
        enabled: _enabled,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => flapp.FormPage(
    title: context.l10n.configureSource,
    onSave: _save,
    children: [
      ui.generateSection(
        title: context.l10n.basicInfo,
        items: [
          flapp.FormRow(
            key: const ValueKey('subscription-source-name'),
            title: context.l10n.sourceName,
            invalid: _nameInvalid,
            trailing: flapp.FormRowTextField(
              controller: _name,
              hintText: context.l10n.requiredField,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _nameInvalid = false),
            ),
          ),
          ui.DecorationListItem(
            key: const ValueKey('dynamic-subscription-script-edit'),
            leading: const ui.GlyphIcon(flapp.AppGlyphs.code, size: 20),
            title: Text(context.l10n.editScript),
            subtitle: Text(
              _definition?.name ??
                  context.l10n.dynamicSubscriptionScriptNotConfigured,
            ),
            invalid: _scriptInvalid,
            onPressed: _editScript,
            trailing: const ui.GlyphIcon(
              flapp.AppGlyphs.chevronForward,
              size: 18,
            ),
          ),
          flapp.FormRowSwitch(
            title: context.l10n.sourceEnabled,
            value: _enabled,
            onChanged: (value) => setState(() => _enabled = value),
          ),
        ],
        footer: context.l10n.dynamicSubscriptionScriptDescription,
      ),
      for (final parameter
          in _definition?.parameters.where((p) => !p.isAppId) ??
              <ManifestParameter>[])
        _SourceParameterSection(
          parameter: parameter,
          controller: _controllers[parameter.key]!,
          invalid: _invalid.contains(parameter.key),
          label: switch (parameter.key) {
            'depotKeysUrl' => context.l10n.depotKeysUrl,
            'tokenKeysUrl' => context.l10n.appTokensUrl,
            _ => parameter.label,
          },
          description: parameter.description,
          onChanged: () => setState(() => _invalid.remove(parameter.key)),
        ),
      ui.generateSection(
        items: [
          flapp.FormRow(
            title: context.l10n.sourceUpdateInterval,
            invalid: _intervalInvalid,
            trailing: flapp.FormRowTextField(
              controller: _interval,
              hintText: '24',
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _intervalInvalid = false),
            ),
          ),
          if (widget.settings case final settings?)
            ListenableBuilder(
              listenable: settings,
              builder: (context, _) => flapp.ListItem<bool>.toggle(
                title: Text(context.l10n.updateKeySubscriptionsAutomatically),
                subtitle: Text(context.l10n.subscriptionAutoUpdateScope),
                value: settings.get<bool>('autoUpdateKeyCache', false),
                onChanged: (value) async {
                  try {
                    await settings.set('autoUpdateKeyCache', value);
                  } catch (error) {
                    if (context.mounted) appui.showAppError(context, error);
                  }
                },
              ),
            ),
        ],
        footer: context.l10n.subscriptionIntervalDescription,
      ),
    ],
  );
}

class DynamicSubscriptionScriptPage extends StatefulWidget {
  const DynamicSubscriptionScriptPage({super.key, required this.script});

  final String script;

  @override
  State<DynamicSubscriptionScriptPage> createState() =>
      _DynamicSubscriptionScriptPageState();
}

class _DynamicSubscriptionScriptPageState
    extends State<DynamicSubscriptionScriptPage> {
  late final flapp.CodeEditorController _editor;
  bool _allowPop = false;

  bool get _dirty => _editor.text.trim() != widget.script.trim();

  @override
  void initState() {
    super.initState();
    _editor = flapp.CodeEditorController()
      ..text = widget.script
      ..addListener(_changed);
  }

  void _changed() {
    setState(() {});
  }

  @override
  void dispose() {
    _editor.dispose();
    super.dispose();
  }

  void _save() {
    if (_dirty) _finish(_editor.text.trim());
  }

  void _finish([String? result]) {
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context, result);
    });
  }

  Future<void> _close() async {
    if (_dirty) {
      final discard = await ui.showFloatingDialog<bool>(
        context: context,
        child: Builder(
          builder: (context) => ui.AlertDialog(
            title: context.l10n.discardUnsavedChanges,
            destructive: true,
            actions: [
              ui.TextButton(
                child: Text(context.l10n.keepEditing),
                onPressed: () => Navigator.pop(context, false),
              ),
              ui.TextButton(
                child: Text(context.l10n.discard),
                onPressed: () => Navigator.pop(context, true),
              ),
            ],
            child: Text(context.l10n.theseScriptChangesHaveNotBeenSaved),
          ),
        ),
      );
      if (discard != true || !mounted) return;
    }
    _finish();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Like FlClash's editor, keep drag-back disabled during text selection.
    canPop: _allowPop,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) _close();
    },
    child: CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): _save,
      },
      child: flapp.AppScaffold(
        title: '${context.l10n.dynamicSubscriptionSource}${_dirty ? ' *' : ''}',
        backAction: _close,
        actions: [
          flapp.DashboardIconButton(
            key: const ValueKey('dynamic-subscription-script-search'),
            glyph: flapp.AppGlyphs.search,
            tooltip: context.l10n.search,
            onPressed: _editor.search,
          ),
          ui.PopupAnchor(
            key: const ValueKey('dynamic-subscription-script-tools'),
            targetBuilder: (open) => flapp.DashboardIconButton(
              glyph: flapp.AppGlyphs.more,
              tooltip: context.l10n.more,
              onPressed: open,
            ),
            popupBuilder: (_) => ui.PopupMenu(
              items: [
                ..._editor.menuItems(context, enabled: true),
                ui.PopupMenuItem(
                  glyph: flapp.AppGlyphs.info,
                  label: context.l10n.editorDevelopmentGuide,
                  section: const ui.PopupMenuSection(),
                  onPressed: () => showEditorDevelopmentGuide(
                    context,
                    kind: EditorGuideKind.subscriptionUrl,
                  ),
                ),
              ],
            ),
          ),
        ],
        trailingAction: flapp.DashboardIconButton(
          key: const ValueKey('dynamic-subscription-script-save'),
          glyph: flapp.AppGlyphs.check,
          tooltip: context.l10n.save,
          onPressed: _dirty ? _save : null,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: flapp.CommonCodeEditor(
                key: const ValueKey('dynamic-subscription-script-editor'),
                controller: _editor,
                language: flapp.CodeEditorLanguage.javaScript,
              ),
            ),
            Padding(
              padding: ui.Scrollbar.pageContentPadding(
                context,
                top: 8,
                bottom: 12,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Text(
                  context.l10n.editorStatus(
                    _editor.line,
                    _editor.column,
                    _editor.lineCount,
                  ),
                  style: ui.AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: context.colorScheme.onSurfaceVariant),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class ScriptSourceEditor extends StatefulWidget {
  const ScriptSourceEditor({
    super.key,
    required this.service,
    required this.source,
    this.authorization,
  });
  final ManifestSourceService service;
  final ManifestSourceDefinition source;
  final ContentSourceAuthorization? authorization;
  @override
  State<ScriptSourceEditor> createState() => _ScriptSourceEditorState();
}

class _ScriptSourceEditorState extends State<ScriptSourceEditor> {
  final _controllers = <String, TextEditingController>{};
  final _invalid = <String>{};
  late ManifestSourceDefinition _source;
  late final TextEditingController _name;
  bool _nameInvalid = false;
  bool _busy = false;

  bool get _nameDirty => _name.text != _source.name;

  @override
  void initState() {
    super.initState();
    _source = widget.source;
    _name = TextEditingController(text: _source.name);
    _readParameters();
  }

  void _readParameters() {
    final values = widget.service.configFor(_source.id).values;
    for (final parameter in _source.parameters.where((p) => !p.isAppId)) {
      _controllers.putIfAbsent(
        parameter.key,
        () => TextEditingController(
          text: values[parameter.key] ?? parameter.defaultValue,
        ),
      );
    }
  }

  @override
  void dispose() {
    _name.dispose();
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _editScript() async {
    await ui
        .sheetNavigatorOf(context)
        .push(
          appui.buildAppPageRoute<void>(
            context: context,
            builder: (_) => ScriptSourceEditorPage(
              service: widget.service,
              sourceId: _source.id,
              title: _source.name,
            ),
          ),
        );
    if (!mounted) return;
    final nameDirty = _nameDirty;
    setState(() {
      _source = widget.service.sources.singleWhere(
        (source) => source.id == _source.id,
      );
      if (!nameDirty) _name.text = _source.name;
      _invalid.clear();
      _readParameters();
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    final name = _name.text.trim();
    final nameInvalid = !_source.builtIn && name.isEmpty;
    final invalid = {
      for (final parameter in _source.parameters)
        if (!parameter.isAppId &&
            parameter.required &&
            _controllers[parameter.key]!.text.trim().isEmpty)
          parameter.key,
    };
    if (nameInvalid || invalid.isNotEmpty) {
      setState(() {
        _nameInvalid = nameInvalid;
        _invalid
          ..clear()
          ..addAll(invalid);
      });
      appui.showAppError(context, context.l10n.requiredField);
      return;
    }
    setState(() {
      _busy = true;
    });
    try {
      await widget.service.saveConfig(_source.id, {
        for (final parameter in _source.parameters.where((p) => !p.isAppId))
          parameter.key: _controllers[parameter.key]!.text.trim(),
      }, name: _source.builtIn ? null : name);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _parameterLabel(ManifestParameter parameter) {
    if (!_source.builtIn) return parameter.label;
    return switch (parameter.key) {
      'fileType' => context.l10n.sourceOutputType,
      'source' => context.l10n.manifestContentSource,
      'gameName' => context.l10n.gameName,
      'depotid' => 'Depot ID',
      'manifestid' => 'Manifest ID',
      _ => parameter.label,
    };
  }

  String _parameterDescription(ManifestParameter parameter) {
    if (!_source.builtIn) return parameter.description;
    return switch (parameter.key) {
      'apiKey' ||
      'apikey' ||
      'authKey' ||
      'token' => context.l10n.sourceCredentialHint,
      'fileType' => context.l10n.sourceOutputHint,
      'source' => context.l10n.sourceProviderHint,
      'gameName' => context.l10n.sourceGameNameHint,
      'depotid' || 'manifestid' => context.l10n.sourceDepotManifestHint,
      _ => parameter.description,
    };
  }

  List<(String, String)>? _options(ManifestParameter parameter) {
    if (!_source.builtIn) return null;
    return switch (parameter.key) {
      'fileType' => [('lua', 'Lua'), ('zip', context.l10n.sourceArchiveOutput)],
      'source' when _source.id == 'luatools' => [
        for (final value in [
          'Luie',
          'Ryuu',
          'Sushi',
          'Skyflare',
          'TwentyTwo Cloud',
          'Sadie (Morrenus)',
        ])
          (value, value),
      ],
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) => flapp.FormPage(
    title: _source.name,
    onSave: _save,
    saving: _busy,
    children: [
      if (widget.authorization case final authorization?)
        ListenableBuilder(
          listenable: authorization,
          builder: (context, _) => ui.generateSection(
            items: [
              ui.DecorationListItem(
                key: const ValueKey('script-source-authorization'),
                leading: ui.GlyphIcon(
                  authorization.authorized
                      ? flapp.AppGlyphs.checkCircle
                      : flapp.AppGlyphs.key,
                ),
                title: Text(
                  authorization.authorized
                      ? context.l10n.sourceAuthorized
                      : context.l10n.sourceAuthorizationRequired,
                ),
                subtitle: authorization.expiresAt == null
                    ? null
                    : Text(
                        context.l10n.sourceAuthorizationExpiresAt(
                          DateFormat('yyyy-MM-dd HH:mm')
                              .format(authorization.expiresAt!.toLocal()),
                        ),
                      ),
                onPressed: _busy
                    ? null
                    : () => ui.showFormSheet<void>(
                        context: context,
                        builder: (_) => ContentSourceAuthorizationForm(
                          name: _source.name,
                          authorization: authorization,
                        ),
                      ),
              ),
            ],
          ),
        ),
      if (_source.homepage.isNotEmpty)
        ui.generateSection(
          items: [
            ui.DecorationListItem(
              leading: const ui.GlyphIcon(flapp.AppGlyphs.openExternal),
              title: Text(context.l10n.openSourceWebsite),
              subtitle: Text(_source.homepage),
              onPressed: () async {
                try {
                  await launchUrl(
                    Uri.parse(_source.homepage),
                    mode: LaunchMode.externalApplication,
                  );
                } catch (error) {
                  if (context.mounted) appui.showAppError(context, error);
                }
              },
            ),
          ],
        ),
      ui.generateSection(
        items: [
          if (!_source.builtIn)
            flapp.FormRow(
              key: const ValueKey('query-source-name'),
              title: context.l10n.sourceName,
              invalid: _nameInvalid,
              trailing: flapp.FormRowTextField(
                controller: _name,
                hintText: context.l10n.requiredField,
                enabled: !_busy,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() => _nameInvalid = false),
              ),
            ),
          ui.DecorationListItem(
            key: const ValueKey('query-source-script-edit'),
            leading: const ui.GlyphIcon(flapp.AppGlyphs.code),
            title: Text(context.l10n.editScript),
            subtitle: Text(_source.name),
            onPressed: _busy ? null : _editScript,
            trailing: const ui.GlyphIcon(
              flapp.AppGlyphs.chevronForward,
              size: 18,
            ),
          ),
        ],
        footer: _source.description.isEmpty ? null : _source.description,
      ),
      if (_source.parameters.any((parameter) => !parameter.isAppId))
        ui.ListHeader(title: context.l10n.basicInfo),
      for (final parameter in _source.parameters.where(
        (parameter) => !parameter.isAppId,
      ))
        _SourceParameterSection(
          parameter: parameter,
          controller: _controllers[parameter.key]!,
          invalid: _invalid.contains(parameter.key),
          enabled: !_busy,
          label: _parameterLabel(parameter),
          description: _parameterDescription(parameter),
          options: _options(parameter),
          onChanged: () => setState(() => _invalid.remove(parameter.key)),
        ),
    ],
  );
}

class _ScriptUrlImportForm extends StatefulWidget {
  const _ScriptUrlImportForm();

  @override
  State<_ScriptUrlImportForm> createState() => _ScriptUrlImportFormState();
}

class _ScriptUrlImportFormState extends State<_ScriptUrlImportForm> {
  final _url = TextEditingController();
  bool _invalid = false;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  void _save() {
    final value = _url.text.trim();
    if (value.isEmpty) {
      setState(() => _invalid = true);
      appui.showAppError(context, context.l10n.requiredField);
      return;
    }
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) => flapp.FormPage(
    title: context.l10n.importScriptFromUrl,
    saveLabel: context.l10n.import,
    onSave: _save,
    children: [
      ui.generateSection(
        items: [
          flapp.FormRow(
            title: context.l10n.url,
            invalid: _invalid,
            trailing: flapp.FormRowTextField(
              controller: _url,
              hintText: context.l10n.requiredField,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _invalid = false),
            ),
          ),
        ],
      ),
    ],
  );
}

class _SourceParameterSection extends StatelessWidget {
  const _SourceParameterSection({
    required this.parameter,
    required this.controller,
    required this.invalid,
    required this.label,
    required this.description,
    required this.onChanged,
    this.enabled = true,
    this.options,
  });

  final ManifestParameter parameter;
  final TextEditingController controller;
  final bool invalid;
  final bool enabled;
  final String label;
  final String description;
  final List<(String, String)>? options;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: ValueKey('source-parameter-${parameter.key}'),
    child: ui.generateSection(
      items: [
        if (options case final choices?)
          flapp.FormRowSelect<String>(
            title: label,
            value: controller.text,
            options: choices,
            enabled: enabled,
            onChanged: (value) {
              controller.text = value!;
              onChanged();
            },
          )
        else if (parameter.type == ManifestParameterType.boolean)
          flapp.FormRowSwitch(
            title: label,
            value:
                controller.text.toLowerCase() == 'true' ||
                controller.text == '1',
            onChanged: enabled
                ? (value) {
                    controller.text = '$value';
                    onChanged();
                  }
                : null,
          )
        else
          flapp.FormRow(
            title: label,
            invalid: invalid,
            trailing: parameter.isSecret
                ? flapp.FormRowSecretTextField(
                    controller: controller,
                    hintText: parameter.required
                        ? context.l10n.requiredField
                        : context.l10n.optional,
                    enabled: enabled,
                    keyboardType: parameter.type == ManifestParameterType.number
                        ? TextInputType.number
                        : TextInputType.text,
                    onChanged: (_) => onChanged(),
                  )
                : flapp.FormRowTextField(
                    controller: controller,
                    hintText: parameter.required
                        ? context.l10n.requiredField
                        : context.l10n.optional,
                    enabled: enabled,
                    keyboardType: parameter.type == ManifestParameterType.number
                        ? TextInputType.number
                        : TextInputType.text,
                    onChanged: (_) => onChanged(),
                  ),
          ),
      ],
      footer: description.isEmpty ? null : description,
    ),
  );
}
