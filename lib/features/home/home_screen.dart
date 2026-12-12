import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/localization/generated/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utilities/date_utils.dart';
import '../../data/models/adherence_stats.dart';
import '../../data/models/dose_entry.dart';
import '../../data/models/dose_status.dart';
import '../../data/models/food_instruction.dart';
import '../../services/auth_service.dart';
import '../../services/settings_controller.dart';
import '../../state/app_state.dart';
import '../history/adherence_report_screen.dart';
import '../history/doctor_report_screen.dart';
import '../settings/settings_screen.dart';
import '../widgets/big_button.dart';
import '../widgets/permission_banner.dart';
import '../widgets/status_view.dart';
import '../widgets/ui.dart';
import 'vitals_log_screen.dart';
import 'voice_mode_screen.dart';
import 'weekly_calendar_screen.dart';

/// The dashboard. Answers "which medicine do I need to take now?" at a glance:
/// a greeting with today's progress, one hero card for the next dose, and
/// the whole day as a single timeline grouped by time of day.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onAddMedicine});

  final VoidCallback onAddMedicine;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

enum _Period { morning, afternoon, evening, night }

_Period _periodFor(DateTime t) {
  if (t.hour < 12) return _Period.morning;
  if (t.hour < 17) return _Period.afternoon;
  if (t.hour < 20) return _Period.evening;
  return _Period.night;
}

/// A pending dose that is due now (or up to 10 minutes from now).
bool _isDue(DoseEntry e, Duration grace, DateTime now) {
  if (e.effectiveStatus(grace, now) != DoseStatus.pending) return false;
  final t = e.dose.snoozedUntil ?? e.dose.scheduledAt;
  return !t.isAfter(now.add(const Duration(minutes: 10)));
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final settings = context.watch<SettingsController>();
    final auth = context.watch<AuthService>();
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final locale = settings.settings.locale;

    final greeting = switch (now.hour) {
      < 12 => l10n.greetingMorning,
      < 17 => l10n.greetingAfternoon,
      _ => l10n.greetingEvening,
    };
    // Prefer the name the user typed in onboarding; fall back to their
    // Google account name; then the first part of their email.
    final name = settings.userName.trim().isNotEmpty
        ? settings.userName.trim()
        : auth.displayName.trim().isNotEmpty
        ? auth.displayName.trim()
        : (auth.email.contains('@') ? auth.email.split('@').first : '');

    final stats = appState.todayStats;
    final allDone = stats.taken > 0 && stats.missed == 0 && stats.pending == 0;
    final permissionAlert =
        !appState.notificationsEnabled || !appState.exactAlarmsEnabled;

    final doses = [...appState.todayDoses]
      ..sort((a, b) => a.dose.scheduledAt.compareTo(b.dose.scheduledAt));
    final dueNow = doses
        .where((e) => _isDue(e, settings.graceDuration, now))
        .toList();

    void openSettings() => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 112),
        children: [
          _Header(
            dateLabel: DateFormat('EEEE, d MMMM', locale).format(now),
            greeting: name.isEmpty ? greeting : '$greeting, $name',
            name: name,
            photoUrl: auth.photoUrl,
            alert: permissionAlert,
            onProfile: openSettings,
            onBell: () {
              appState.requestAllPermissions();
              appState.requestExactAlarms();
            },
          ),
          const SizedBox(height: 18),

          PermissionBanner(
            show: !appState.notificationsEnabled,
            title: l10n.setNotifyPermission,
            subtitle: l10n.setNotifDesc,
            buttonLabel: l10n.permOk,
            onPressed: () => appState.requestAllPermissions(),
          ),
          if (!appState.notificationsEnabled) const SizedBox(height: 12),
          PermissionBanner(
            show: !appState.exactAlarmsEnabled,
            title: l10n.setExactAlarm,
            subtitle: l10n.setExactDesc,
            buttonLabel: l10n.permOk,
            icon: Icons.alarm_add_rounded,
            onPressed: () => appState.requestExactAlarms(),
          ),
          if (!appState.exactAlarmsEnabled) const SizedBox(height: 12),

          if (appState.loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 80),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (appState.medicines.isEmpty)
            _EmptyToday(l10n: l10n, onAddMedicine: widget.onAddMedicine)
          else ...[
            if (stats.total > 0) _ProgressCard(stats: stats, l10n: l10n),
            if (allDone) ...[
              const SizedBox(height: 12),
              InfoBanner(
                icon: Icons.verified_rounded,
                title: l10n.homeAllDoneToday,
                tone: BannerTone.success,
              ),
            ],

            SectionHeader(l10n.homeUpcomingDose),
            if (appState.nextDose != null)
              _NextDoseCard(entry: appState.nextDose!)
            else
              _NothingLeftCard(text: l10n.homeNoMoreToday),

            SectionHeader(
              l10n.homeScheduleTitle,
              trailing: dueNow.length > 1
                  ? TextButton.icon(
                      onPressed: () =>
                          _batchMarkAll(context, appState, dueNow, l10n),
                      icon: const Icon(Icons.done_all_rounded),
                      label: Text(l10n.homeBatchMarkAll),
                    )
                  : null,
            ),
            if (doses.isEmpty)
              _NothingLeftCard(text: l10n.homeEmptySchedule)
            else
              _Timeline(
                doses: doses,
                locale: locale,
                grace: settings.graceDuration,
                nextId: appState.nextDose?.dose.id,
                onLog: (e) => _markTakenWithUndo(context, appState, e, l10n),
              ),

            SectionHeader(l10n.homeQuickActions),
            _QuickActions(l10n: l10n),
          ],
        ],
      ),
    );
  }

  Future<void> _markTakenWithUndo(
    BuildContext context,
    AppState appState,
    DoseEntry entry,
    AppLocalizations l10n,
  ) async {
    await appState.markTaken(entry);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.undoTaken),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: l10n.undo,
          onPressed: () => appState.undoLastAction(),
        ),
      ),
    );
  }

  /// Marks every dose that is due right now as taken. Future doses are never
  /// included, so this can't log a medicine before its time.
  Future<void> _batchMarkAll(
    BuildContext context,
    AppState appState,
    List<DoseEntry> due,
    AppLocalizations l10n,
  ) async {
    for (final entry in due) {
      await appState.markTaken(entry);
    }
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.homeBatchMarkAll)));
    }
  }
}

