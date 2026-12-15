import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/task_center.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import 'content_source_authorization.dart';

class ContentSourceAuthorizationForm extends StatefulWidget {
  const ContentSourceAuthorizationForm({
    super.key,
    required this.name,
    required this.authorization,
  });

  final String name;
  final ContentSourceAuthorization authorization;

  @override
  State<ContentSourceAuthorizationForm> createState() =>
      _ContentSourceAuthorizationFormState();
}

class _ContentSourceAuthorizationFormState
    extends State<ContentSourceAuthorizationForm> {
  final _code = TextEditingController();
  ContentSourceVerification? _verification;
  Completer<void>? _browserAuthorization;
  bool _loading = true;
  bool _authorizing = false;

  @override
  void initState() {
    super.initState();
    widget.authorization.addListener(_changed);
    _load();
  }

  @override
  void dispose() {
    _cancelBrowserAuthorization();
    widget.authorization.removeListener(_changed);
    _code.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final verification = await widget.authorization.fetchVerification();
      if (mounted) setState(() => _verification = verification);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _authorize() async {
    final verification = _verification;
    if (verification != null && verification.browser != null) {
      await _authorizeInBrowser(verification);
      return;
    }
    if (_code.text.trim().isEmpty) {
      appui.showAppFeedback(context, switch (verification?.inputType) {
        'apiKey' => context.l10n.sourceApiKeyHint,
        'cookie' => context.l10n.sourceCookieHint,
        _ => context.l10n.sourceEnterVerificationCode,
      });
      return;
    }
    setState(() => _authorizing = true);
    try {
      await widget.authorization.authorize(_code.text);
      if (!mounted) return;
      _code.clear();
      appui.showAppSuccess(context, context.l10n.sourceAuthorizationSucceeded);
      Navigator.pop(context);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _authorizing = false);
    }
  }

  Future<void> _authorizeInBrowser(
    ContentSourceVerification verification,
  ) async {
    final cancellation = Completer<void>();
    _browserAuthorization = cancellation;
    setState(() => _authorizing = true);
    try {
      await widget.authorization.authorizeInBrowser(
        verification,
        openBrowser: (uri) =>
            launchUrl(uri, mode: LaunchMode.externalApplication),
        cancelled: cancellation.future,
      );
      if (!mounted || cancellation.isCompleted) return;
      appui.showAppSuccess(context, context.l10n.sourceAuthorizationSucceeded);
      Navigator.pop(context);
    } on TaskCancelled {
      // Closing browser authorization leaves the source unchanged.
    } on ContentSourceBrowserAuthException catch (error) {
      if (mounted && !cancellation.isCompleted) {
        final texts = context.l10n;
        final message = switch (error.failure) {
          ContentSourceBrowserAuthFailure.portUnavailable =>
            texts.sourceBrowserPortUnavailable(error.port!),
          ContentSourceBrowserAuthFailure.openFailed =>
            texts.sourceBrowserOpenFailed,
          ContentSourceBrowserAuthFailure.timedOut =>
            texts.sourceBrowserAuthorizationTimedOut,
        };
        appui.showAppFeedback(
          context,
          message,
          level: flapp.MessageLevel.error,
        );
      }
    } catch (error) {
      if (mounted && !cancellation.isCompleted) {
        appui.showAppError(context, error);
      }
    } finally {
      _browserAuthorization = null;
      if (mounted) setState(() => _authorizing = false);
    }
  }

  void _cancelBrowserAuthorization() {
    final cancellation = _browserAuthorization;
    if (cancellation != null && !cancellation.isCompleted) {
      cancellation.complete();
    }
  }

  void _closeBrowserAuthorization() {
    _cancelBrowserAuthorization();
    Navigator.pop(context);
  }

  Future<void> _open(Uri uri) async {
    final failure = context.l10n.operationFailed;
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw StateError(failure);
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  Future<void> _signOut() async {
    try {
      await widget.authorization.signOut();
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.l10n;
    final authorized = widget.authorization.authorized;
    final expiresAt = widget.authorization.expiresAt;
    final verification = _verification;
    final browser = verification?.browser != null;
    final apiKey = verification?.inputType == 'apiKey';
    final cookie = verification?.inputType == 'cookie';
    final secret = apiKey || cookie;
    final busy = _authorizing || _loading;
    final form = flapp.FormPage(
      title: widget.name,
      saveLabel: browser ? texts.sourceBrowserAuthorize : texts.authorize,
      onSave: _authorize,
      onCancel: browser ? _closeBrowserAuthorization : null,
      saving: _authorizing,
      canSave:
          !busy &&
          verification != null &&
          (browser || _code.text.trim().isNotEmpty),
      actions: [
        flapp.FormPageAction(
          glyph: flapp.AppGlyphs.refresh,
          tooltip: browser || secret
              ? texts.refresh
              : texts.sourceRefreshVerification,
          onPressed: busy ? null : _load,
        ),
      ],
      children: [
        ui.generateSection(
          items: [
            ui.DecorationListItem(
              key: const ValueKey('source-auth-state'),
              leading: ui.GlyphIcon(
                authorized ? flapp.AppGlyphs.checkCircle : flapp.AppGlyphs.key,
              ),
              title: Text(
                authorized
                    ? texts.sourceAuthorized
                    : texts.sourceAuthorizationRequired,
              ),
              subtitle: expiresAt == null
                  ? null
                  : Text(
                      texts.sourceAuthorizationExpiresAt(
                        DateFormat('yyyy-MM-dd HH:mm')
                            .format(expiresAt.toLocal()),
                      ),
                    ),
              trailing: authorized
                  ? ui.TonalButton(
                      onPressed: busy ? null : _signOut,
                      label: texts.signOut,
                    )
                  : null,
            ),
          ],
        ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: ui.ActivityIndicator()),
          )
        else if (verification != null && browser) ...[
          ui.ListFooter(
            text: verification.description.isEmpty
                ? texts.sourceBrowserAuthorizationHint
                : verification.description,
          ),
          if (_authorizing)
            ui.generateSection(
              items: [
                ui.DecorationListItem(
                  key: const ValueKey('source-browser-authorization-waiting'),
                  leading: const ui.GlyphIcon(flapp.AppGlyphs.openExternal),
                  title: Text(texts.sourceBrowserAuthorizationWaiting),
                ),
              ],
            ),
        ] else if (verification != null) ...[
          if (!secret)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: flapp.QrCodeView(
                  key: const ValueKey('source-verification-qr'),
                  data: verification.link.toString(),
                  size: 208,
                ),
              ),
            ),
          ui.ListFooter(
            text: verification.description.isEmpty
                ? cookie
                      ? texts.sourceCookieHint
                      : apiKey
                      ? texts.sourceApiKeyHint
                      : texts.sourceVerificationHint
                : verification.description,
          ),
          ui.generateSection(
            items: [
              ui.DecorationListItem(
                leading: const ui.GlyphIcon(flapp.AppGlyphs.openExternal),
                title: Text(
                  secret
                      ? texts.sourceOpenAuthorizationWebsite
                      : texts.sourceOpenVerification,
                ),
                onPressed: busy ? null : () => _open(verification.link),
              ),
            ],
          ),
          ui.generateSection(
            items: [
              flapp.FormRow(
                title: cookie
                    ? texts.sourceCookieLabel
                    : apiKey
                    ? texts.sourceApiKey
                    : texts.sourceVerificationCode,
                trailing: secret
                    ? flapp.FormRowSecretTextField(
                        key: ValueKey(
                          cookie
                              ? 'source-authorization-cookie'
                              : 'source-authorization-api-key',
                        ),
                        controller: _code,
                        hintText: cookie
                            ? texts.sourceCookieHint
                            : texts.sourceApiKeyHint,
                        enabled: !busy,
                        onChanged: (_) => setState(() {}),
                        onFieldSubmitted: (_) {
                          if (!busy) _authorize();
                        },
                      )
                    : flapp.FormRowTextField(
                        key: const ValueKey('source-verification-code'),
                        controller: _code,
                        hintText: texts.sourceVerificationCodeHint,
                        enabled: !busy,
                        autocorrect: false,
                        enableSuggestions: false,
                        onChanged: (_) => setState(() {}),
                        onFieldSubmitted: (_) {
                          if (!busy) _authorize();
                        },
                      ),
              ),
            ],
          ),
        ] else
          ui.NullStatus(
            label: texts.sourceVerificationUnavailable,
            scrollable: false,
            action: ui.TonalButton(onPressed: _load, label: texts.retry),
            illustration: flapp.AppIllustration.data,
          ),
      ],
    );
    return browser
        ? ui.PopGuard(
            onPop: (_) {
              _cancelBrowserAuthorization();
              return true;
            },
            child: form,
          )
        : form;
  }
}
