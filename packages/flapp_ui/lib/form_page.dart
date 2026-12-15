// From FlClash 7fd417fb9a9a277c6a9339a8ac87f907df7c25f7.
// Grouped form composition for Prism UI. SPDX-License-Identifier: GPL-3.0-only
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'form_row.dart';
import 'icons.dart';
import 'l10n.dart';

class FormPageAction {
  const FormPageAction({
    required this.glyph,
    required this.tooltip,
    required this.onPressed,
  });

  final Glyph glyph;
  final String tooltip;
  final VoidCallback? onPressed;
}

/// Grouped form content with cancel and save actions at the foot of its route.
class FormPage extends StatelessWidget {
  const FormPage({
    super.key,
    required this.title,
    required this.onSave,
    required this.children,
    this.saveLabel,
    this.actions = const [],
    this.error,
    this.saving = false,
    this.canSave = true,
    this.onCancel,
    this.onBack,
    this.showActions = true,
    this.sectioned = true,
  });

  final String title;
  final VoidCallback onSave;
  final List<FormPageAction> actions;
  final String? error;
  final bool saving;
  final bool canSave;
  final VoidCallback? onCancel;
  final VoidCallback? onBack;
  final bool showActions;

  /// The first content section supplies its own leading gap.
  final bool sectioned;
  final String? saveLabel;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final compact = ScaffoldSurface.of(context).isCompact;
    final footer = showActions
        ? _FormActions(
            onSave: onSave,
            saving: saving,
            canSave: canSave,
            saveLabel: saveLabel,
            onCancel: onCancel,
          )
        : null;
    return PrismScaffold(
      bar: ScaffoldBar(
        isCompact: compact,
        listenable: const AlwaysStoppedAnimation(false),
        loading: AlwaysStoppedAnimation(saving),
        builder: (context) => TonalButtonTheme(
          child: AppBar(
            centerTitle: compact,
            title: Text(title),
            leading: onBack == null
                ? null
                : Center(
                    child: IconButton(
                      tooltip: UiLocalizations.of(context).back,
                      onPressed: onBack,
                      icon: const GlyphIcon(AppGlyphs.chevronBack),
                    ),
                  ),
            actions: [
              for (final action in actions)
                IconButton(
                  tooltip: action.tooltip,
                  onPressed: action.onPressed,
                  icon: GlyphIcon(action.glyph),
                ),
            ],
          ),
        ),
      ),
      footActions: compact ? footer : null,
      foot: compact ? null : footer,
      footInset: showActions && !compact ? 76 : 0,
      body: Builder(
        builder: (context) => ListView(
          shrinkWrap: true,
          padding: Scrollbar.pageContentPadding(
            context,
            horizontal: context.listInsets.margin,
            top: sectioned && error == null
                ? context.sectionsTopPadding
                : context.contentTopPadding,
            bottom: 20 + context.bottomInset,
          ),
          children: [
            _FormErrorBanner(message: error),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// A form whose cancel and save actions sit in the side sheet's toolbar.
class FormSideSheet extends StatelessWidget {
  const FormSideSheet({
    super.key,
    required this.title,
    required this.onSave,
    required this.children,
    this.saveLabel,
    this.saving = false,
    this.canSave = true,
    this.onCancel,
  });

  final String title;
  final VoidCallback onSave;
  final List<Widget> children;
  final String? saveLabel;
  final bool saving;
  final bool canSave;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) => PrismScaffold(
    bar: ScaffoldBar(
      isCompact: ScaffoldSurface.of(context).isCompact,
      listenable: const AlwaysStoppedAnimation(false),
      loading: AlwaysStoppedAnimation(saving),
      builder: (context) => TonalButtonTheme(
        child: AppBar(
          title: Text(title),
          leading: IconButton(
            key: const ValueKey('form-side-sheet-cancel'),
            tooltip: UiLocalizations.of(context).cancel,
            onPressed: saving && onCancel == null
                ? null
                : onCancel ?? () => Navigator.of(context).pop(),
            icon: const GlyphIcon(AppGlyphs.close),
          ),
          actions: [
            IconButton(
              key: const ValueKey('form-side-sheet-save'),
              tooltip: saveLabel ?? FlappLocalizations.of(context).save,
              onPressed: saving || !canSave ? null : onSave,
              icon: saving
                  ? const ActivityIndicator(size: 20)
                  : const GlyphIcon(AppGlyphs.check),
            ),
          ],
        ),
      ),
    ),
    body: Builder(
      builder: (context) => ListView(
        padding: Scrollbar.pageContentPadding(
          context,
          horizontal: context.listInsets.margin,
          top: context.contentTopPadding,
          bottom: 20 + context.bottomInset,
        ),
        children: children,
      ),
    ),
  );
}

class _FormActions extends StatelessWidget {
  const _FormActions({
    required this.onSave,
    required this.saving,
    required this.canSave,
    required this.saveLabel,
    required this.onCancel,
  });

  final VoidCallback onSave;
  final bool saving;
  final bool canSave;
  final String? saveLabel;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
    child: AlertActions(
      actions: [
        TextButton(
          onPressed: saving && onCancel == null
              ? null
              : onCancel ?? () => Navigator.of(context).pop(),
          child: Text(UiLocalizations.of(context).cancel),
        ),
        TextButton(
          onPressed: saving || !canSave ? null : onSave,
          child: saving
              ? const ActivityIndicator(size: 18)
              : Text(saveLabel ?? FlappLocalizations.of(context).save),
        ),
      ],
    ),
  );
}

class _FormErrorBanner extends StatelessWidget {
  const _FormErrorBanner({required this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final message = this.message;
    return AnimatedSize(
      duration: context.motionDuration(midDuration),
      alignment: Alignment.topCenter,
      child: message == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                isError: true,
                inert: true,
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 10,
                  children: [
                    const GlyphIcon(AppGlyphs.error, size: 20),
                    Expanded(child: Text(message)),
                  ],
                ),
              ),
            ),
    );
  }
}

class FormRowSwitch extends StatelessWidget {
  const FormRowSwitch({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => FormRow(
    title: title,
    onPressed: onChanged == null ? null : () => onChanged!(!value),
    trailing: Switch(value: value, onChanged: onChanged),
  );
}
