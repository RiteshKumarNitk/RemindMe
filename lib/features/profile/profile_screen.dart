import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/localization/generated/app_localizations.dart';
import '../../services/auth_service.dart';
import '../../services/settings_controller.dart';
import '../settings/family_sync_screen.dart';
import '../settings/settings_screen.dart';
import '../widgets/ui.dart';

/// Profile screen: shows user info, allows editing name/age, and logout.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late TextEditingController _nameController;
  late TextEditingController _ageController;
  bool _editing = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsController>();
    _nameController = TextEditingController(text: settings.userName);
    _ageController = TextEditingController(
      text: settings.settings.userAge?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final settings = context.watch<SettingsController>();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            PageHeader(title: l10n.profileTitle),
            const SizedBox(height: 18),
            _ProfileHero(
              name: auth.isSignedIn
                  ? (auth.displayName.isNotEmpty
                        ? auth.displayName
                        : l10n.profileNoName)
                  : (settings.userName.isNotEmpty
                        ? settings.userName
                        : l10n.profileGuestUser),
              subtitle: auth.isSignedIn && auth.email.isNotEmpty
                  ? auth.email
                  : (settings.settings.userAge != null
                        ? '${l10n.profileAge}: ${settings.settings.userAge}'
                        : null),
              photoUrl: auth.photoUrl,
              statusLabel: auth.isSignedIn
                  ? l10n.profileSignedIn
                  : l10n.profileOfflineMode,
              signedIn: auth.isSignedIn,
              onEdit: _editing ? null : () => setState(() => _editing = true),
              editTooltip: l10n.profileEditInfo,
            ),
            const SizedBox(height: 8),

            // Personal info section
            _SectionHeader(l10n.profilePersonalInfo),
            const SizedBox(height: 8),

            // Name field
            if (_editing) ...[
              TextField(
                controller: _nameController,
                style: theme.textTheme.titleMedium,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: l10n.obName,
                  hintText: l10n.obNameHint,
                  prefixIcon: const Icon(Icons.person_rounded),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),

              // Age field
              TextField(
                controller: _ageController,
                style: theme.textTheme.titleMedium,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: l10n.profileAge,
                  hintText: l10n.profileAgeHint,
                  prefixIcon: const Icon(Icons.cake_rounded),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),

              // Save / Cancel buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        setState(() {
                          _editing = false;
                          _nameController.text = settings.userName;
                          _ageController.text =
                              settings.settings.userAge?.toString() ?? '';
                        });
                      },
                      child: Text(l10n.btnCancel),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _saving ? null : _saveProfile,
                      child: _saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(l10n.btnSave),
                    ),
                  ),
                ],
              ),
            ] else ...[
              // Display mode — only render fields we actually have.
              Builder(
                builder: (context) {
                  final rows = <Widget>[];
                  void add(IconData icon, String label, String? value) {
                    if (value == null || value.trim().isEmpty) return;
                    rows.add(
                      SettingsRow(icon: icon, title: value, subtitle: label),
                    );
                  }

                  final name = settings.userName.isNotEmpty
                      ? settings.userName
                      : (auth.displayName.isNotEmpty ? auth.displayName : null);
                  add(Icons.person_rounded, l10n.obName, name);
                  add(
                    Icons.cake_rounded,
                    l10n.profileAge,
                    settings.settings.userAge?.toString(),
                  );
                  if (auth.isSignedIn) {
                    add(Icons.email_rounded, l10n.profileEmail, auth.email);
                  }

                  if (rows.isEmpty) {
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: theme.colorScheme.outlineVariant,
                        ),
                      ),
                      child: Text(
                        l10n.profileNoInfoYet,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    );
                  }
                  return GroupCard(children: rows);
                },
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => setState(() => _editing = true),
                  icon: const Icon(Icons.edit_rounded),
                  label: Text(l10n.profileEditInfo),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),

            // Account section
            _SectionHeader(l10n.profileAccount),
            const SizedBox(height: 8),

            if (auth.isSignedIn) ...[
              // Sign out button
              AppCard(
                padding: EdgeInsets.zero,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  minTileHeight: 60,
                  leading: Icon(
                    Icons.logout_rounded,
                    size: 28,
                    color: theme.colorScheme.error,
                  ),
                  title: Text(
                    l10n.profileSignOut,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                  subtitle: Text(l10n.profileSignOutDesc),
                  onTap: () => _confirmSignOut(context, auth, l10n),
                ),
              ),
            ] else ...[
              // Sign in prompt
              AppCard(
                child: Padding(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      Icon(
                        Icons.cloud_off_rounded,
                        size: 40,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        l10n.profileSignInPrompt,
                        style: theme.textTheme.bodyLarge,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      if (auth.firebaseAvailable)
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              final user = await auth.signInWithGoogle();
                              if (user != null && mounted) {
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(l10n.profileWelcomeBack),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(
                              Icons.g_mobiledata_rounded,
                              size: 28,
                            ),
                            label: Text(l10n.syncGoogleSignIn),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],

            // Firebase diagnostics — debug builds only, never in production.
            if (kDebugMode && !auth.isSignedIn) ...[
              const SizedBox(height: 16),
              _DiagnosticCard(auth: auth),
            ],
            const SizedBox(height: 24),

            // Settings & family
            _SectionHeader(l10n.setTitle),
            GroupCard(
              children: [
                SettingsRow(
                  icon: Icons.tune_rounded,
                  title: l10n.setTitle,
                  subtitle:
                      '${l10n.setLanguage} · ${l10n.setNotificationSound} · '
                      '${l10n.setDarkMode}',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SettingsScreen(),
                    ),
                  ),
                ),
                SettingsRow(
                  icon: Icons.family_restroom_rounded,
                  iconColor: theme.colorScheme.tertiary,
                  title: l10n.familySync,
                  subtitle: l10n.familySyncDesc,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const FamilySyncScreen(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // App info
            _SectionHeader(l10n.setAbout),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset(
                          'assets/dosewise_logo.png',
                          width: 44,
                          height: 44,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${l10n.appTitle} · v1.0.0',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.aboutBody,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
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

  Future<void> _saveProfile() async {
    final settings = context.read<SettingsController>();
    final auth = context.read<AuthService>();
    setState(() => _saving = true);

    final name = _nameController.text.trim();
    if (name.isNotEmpty) {
      await settings.setUserName(name);
      // Also update Firebase display name if signed in
      if (auth.isSignedIn) {
        await auth.updateDisplayName(name);
      }
    }

    final ageText = _ageController.text.trim();
    final age = int.tryParse(ageText);
    await settings.setUserAge(age);

    if (mounted) {
      setState(() {
        _saving = false;
        _editing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).profileSaved)),
      );
    }
  }

  void _confirmSignOut(
    BuildContext context,
    AuthService auth,
    AppLocalizations l10n,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.profileSignOut),
        content: Text(l10n.profileSignOutConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.btnCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.profileSignOut),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await auth.signOut();
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.profileSignedOut)));
      }
    }
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      SectionHeader(text, padding: const EdgeInsets.fromLTRB(4, 18, 4, 10));
}

