import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as ui;

import '../../app/feedback.dart' as appui;
import '../../core/task_center.dart';
import '../../l10n/localization.dart';
import '../steam_protocol/steam_protocol_service.dart';
import 'lua_extraction_service.dart';

Future<String?> showExtractionSteamLogin(
  BuildContext context,
  LuaExtractionService service, {
  String? accountName,
}) async {
  final steam = service.createLoginSession();
  try {
    return await ui.showFormSheet<String>(
      context: context,
      builder: (_) => _SteamLoginSheet(steam: steam, accountName: accountName),
    );
  } finally {
    await steam.close();
    steam.dispose();
  }
}

class _SteamLoginSheet extends StatefulWidget {
  const _SteamLoginSheet({required this.steam, this.accountName});
  final SteamProtocolService steam;
  final String? accountName;
  @override
  State<_SteamLoginSheet> createState() => _SteamLoginSheetState();
}

class _SteamLoginSheetState extends State<_SteamLoginSheet> {
  late final _username = TextEditingController(text: widget.accountName);
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_busy) return;
    if (_username.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() => _error = context.l10n.luaExtractionCredentialsRequired);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.steam.loginWithCredentials(
        _username.text.trim(),
        _password.text,
        onGuard: (prompt) => mounted
            ? ui.showFormSheet<String>(
                context: context,
                builder: (_) => _SteamGuardSheet(prompt: prompt),
              )
            : Future.value(),
      );
      if (mounted) {
        _password.clear();
        Navigator.of(context).pop(widget.steam.currentAccountName);
      }
    } on TaskCancelled {
      // Dismissing Steam Guard keeps the account form available for another attempt.
    } catch (error) {
      if (mounted) setState(() => _error = appui.appErrorText(context, error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => flapp.FormPage(
    title: context.l10n.signInToSteam,
    saveLabel: context.l10n.signIn,
    saving: _busy,
    canSave: !_busy,
    error: _error,
    onSave: _login,
    children: [
      ui.generateSection(
        footer: context.l10n.luaExtractionAccountHint,
        items: [
          flapp.FormRow(
            title: context.l10n.accountName,
            trailing: flapp.FormRowTextField(
              controller: _username,
              enabled: !_busy,
              autofocus: true,
              onFieldSubmitted: (_) => _login(),
            ),
          ),
          flapp.FormRow(
            title: context.l10n.password,
            trailing: flapp.FormRowSecretTextField(
              controller: _password,
              enabled: !_busy,
              onFieldSubmitted: (_) => _login(),
            ),
          ),
        ],
      ),
    ],
  );
}

class _SteamGuardSheet extends StatefulWidget {
  const _SteamGuardSheet({required this.prompt});
  final SteamGuardPrompt prompt;
  @override
  State<_SteamGuardSheet> createState() => _SteamGuardSheetState();
}

class _SteamGuardSheetState extends State<_SteamGuardSheet> {
  final _code = TextEditingController();
  String? _error;
  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _confirm() {
    final code = _code.text.trim();
    if (widget.prompt.needsCode && code.isEmpty) {
      setState(() => _error = context.l10n.sourceEnterVerificationCode);
      return;
    }
    Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) => flapp.FormPage(
    title: context.l10n.steamGuardVerification,
    saveLabel: context.l10n.confirm,
    onSave: _confirm,
    error: _error,
    children: [
      ui.generateSection(
        footer: switch (widget.prompt.type) {
          2 => context.l10n.enterTheCodeFromYourEmail,
          3 => context.l10n.enterYourSteamMobileAuthenticatorCode,
          _ => context.l10n.approveThisSignInInTheSteamMobileAppThenContinue,
        },
        items: [
          if (widget.prompt.needsCode)
            flapp.FormRow(
              title: context.l10n.code,
              trailing: flapp.FormRowTextField(
                controller: _code,
                autofocus: true,
                onFieldSubmitted: (_) => _confirm(),
              ),
            )
          else
            ui.DecorationListItem(
              title: Text(
                context.l10n.approveThisSignInInTheSteamMobileAppThenContinue,
              ),
            ),
        ],
      ),
    ],
  );
}