// ---------------------------------------------------------------------------
// Header
// ---------------------------------------------------------------------------

class _Header extends StatelessWidget {
  const _Header({
    required this.dateLabel,
    required this.greeting,
    required this.name,
    required this.photoUrl,
    required this.alert,
    required this.onBell,
    required this.onProfile,
  });

  final String dateLabel;
  final String greeting;
  final String name;
  final String photoUrl;
  final bool alert;
  final VoidCallback onBell;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dateLabel.toUpperCase(),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 6),
              Text(greeting, style: theme.textTheme.headlineMedium),
            ],
          ),
        ),
        const SizedBox(width: 12),
        if (alert) ...[
          Badge(
            smallSize: 12,
            backgroundColor: scheme.error,
            child: IconButton.filledTonal(
              onPressed: onBell,
              icon: const Icon(Icons.notifications_active_rounded),
            ),
          ),
          const SizedBox(width: 8),
        ],
        Semantics(
          button: true,
          label: AppLocalizations.of(context).setTitle,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onProfile,
            child: CircleAvatar(
              radius: 26,
              backgroundColor: scheme.primaryContainer,
              foregroundImage: photoUrl.isNotEmpty
                  ? NetworkImage(photoUrl)
                  : null,
              child: name.isNotEmpty
                  ? Text(
                      name.characters.first.toUpperCase(),
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w800,
                      ),
                    )
                  : Icon(
                      Icons.person_rounded,
                      color: scheme.onPrimaryContainer,
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Today's progress
// ---------------------------------------------------------------------------

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.stats, required this.l10n});

  final AdherenceStats stats;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final done = stats.taken + stats.skipped;
    final total = stats.total;
    final fraction = total == 0 ? 0.0 : done / total;
    final complete = total > 0 && done == total;

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            height: 72,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: fraction.clamp(0.0, 1.0),
                    strokeWidth: 8,
                    strokeCap: StrokeCap.round,
                    backgroundColor: scheme.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation(
                      complete ? theme.successColor : scheme.primary,
                    ),
                  ),
                ),
                Text(
                  '${(fraction * 100).round()}%',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$done / $total ',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      TextSpan(
                        text: l10n.homeDosesDone,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  children: [
                    _Count(
                      color: theme.successColor,
                      value: stats.taken,
                      label: l10n.homeTaken,
                    ),
                    _Count(
                      color: theme.pendingColor,
                      value: stats.pending,
                      label: l10n.homeRemaining,
                    ),
                    if (stats.missed > 0)
                      _Count(
                        color: theme.missedColor,
                        value: stats.missed,
                        label: l10n.homeMissed,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.color, required this.value, required this.label});

  final Color color;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          '$value $label',
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Next dose hero card
// ---------------------------------------------------------------------------

String _foodLabel(AppLocalizations l10n, FoodInstruction f) => switch (f) {
  FoodInstruction.before => l10n.foodBefore,
  FoodInstruction.after => l10n.foodAfter,
  FoodInstruction.withFood => l10n.foodWith,
  FoodInstruction.none => '',
};

String _doseSummary(AppLocalizations l10n, DoseEntry entry) {
  final parts = <String>[
    if (entry.medicine.doseLabel.isNotEmpty) entry.medicine.doseLabel,
    if (_foodLabel(l10n, entry.medicine.foodInstruction).isNotEmpty)
      _foodLabel(l10n, entry.medicine.foodInstruction),
  ];
  return parts.join('  ·  ');
}

class _NextDoseCard extends StatefulWidget {
  const _NextDoseCard({required this.entry});

  final DoseEntry entry;

  @override
  State<_NextDoseCard> createState() => _NextDoseCardState();
}

class _NextDoseCardState extends State<_NextDoseCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  Timer? _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    // Relative time ("in 12 min") only needs minute precision.
    _ticker = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final appState = context.read<AppState>();
    final settings = context.read<SettingsController>();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = settings.settings.locale;

    final snoozedUntil = entry.dose.snoozedUntil;
    final isSnoozed = snoozedUntil != null && snoozedUntil.isAfter(_now);
    final when = isSnoozed ? snoozedUntil : entry.dose.scheduledAt;
    final isDue = !when.isAfter(_now.add(const Duration(minutes: 10)));
    final grad = isDue ? theme.doseDueGradient : theme.doseGradient;
    final summary = _doseSummary(l10n, entry);

    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) {
        final t = isDue ? Curves.easeInOut.transform(_pulse.value) : 0.0;
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: grad.first.withValues(alpha: 0.28 + 0.25 * t),
                blurRadius: 24 + 16 * t,
                spreadRadius: isDue ? 2 * t : 0,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: child,
        );
      },
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: grad,
          ),
        ),
        padding: const EdgeInsets.fromLTRB(22, 18, 14, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _OnDarkPill(
                  icon: isDue
                      ? Icons.notifications_active_rounded
                      : Icons.schedule_rounded,
                  label: _relative(when, _now, l10n),
                  strong: isDue,
                ),
                if (isSnoozed) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: _OnDarkPill(
                      icon: Icons.snooze_rounded,
                      label: l10n.homeSnoozedUntil(
                        AppDateUtils.timeLabel(snoozedUntil, locale),
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                IconButton(
                  tooltip: l10n.speakReminder,
                  onPressed: () => _speak(context, entry, l10n, settings),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.16),
                  ),
                  icon: const Icon(
                    Icons.volume_up_rounded,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppDateUtils.timeLabel(when, locale),
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    entry.medicine.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (summary.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      summary,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.88),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () =>
                          _takeWithUndo(context, appState, entry, l10n),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: grad.first,
                        minimumSize: const Size.fromHeight(60),
                        textStyle: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      icon: const Icon(Icons.check_circle_rounded, size: 26),
                      label: Text(l10n.homeMarkAsTaken),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _GhostButton(
                          icon: Icons.snooze_rounded,
                          label: l10n.notifActionSnooze(settings.snoozeMinutes),
                          onPressed: () =>
                              _snooze(context, appState, entry, l10n),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _GhostButton(
                          icon: Icons.close_rounded,
                          label: l10n.homeSkip,
                          onPressed: () =>
                              _confirmSkip(context, appState, entry, l10n),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// "in 40 min", "in 2h", "Due now!", "5 min late"…
  String _relative(DateTime when, DateTime now, AppLocalizations l10n) {
    final diff = when.difference(now);
    if (diff.inMinutes > 10) {
      if (diff.inHours >= 24) return l10n.homeInDays(diff.inDays);
      if (diff.inMinutes >= 60) return l10n.homeInHours(diff.inHours);
      return l10n.homeInMin(diff.inMinutes);
    }
    final late = now.difference(when);
    if (late.inMinutes < 1) return l10n.homeDueNow;
    if (late.inMinutes < 60) return l10n.homeOverdueMin(late.inMinutes);
    return l10n.homeOverdueHours(late.inHours);
  }

  Future<void> _takeWithUndo(
    BuildContext context,
    AppState appState,
    DoseEntry entry,
    AppLocalizations l10n,
  ) async {
    await appState.markTaken(entry);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.undoTaken),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: l10n.undo,
          onPressed: () => appState.undoLastAction(),
        ),
      ),
    );
  }

  Future<void> _snooze(
    BuildContext context,
    AppState appState,
    DoseEntry entry,
    AppLocalizations l10n,
  ) async {
    await appState.markSnoozed(entry);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          l10n.homeSnoozedUntil(
            AppDateUtils.timeLabel(
              DateTime.now().add(appState.settings.snoozeDuration),
              appState.settings.settings.locale,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmSkip(
    BuildContext context,
    AppState appState,
    DoseEntry entry,
    AppLocalizations l10n,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          Icons.do_not_disturb_on_rounded,
          size: 36,
          color: Theme.of(dialogContext).colorScheme.error,
        ),
        title: Text(l10n.homeSkipConfirmTitle),
        content: Text(l10n.homeSkipConfirmBody(entry.medicine.name)),
        actionsAlignment: MainAxisAlignment.end,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.btnCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            child: Text(l10n.homeSkip),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await appState.markSkipped(entry);
      if (context.mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.undoSkipped),
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: l10n.undo,
              onPressed: () => appState.undoLastAction(),
            ),
          ),
        );
      }
    }
  }

  void _speak(
    BuildContext context,
    DoseEntry entry,
    AppLocalizations l10n,
    SettingsController s,
  ) {
    final voice = context.read<AppState>().voice;
    final text = l10n.voiceTimeToTake(
      entry.medicine.name,
      entry.medicine.doseLabel,
    );
    voice.speak(text, s.settings.locale);
  }
}

