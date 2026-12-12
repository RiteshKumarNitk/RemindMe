import 'package:app_settings/app_settings.dart' as app_settings;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/localization/generated/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../services/settings_controller.dart';
import '../../state/app_state.dart';
import 'backup_screen.dart';
import '../widgets/ui.dart';
import 'family_sync_screen.dart';

Future<void> _openBatterySettings() => app_settings.AppSettings.openAppSettings(
  type: app_settings.AppSettingsType.batteryOptimization,
);

Future<void> _openExactAlarmSettings() =>
    app_settings.AppSettings.openAppSettings(
      type: app_settings.AppSettingsType.alarm,
    );

/// Simple settings: language, sound, voice, snooze/grace, appearance,
/// permissions and about.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  /// Last "test a scheduled reminder" diagnostic, shown under the button.
  String? _selfTestInfo;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The exact-alarm / notification / battery flags can be stale — re-check
    // them whenever this screen is shown or the app returns from OS settings.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<AppState>().refreshPermissionStatus(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<AppState>().refreshPermissionStatus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final appState = context.watch<AppState>();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    final allOk =
        appState.notificationsEnabled &&
        appState.exactAlarmsEnabled &&
        appState.batteryUnrestricted;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(l10n.setTitle),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
        children: [
          // ── Language ──────────────────────────────────────────────
          GroupLabel(l10n.setLanguage),
          _SegmentCard<String>(
            icon: Icons.translate_rounded,
            segments: const [
              ButtonSegment(value: 'en', label: Text('English')),
              ButtonSegment(value: 'hi', label: Text('हिंदी')),
            ],
            selected: settings.settings.locale,
            onChanged: (v) {
              settings.setLocale(v);
              appState.refresh(); // refresh notification text
            },
          ),

          // ── Appearance ────────────────────────────────────────────
          GroupLabel(l10n.setDarkMode),
          _SegmentCard<String>(
            icon: Icons.palette_outlined,
            segments: [
              ButtonSegment(value: 'system', label: Text(l10n.themeSystem)),
              ButtonSegment(value: 'light', label: Text(l10n.themeLight)),
              ButtonSegment(value: 'dark', label: Text(l10n.themeDark)),
            ],
            selected: settings.settings.themeMode,
            onChanged: settings.setThemeMode,
          ),

          // ── Reminders ─────────────────────────────────────────────
          GroupLabel(l10n.setRemindersGroup),
          GroupCard(
            children: [
              SettingsRow(
                icon: Icons.volume_up_rounded,
                title: l10n.setNotificationSound,
                subtitle: l10n.setNotifDesc,
                trailing: Switch(
                  value: settings.soundEnabled,
                  onChanged: (v) async {
                    await settings.setSoundEnabled(v);
                    await appState.notifications.applySoundSetting(v);
                    // Re-schedule pending notifications so they use the new
                    // channel (sound on/off).
                    await appState.notifications.cancelAllPending();
                    await appState.refresh();
                  },
                ),
              ),
              SettingsRow(
                icon: Icons.record_voice_over_rounded,
                title: l10n.setVoiceReminder,
                subtitle: l10n.setVoiceOn,
                trailing: Switch(
                  value: settings.voiceEnabled,
                  onChanged: (v) async {
                    await settings.setVoiceEnabled(v);
                    if (v) {
                      final text = l10n.voiceTimeToTake(
                        'BP Tablet',
                        '1 Tablet',
                      );
                      await appState.voice.speak(
                        text,
                        settings.settings.locale,
                      );
                    } else {
                      await appState.voice.stop();
                    }
                  },
                ),
              ),
              SettingsRow(
                icon: Icons.notifications_active_rounded,
                title: l10n.testNotification,
                trailing: Icon(
                  Icons.play_circle_fill_rounded,
                  size: 32,
                  color: theme.colorScheme.primary,
                ),
                onTap: () => _sendTestNotification(context, appState, l10n),
              ),
            ],
          ),
          // Developer-only scheduling self-test + raw diagnostic dump.
          // Hidden from release builds; users only see "Send a test
          // notification" above and the Notification status card below.
          if (kDebugMode) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _runSelfTest(context, appState, l10n),
              icon: const Icon(Icons.timer_outlined),
              label: Text(l10n.setTestScheduled),
            ),
            const SizedBox(height: 8),
            FutureBuilder<Set<int>>(
              future: appState.notifications.pendingIds(),
              builder: (context, snap) => Text(
                l10n.setScheduledCount(snap.data?.length ?? 0),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            if (_selfTestInfo != null) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SelectableText(
                  _selfTestInfo!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ],

          // ── Timing ────────────────────────────────────────────────
          GroupLabel(l10n.setTimingGroup),
          GroupCard(
            children: [
              _PickerRow<int>(
                icon: Icons.snooze_rounded,
                title: l10n.setSnoozeDuration,
                values: const [5, 10, 15, 20, 30],
                selected: settings.snoozeMinutes,
                labelOf: (v) => l10n.minutes(v),
                onSelected: settings.setSnoozeMinutes,
              ),
              _PickerRow<int>(
                icon: Icons.hourglass_bottom_rounded,
                title: l10n.setGracePeriod,
                values: const [15, 30, 45, 60, 90, 120],
                selected: settings.graceMinutes,
                labelOf: (v) => l10n.minutes(v),
                onSelected: settings.setGraceMinutes,
              ),
              _PickerRow<int>(
                icon: Icons.alarm_rounded,
                title: l10n.setAdvanceAlarm,
                subtitle: l10n.setAdvanceAlarmDesc,
                values: const [0, 1, 2, 3, 5, 10],
                selected: settings.advanceMinutes,
                labelOf: (v) => v == 0 ? l10n.off : l10n.minutes(v),
                onSelected: settings.setAdvanceMinutes,
              ),
            ],
          ),

          // ── Permissions ───────────────────────────────────────────
          GroupLabel(l10n.setPermissions),
          if (!appState.batteryUnrestricted) ...[
            _WarningCard(
              text: l10n.setBatteryWarning,
              onTap: _openBatterySettings,
            ),
            const SizedBox(height: 12),
          ],
          GroupCard(
            children: [
              _PermissionStatus(
                allOk: allOk,
                okText: l10n.notifStatusOk,
                needsFixText: l10n.notifStatusNeedsFix,
                fixLabel: l10n.notifFixAll,
                onFix: () async {
                  if (!appState.notificationsEnabled) {
                    await appState.requestAllPermissions();
                  }
                  if (!appState.exactAlarmsEnabled) {
                    await appState.requestExactAlarms();
                  }
                  if (!appState.batteryUnrestricted) {
                    await _openBatterySettings();
                  }
                },
              ),
              _PermissionRow(
                icon: Icons.notifications_active_rounded,
                title: l10n.setNotifyPermission,
                subtitle: l10n.setNotifDesc,
                granted: appState.notificationsEnabled,
                grantedLabel: l10n.permissionGranted,
                deniedLabel: l10n.permissionDenied,
                onTap: () => appState.requestAllPermissions(),
              ),
              _PermissionRow(
                icon: Icons.alarm_add_rounded,
                title: l10n.setExactAlarm,
                subtitle: l10n.setExactDesc,
                granted: appState.exactAlarmsEnabled,
                grantedLabel: l10n.permissionGranted,
                deniedLabel: l10n.permissionDenied,
                onTap: () async {
                  // Go straight to the system "Alarms & reminders" screen —
                  // the plugin's in-app request is unreliable across OEMs.
                  // The user toggles DoseWise on there; we re-check on resume.
                  await _openExactAlarmSettings();
                  await appState.refreshPermissionStatus();
                },
              ),
              _PermissionRow(
                icon: Icons.battery_saver_rounded,
                title: l10n.setBattery,
                subtitle: l10n.setBatteryDesc,
                granted: appState.batteryUnrestricted,
                grantedLabel: l10n.permissionGranted,
                deniedLabel: l10n.setBatteryRestricted,
                onTap: _openBatterySettings,
              ),
            ],
          ),

          // ── Data ──────────────────────────────────────────────────
          GroupLabel(l10n.setData),
          GroupCard(
            children: [
              SettingsRow(
                icon: Icons.family_restroom_rounded,
                title: l10n.familySync,
                subtitle: l10n.familySyncDesc,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const FamilySyncScreen(),
                  ),
                ),
              ),
              SettingsRow(
                icon: Icons.backup_rounded,
                title: l10n.setBackupTitle,
                subtitle: l10n.setBackupDesc,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const BackupScreen()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GroupCard(
            children: [
              SettingsRow(
                icon: Icons.pause_circle_filled_rounded,
                iconColor: theme.missedColor,
                title: l10n.pauseAll,
                subtitle: l10n.pauseAllConfirm,
                onTap: () => _confirmPauseAll(context, appState, l10n),
              ),
            ],
          ),

          // ── About ─────────────────────────────────────────────────
          GroupLabel(l10n.setAbout),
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
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.appTitle,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'v1.0.0',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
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
    );
  }

  Future<void> _sendTestNotification(
    BuildContext context,
    AppState appState,
    AppLocalizations l10n,
  ) async {
    final notifs = appState.notifications;
    // Make sure permission is granted first, otherwise the OS silently drops
    // the notification and the user sees nothing.
    if (!await notifs.areNotificationsEnabled()) {
      await notifs.requestPermission();
    }
    final granted = await notifs.areNotificationsEnabled();
    final shown =
        granted &&
        await notifs.showTestNotification(
          title: '🔔 ${l10n.setNotificationSound}',
          body: l10n.setNotifDesc,
        );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            shown
                ? l10n.testNotifSent
                : !granted
                ? l10n.permNotifBody
                : l10n.testNotifFailed,
          ),
        ),
      );
    }
  }

  Future<void> _runSelfTest(
    BuildContext context,
    AppState appState,
    AppLocalizations l10n,
  ) async {
    final notifs = appState.notifications;
    if (!await notifs.areNotificationsEnabled()) {
      await notifs.requestPermission();
    }
    final r = await notifs.scheduleSelfTest(
      seconds: 60,
      title: '🔔 ${l10n.notifTitle}',
      body: l10n.setTestScheduledSent,
    );
    // Sync the on-screen permission badges to what scheduling actually found
    // (the cached flags can be stale/optimistic).
    await appState.refreshPermissionStatus();
    final t = TimeOfDay.fromDateTime(r.fireAt);
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    final ss = r.fireAt.second.toString().padLeft(2, '0');
    if (mounted) {
      setState(() {
        _selfTestInfo = [
          'scheduled : ${r.scheduled ? "yes" : "NO"}',
          'mode      : ${r.mode}'
              '${r.scheduled && !r.exact ? "  (inexact — Doze may delay / hold it)" : ""}',
          'in OS queue: ${r.verified ? "yes" : "NO — the OS did not keep it"}',
          'fires at  : $hh:$mm:$ss',
          'timezone  : ${r.tzName}',
        ].join('\n');
      });
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          content: Text(
            !r.scheduled
                ? l10n.setTestScheduledFailed
                : r.exact
                ? l10n.setTestScheduledSent
                : l10n.setTestScheduledInexact,
          ),
          action: (r.scheduled && !r.exact)
              ? SnackBarAction(
                  label: l10n.setPermissions,
                  onPressed: _openExactAlarmSettings,
                )
              : null,
        ),
      );
    }
  }

  void _confirmPauseAll(
    BuildContext context,
    AppState appState,
    AppLocalizations l10n,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          Icons.pause_circle_filled_rounded,
          color: Theme.of(dialogContext).missedColor,
          size: 36,
        ),
        title: Text(l10n.pauseAll),
        content: Text(l10n.pauseAllConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.btnCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).missedColor,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.pauseAll),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      for (final med in appState.medicines.where((m) => m.active)) {
        await appState.setMedicineActive(med.id!, false);
      }
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.pauseAll)));
      }
    }
  }
}

