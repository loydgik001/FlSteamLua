// FlClash-styled application license browser.
// SPDX-License-Identifier: GPL-3.0-only
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../l10n/localization.dart';
import 'license_catalog.dart';
import 'routes.dart';

const _largeNoticeThreshold = 32 * 1024;
final _noticeBreak = RegExp(r'\r?\n[ \t]*\r?\n');

class AppLicensePage extends StatefulWidget {
  const AppLicensePage({super.key});

  @override
  State<AppLicensePage> createState() => _AppLicensePageState();
}

class _AppLicensePageState extends State<AppLicensePage> {
  late final Future<List<LicensePackage>> _packages = _loadPackages();
  late final flapp.AppBarSearchState _searchState;
  final _scrollController = ScrollController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _searchState = flapp.AppBarSearchState(
      onSearch: (value) => setState(() => _query = value),
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<List<LicensePackage>> _loadPackages() async =>
      groupLicenseEntries(await LicenseRegistry.licenses.toList());

  String _label(BuildContext context, LicensePackage package) =>
      package.name.isEmpty ? context.l10n.other : package.name;

  void _openPackage(BuildContext context, LicensePackage package) {
    Navigator.of(context).push(
      buildAppPageRoute<void>(
        context: context,
        builder: (_) => _LicensePackagePage(package: package),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => flapp.AppScaffold(
    title: context.l10n.openSourceLicenses,
    searchState: _searchState,
    searchHint: context.l10n.searchLicenseComponents,
    body: FutureBuilder<List<LicensePackage>>(
      future: _packages,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return NullStatus(
            label: context.l10n.failed,
            description: '${snapshot.error}',
            illustration: flapp.AppIllustration.data,
          );
        }
        final packages = snapshot.data ?? const <LicensePackage>[];
        final query = _query.trim().toLowerCase();
        final visible = query.isEmpty
            ? packages
            : packages
                  .where((package) {
                    final label = _label(context, package).toLowerCase();
                    return label.contains(query);
                  })
                  .toList(growable: false);
        return NullStatusSwitcher(
          isLoading: snapshot.connectionState != ConnectionState.done,
          isEmpty: snapshot.hasData && visible.isEmpty,
          isSearching: query.isNotEmpty,
          nullStatus: NullStatus(
            label: context.l10n.noLicenseComponents,
            illustration: flapp.AppIllustration.data,
          ),
          searchStatus: NullStatus(
            label: context.l10n.noSearchResults,
            illustration: flapp.AppIllustration.search,
          ),
          child: Scrollbar(
            controller: _scrollController,
            child: CustomScrollView(
              controller: _scrollController,
              slivers: [
                SliverPadding(
                  padding: Scrollbar.pageContentPadding(
                    context,
                    horizontal: context.listInsets.margin,
                    top: context.contentTopPadding,
                    bottom: 24 + context.bottomInset,
                  ),
                  sliver: generateSliverSection<LicensePackage>(
                    items: visible,
                    atTop: true,
                    itemBuilder: (package) {
                      final label = _label(context, package);
                      return DecorationListItem(
                        key: ValueKey('license-package:$label'),
                        leading: const GlyphIcon(
                          flapp.AppGlyphs.resources,
                          size: 20,
                        ),
                        title: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          context.l10n.licenseNoticeCount(
                            package.notices.length,
                          ),
                        ),
                        trailing: GlyphIcon(
                          flapp.AppGlyphs.chevronForward,
                          size: 18,
                          color: context.colorScheme.onSurfaceVariant,
                        ),
                        onPressed: () => _openPackage(context, package),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _LicensePackagePage extends StatefulWidget {
  const _LicensePackagePage({required this.package});

  final LicensePackage package;

  @override
  State<_LicensePackagePage> createState() => _LicensePackagePageState();
}

class _LicensePackagePageState extends State<_LicensePackagePage> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final package = widget.package;
    final title = package.name.isEmpty ? context.l10n.other : package.name;
    final notices = package.notices;
    final padding = Scrollbar.pageContentPadding(
      context,
      horizontal: context.listInsets.margin,
      top: context.contentTopPadding,
      bottom: 24 + context.bottomInset,
    );
    final single = notices.length == 1;
    final largeSingle = single && _isLargeNotice(notices.single);
    final content = single
        ? (largeSingle
              ? _LargeNoticeBody(
                  text: notices.single.text,
                  controller: _scrollController,
                )
              : ListView(
                  controller: _scrollController,
                  padding: padding,
                  children: [_noticeCard(context, notices.single.text)],
                ))
        : ListView.separated(
            controller: _scrollController,
            padding: padding,
            itemCount: notices.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final notice = notices[index];
              if (_isLargeNotice(notice)) {
                return DecorationListItem(
                  key: ValueKey('license-large-notice-$index'),
                  leading: const GlyphIcon(flapp.AppGlyphs.resources, size: 20),
                  title: Text(
                    notice.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: GlyphIcon(
                    flapp.AppGlyphs.chevronForward,
                    size: 18,
                    color: context.colorScheme.onSurfaceVariant,
                  ),
                  onPressed: () => Navigator.of(context).push(
                    buildAppPageRoute<void>(
                      context: context,
                      builder: (_) =>
                          _LargeNoticePage(title: title, notice: notice),
                    ),
                  ),
                );
              }
              return flapp.CollapsibleSection(
                key: ValueKey('license-notice-$index'),
                label: notice.title,
                initiallyExpanded: false,
                showCount: false,
                headerStyle: AppTextStyle.subheadline.of(
                  context,
                  emphasized: true,
                ),
                itemCount: 1,
                itemBuilder: (context, _) => _noticeCard(context, notice.text),
              );
            },
          );
    return flapp.AppScaffold(
      title: title,
      titleWidget: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.pageTitle.of(context),
          ),
          Text(
            context.l10n.licenseNoticeCount(notices.length),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.caption1
                .of(context)
                .copyWith(color: context.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
      body: largeSingle
          ? content
          : Scrollbar(controller: _scrollController, child: content),
    );
  }

  Widget _noticeCard(BuildContext context, String text) => Card(
    inert: true,
    padding: const EdgeInsets.all(16),
    child: SelectableText(
      _formatNotice(text),
      style: AppTextStyle.footnote.of(context),
    ),
  );
}

class _LargeNoticePage extends StatefulWidget {
  const _LargeNoticePage({required this.title, required this.notice});

  final String title;
  final LicenseNotice notice;

  @override
  State<_LargeNoticePage> createState() => _LargeNoticePageState();
}

class _LargeNoticePageState extends State<_LargeNoticePage> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => flapp.AppScaffold(
    title: widget.title,
    body: _LargeNoticeBody(
      text: widget.notice.text,
      controller: _scrollController,
    ),
  );
}

class _LargeNoticeBody extends StatefulWidget {
  const _LargeNoticeBody({required this.text, required this.controller});

  final String text;
  final ScrollController controller;

  @override
  State<_LargeNoticeBody> createState() => _LargeNoticeBodyState();
}

class _LargeNoticeBodyState extends State<_LargeNoticeBody> {
  late List<String> _paragraphs = _splitParagraphs(widget.text);

  @override
  void didUpdateWidget(covariant _LargeNoticeBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _paragraphs = _splitParagraphs(widget.text);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: Scrollbar.pageContentPadding(
      context,
      horizontal: context.listInsets.margin,
      top: context.contentTopPadding,
      bottom: 24 + context.bottomInset,
    ),
    child: Card(
      padding: EdgeInsets.zero,
      child: SelectionArea(
        child: Scrollbar(
          controller: widget.controller,
          child: ListView.builder(
            controller: widget.controller,
            padding: const EdgeInsets.all(16),
            itemCount: _paragraphs.length,
            itemBuilder: (context, index) => Padding(
              padding: EdgeInsets.only(
                bottom: index + 1 < _paragraphs.length ? 12 : 0,
              ),
              child: Text(
                _formatNotice(_paragraphs[index]),
                style: AppTextStyle.footnote.of(context),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

bool _isLargeNotice(LicenseNotice notice) =>
    notice.text.length >= _largeNoticeThreshold;

List<String> _splitParagraphs(String text) => [
  for (final paragraph in text.split(_noticeBreak))
    if (paragraph.trim().isNotEmpty) paragraph,
];

String _formatNotice(String text) => LicenseEntryWithLineBreaks(
  const [],
  text,
).paragraphs.map((paragraph) => paragraph.text).join('\n\n');