class _OnDarkPill extends StatelessWidget {
  const _OnDarkPill({
    required this.icon,
    required this.label,
    this.strong = false,
  });

  final IconData icon;
  final String label;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: strong ? 0.28 : 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: Colors.white),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Translucent button for the secondary actions (Snooze / Skip) on the
/// coloured hero card.
class _GhostButton extends StatelessWidget {
  const _GhostButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 22, color: Colors.white),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: TextButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: Colors.white.withValues(alpha: 0.16),
        minimumSize: const Size.fromHeight(52),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _NothingLeftCard extends StatelessWidget {
  const _NothingLeftCard({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          IconTile(
            icon: Icons.task_alt_rounded,
            color: theme.successColor,
            background: theme.successContainer,
            size: 52,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Today's timeline
// ---------------------------------------------------------------------------

class _Timeline extends StatelessWidget {
  const _Timeline({
    required this.doses,
    required this.locale,
    required this.grace,
    required this.nextId,
    required this.onLog,
  });

  final List<DoseEntry> doses;
  final String locale;
  final Duration grace;
  final int? nextId;
  final ValueChanged<DoseEntry> onLog;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final labels = {
      _Period.morning: (l10n.medTimeSlotMorning, Icons.wb_twilight_rounded),
      _Period.afternoon: (l10n.medTimeSlotAfternoon, Icons.wb_sunny_rounded),
      _Period.evening: (l10n.medTimeSlotEvening, Icons.wb_cloudy_rounded),
      _Period.night: (l10n.medTimeSlotNight, Icons.bedtime_rounded),
    };
    final children = <Widget>[];
    for (final period in _Period.values) {
      final inPeriod = doses
          .where((e) => _periodFor(e.dose.scheduledAt) == period)
          .toList();
      if (inPeriod.isEmpty) continue;
      final (label, icon) = labels[period]!;
      children.add(_PeriodLabel(label: label, icon: icon));
      for (final e in inPeriod) {
        children.add(
          _ScheduleRow(
            entry: e,
            locale: locale,
            grace: grace,
            isNext: e.dose.id == nextId,
            onLog: () => onLog(e),
          ),
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}

class _PeriodLabel extends StatelessWidget {
  const _PeriodLabel({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Text(
            label.toUpperCase(),
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}

class _ScheduleRow extends StatelessWidget {
  const _ScheduleRow({
    required this.entry,
    required this.locale,
    required this.grace,
    required this.isNext,
    required this.onLog,
  });

  final DoseEntry entry;
  final String locale;
  final Duration grace;
  final bool isNext;
  final VoidCallback onLog;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = entry.effectiveStatus(grace, DateTime.now());
    final done = status == DoseStatus.taken || status == DoseStatus.skipped;
    final summary = _doseSummary(l10n, entry);
    final t = entry.dose.scheduledAt;

    final statusLabel = switch (status) {
      DoseStatus.taken => l10n.statusTaken,
      DoseStatus.skipped => l10n.statusSkipped,
      DoseStatus.missed => l10n.statusMissed,
      DoseStatus.pending => l10n.statusPending,
    };

    final border = switch (status) {
      DoseStatus.missed => scheme.error.withValues(alpha: 0.45),
      DoseStatus.pending when isNext => scheme.primary,
      _ => scheme.outlineVariant,
    };

    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      borderColor: border,
      color: done ? scheme.surfaceContainerLow : scheme.surface,
      child: Row(
        children: [
          SizedBox(
            width: 62,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat('h:mm', locale).format(t),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: done ? scheme.onSurfaceVariant : scheme.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  DateFormat('a', locale).format(t),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 1,
            height: 44,
            margin: const EdgeInsets.only(right: 14),
            color: scheme.outlineVariant,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.medicine.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: done ? scheme.onSurfaceVariant : scheme.onSurface,
                  ),
                ),
                if (summary.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    summary,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (status == DoseStatus.missed) ...[
                  const SizedBox(height: 6),
                  StatusChip(status: status, label: statusLabel),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (done)
            StatusChip(status: status, label: statusLabel)
          else
            FilledButton.tonal(
              onPressed: onLog,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                backgroundColor: isNext || status == DoseStatus.missed
                    ? scheme.primary
                    : scheme.primaryContainer,
                foregroundColor: isNext || status == DoseStatus.missed
                    ? scheme.onPrimary
                    : scheme.onPrimaryContainer,
                textStyle: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: Text(l10n.homeLogNow),
            ),
        ],
      ),
    );
  }
}

class _EmptyToday extends StatelessWidget {
  const _EmptyToday({required this.l10n, required this.onAddMedicine});

  final AppLocalizations l10n;
  final VoidCallback onAddMedicine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      child: Column(
        children: [
          Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: scheme.primaryContainer,
            ),
            child: Icon(
              Icons.medication_rounded,
              size: 56,
              color: scheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            l10n.homeNoMedicines,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            l10n.obBody,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          BigButton(
            label: l10n.homeAddFirst,
            icon: Icons.add_rounded,
            onPressed: onAddMedicine,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tools
// ---------------------------------------------------------------------------

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    void go(Widget screen) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));

    return GroupCard(
      children: [
        SettingsRow(
          icon: Icons.calendar_month_rounded,
          iconColor: theme.colorScheme.primary,
          title: l10n.qaWeeklyCalendar,
          onTap: () => go(const WeeklyCalendarScreen()),
        ),
        SettingsRow(
          icon: Icons.insights_rounded,
          iconColor: theme.successColor,
          title: l10n.qaAdherenceReport,
          onTap: () => go(const AdherenceReportScreen()),
        ),
        SettingsRow(
          icon: Icons.medical_information_rounded,
          iconColor: theme.colorScheme.tertiary,
          title: l10n.qaDoctorReport,
          onTap: () => go(const DoctorReportScreen()),
        ),
        SettingsRow(
          icon: Icons.record_voice_over_rounded,
          iconColor: theme.accentColor,
          title: l10n.qaVoiceMode,
          onTap: () => go(const VoiceModeScreen()),
        ),
        SettingsRow(
          icon: Icons.monitor_heart_rounded,
          iconColor: theme.missedColor,
          title: l10n.qaVitalsLog,
          onTap: () => go(const VitalsLogScreen()),
        ),
      ],
    );
  }
}