/// A card holding one full-width segmented selector (language, theme).
class _SegmentCard<T extends Object> extends StatelessWidget {
  const _SegmentCard({
    required this.icon,
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  final IconData icon;
  final List<ButtonSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: SizedBox(
        width: double.infinity,
        child: SegmentedButton<T>(
          segments: segments,
          selected: {selected},
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            minimumSize: const Size(0, 56),
            textStyle: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          onSelectionChanged: (s) => onChanged(s.first),
        ),
      ),
    );
  }
}

/// Settings row showing the current value; tapping opens a picker sheet with
/// large, easy-to-hit options.
class _PickerRow<T> extends StatelessWidget {
  const _PickerRow({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SettingsRow(
      icon: icon,
      title: title,
      subtitle: subtitle ?? labelOf(selected),
      onTap: () => _pick(context),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (subtitle != null)
            Text(
              labelOf(selected),
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          Icon(
            Icons.chevron_right_rounded,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }

  Future<void> _pick(BuildContext context) async {
    final picked = await showModalBottomSheet<T>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                  child: Text(title, style: theme.textTheme.titleLarge),
                ),
                for (final v in values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _PickerOption(
                      label: labelOf(v),
                      selected: v == selected,
                      onTap: () => Navigator.of(sheetContext).pop(v),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (picked != null && picked != selected) onSelected(picked);
  }
}

class _PickerOption extends StatelessWidget {
  const _PickerOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primaryContainer : scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? scheme.onPrimaryContainer : null,
                  ),
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? scheme.primary : scheme.outline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Prominent, tappable warning shown when the OS is battery-restricting the app.
class _WarningCard extends StatelessWidget {
  const _WarningCard({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = dark ? const Color(0xFFF6C66B) : const Color(0xFF7A4600);
    final bg = dark ? const Color(0xFF3D2E10) : const Color(0xFFFFF1D6);
    final theme = Theme.of(context);
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.battery_alert_rounded, color: fg, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  text,
                  style: theme.textTheme.bodyMedium?.copyWith(color: fg),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: fg),
            ],
          ),
        ),
      ),
    );
  }
}