/// Avatar, name and account status at the top of the Profile tab.
class _ProfileHero extends StatelessWidget {
  const _ProfileHero({
    required this.name,
    required this.subtitle,
    required this.photoUrl,
    required this.statusLabel,
    required this.signedIn,
    required this.onEdit,
    required this.editTooltip,
  });

  final String name;
  final String? subtitle;
  final String photoUrl;
  final String statusLabel;
  final bool signedIn;
  final VoidCallback? onEdit;
  final String editTooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: scheme.primaryContainer,
            foregroundImage: photoUrl.isNotEmpty
                ? NetworkImage(photoUrl)
                : null,
            child: Text(
              name.isNotEmpty ? name.characters.first.toUpperCase() : '?',
              style: theme.textTheme.headlineMedium?.copyWith(
                color: scheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: theme.textTheme.headlineSmall),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Pill(
                  icon: signedIn
                      ? Icons.cloud_done_rounded
                      : Icons.phone_android_rounded,
                  label: statusLabel,
                  color: signedIn ? scheme.primary : scheme.onSurfaceVariant,
                  background: signedIn
                      ? scheme.primaryContainer
                      : scheme.surfaceContainerHigh,
                ),
              ],
            ),
          ),
          if (onEdit != null)
            IconButton.filledTonal(
              tooltip: editTooltip,
              onPressed: onEdit,
              icon: const Icon(Icons.edit_rounded),
            ),
        ],
      ),
    );
  }
}

class _DiagnosticCard extends StatefulWidget {
  const _DiagnosticCard({required this.auth});

  final AuthService auth;

  @override
  State<_DiagnosticCard> createState() => _DiagnosticCardState();
}

class _DiagnosticCardState extends State<_DiagnosticCard> {
  Map<String, String> _results = {};
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _runDiagnostics();
  }

  Future<void> _runDiagnostics() async {
    setState(() => _running = true);
    final results = await widget.auth.runDiagnostics();
    if (mounted) {
      setState(() {
        _results = results;
        _running = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.build_circle_rounded,
                  size: 24,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Firebase Diagnostics',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_running)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (_results.isEmpty && !_running)
              Text(
                'Tap to check Firebase configuration',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else
              for (final entry in _results.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.key,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        entry.value,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: entry.value.startsWith('✅')
                              ? theme.colorScheme.primary
                              : entry.value.startsWith('❌')
                              ? theme.colorScheme.error
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _running ? null : _runDiagnostics,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Re-run Diagnostics'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(40),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
