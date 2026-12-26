/// The ExpTech account: signing in, who is signed in, and signing out.
library;

import 'dart:async';

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/account/account.dart';
import 'package:dpip/core/account/account_controller.dart';
import 'package:dpip/core/network/api_paths.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/open_external_link.dart';
import 'package:dpip/shared/widgets/loading_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  @override
  void initState() {
    super.initState();
    // The token may have been deleted on the web since the last visit.
    unawaited(context.read<AccountController>().refresh());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = context.watch<AccountController>();
    final account = controller.account;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.accountTitle)),
      body: !controller.isLoaded
          ? const LoadingView()
          : ListView(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                if (controller.failure case final failure?) ...[
                  _FailureCard(failure: failure),
                  const SizedBox(height: AppSpacing.lg),
                ],
                if (account == null)
                  _SignedOut(controller: controller)
                else
                  _SignedIn(controller: controller, account: account),
              ],
            ),
    );
  }
}

/// Opens [path] of the account website.
Future<void> _openWeb(BuildContext context, String path) =>
    openExternalLink(context, '${ApiPaths.accountOrigin}$path');

class _SignedOut extends StatelessWidget {
  const _SignedOut({required this.controller});

  final AccountController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(
          Icons.account_circle_outlined,
          size: 64,
          color: theme.colorScheme.primary,
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          l10n.accountOptional,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: AppSpacing.xl),
        FilledButton(
          onPressed: controller.isBusy ? null : controller.signIn,
          child: Text(
            controller.isBusy ? l10n.accountSigningIn : l10n.accountSignIn,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(l10n.accountSignInHint, textAlign: TextAlign.center, style: muted),
      ],
    );
  }
}

class _SignedIn extends StatelessWidget {
  const _SignedIn({required this.controller, required this.account});

  final AccountController controller;
  final Account account;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: colors.surfaceContainer,
          borderRadius: AppRadius.large,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.account_circle_outlined),
                title: Text(account.label),
                subtitle: Text(l10n.accountUserId(account.id)),
              ),
              ListTile(
                leading: const Icon(Icons.manage_accounts_outlined),
                title: Text(l10n.accountManage),
                subtitle: Text(Uri.parse(ApiPaths.accountOrigin).host),
                trailing: const Icon(Icons.open_in_new_outlined),
                onTap: () => _openWeb(context, ApiPaths.accountConsole),
              ),
              ListTile(
                leading: const Icon(Icons.person_remove_outlined),
                title: Text(l10n.accountDelete),
                subtitle: Text(l10n.accountDeleteHint),
                trailing: const Icon(Icons.open_in_new_outlined),
                onTap: () => _openWeb(context, ApiPaths.accountDeletion),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        OutlinedButton(
          onPressed: controller.isBusy ? null : () => _signOut(context),
          child: Text(l10n.accountSignOut),
        ),
      ],
    );
  }

  Future<void> _signOut(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.accountSignOutTitle),
        content: Text(l10n.accountSignOutBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(l10n.accountSignOut),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (await controller.signOut()) return;
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.accountSignOutNotRevoked)),
    );
  }
}

class _FailureCard extends StatelessWidget {
  const _FailureCard({required this.failure});

  final AccountFailure failure;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Material(
        color: colors.errorContainer,
        borderRadius: AppRadius.medium,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                switch (failure) {
                  AccountFailure.network => l10n.accountErrorNetwork,
                  AccountFailure.server => l10n.accountErrorServer,
                  AccountFailure.rejected => l10n.accountErrorRejected,
                  AccountFailure.tooManyTokens =>
                    l10n.accountErrorTooManyTokens,
                  AccountFailure.noBrowser => l10n.accountErrorNoBrowser,
                  AccountFailure.storage => l10n.accountErrorStorage,
                  AccountFailure.expired => l10n.accountErrorExpired,
                },
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: colors.onErrorContainer),
              ),
              if (failure == AccountFailure.tooManyTokens)
                TextButton(
                  // The theme's own colour is unreadable on the error card.
                  style: TextButton.styleFrom(
                    foregroundColor: colors.onErrorContainer,
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: () => _openWeb(context, ApiPaths.accountConsole),
                  child: Text(
                    l10n.accountManage,
                    style: TextStyle(
                      decoration: TextDecoration.underline,
                      decorationColor: colors.onErrorContainer,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