/// Summary line at the top of the permissions card, with "Fix All" when needed.
class _PermissionStatus extends StatelessWidget {
  const _PermissionStatus({
    required this.allOk,
    required this.okText,
    required this.needsFixText,
    required this.fixLabel,
    required this.onFix,
  });

  final bool allOk;
  final String okText;
  final String needsFixText;
  final String fixLabel;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = allOk ? theme.successColor : theme.missedColor;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconTile(
                icon: allOk ? Icons.verified_rounded : Icons.warning_rounded,
                color: color,
                background: allOk
                    ? theme.successContainer
                    : theme.missedContainer,
                size: 44,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  allOk ? okText : needsFixText,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (!allOk) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onFix,
                icon: const Icon(Icons.build_rounded),
                label: Text(fixLabel),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.granted,
    required this.grantedLabel,
    required this.deniedLabel,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool granted;
  final String grantedLabel;
  final String deniedLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // "Not granted — tap to allow" → "Not granted" for the compact pill;
    // the whole row is tappable anyway.
    final label = granted ? grantedLabel : deniedLabel.split(' — ').first;
    return SettingsRow(
      icon: icon,
      title: title,
      subtitle: subtitle,
      onTap: onTap,
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 120),
        child: Pill(
          label: label,
          icon: granted ? Icons.check_rounded : Icons.close_rounded,
          color: granted ? theme.successColor : theme.missedColor,
          background: granted ? theme.successContainer : theme.missedContainer,
        ),
      ),
    );
  }
}
