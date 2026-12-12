import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/localization/generated/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utilities/date_utils.dart';
import '../../data/models/adherence_stats.dart';
import '../../data/models/dose_entry.dart';
import '../../data/models/dose_status.dart';
import '../../data/models/food_instruction.dart';
import '../../state/app_state.dart';
import '../widgets/status_view.dart';
import '../widgets/ui.dart';

enum _Range { today, week, all }

/// History of doses with adherence stats, range + status filtering and a
/// full per-dose breakdown (scheduled vs actual time, food, status).
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  _Range _range = _Range.today;
  DoseStatus? _statusFilter;
  int? _lastRevision;
  Future<(List<DoseEntry>, AdherenceStats)>? _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  (DateTime, DateTime) _bounds(DateTime now) {
    return switch (_range) {
      _Range.today => (
        AppDateUtils.startOfDay(now),
        AppDateUtils.startOfDay(now).add(const Duration(days: 1)),
      ),
      _Range.week => (
        AppDateUtils.startOfWeek(now),
        AppDateUtils.startOfWeek(now).add(const Duration(days: 7)),
      ),
      _Range.all => (
        now.subtract(const Duration(days: 90)),
        now.add(const Duration(days: 1)),
      ),
    };
  }

  Future<(List<DoseEntry>, AdherenceStats)> _load() {
    final appState = context.read<AppState>();
    final (start, end) = _bounds(DateTime.now());
    return appState.historyFor(start, end);
  }

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final appState = context.watch<AppState>();
    if (_lastRevision != appState.revision) {
      _lastRevision = appState.revision;
      _future = _load();
    }
    final grace = appState.settings.graceDuration;
    final locale = appState.settings.settings.locale;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: PageHeader(
                title: l10n.histTitle,
                trailing: OutlinedButton.icon(
                  onPressed: () => _exportFromCurrent(l10n),
                  icon: const Icon(Icons.ios_share_rounded, size: 20),
                  label: Text(l10n.histExport),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<_Range>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: _Range.today,
                      label: Text(l10n.histToday),
                    ),
                    ButtonSegment(
                      value: _Range.week,
                      label: Text(l10n.histThisWeek),
                    ),
                    ButtonSegment(value: _Range.all, label: Text(l10n.histAll)),
                  ],
                  selected: {_range},
                  onSelectionChanged: (v) {
                    _range = v.first;
                    _reload();
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: FutureBuilder<(List<DoseEntry>, AdherenceStats)>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final data = snapshot.data;
                  if (data == null) return const SizedBox.shrink();
                  final allEntries = data.$1;
                  final stats = data.$2;
                  _lastEntries = allEntries;

                  if (allEntries.isEmpty) {
                    return _Empty(text: l10n.histEmpty);
                  }

                  final entries = _statusFilter == null
                      ? allEntries
                      : allEntries
                            .where(
                              (e) =>
                                  e.effectiveStatus(grace, DateTime.now()) ==
                                  _statusFilter,
                            )
                            .toList();

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                    children: [
                      _SummaryCard(stats: stats, l10n: l10n),
                      if (_range == _Range.week && stats.total > 0)
                        _TrendIndicator(
                          currentPercent: stats.adherencePercent,
                          l10n: l10n,
                        ),
                      const SizedBox(height: 14),
                      _StatusFilterBar(
                        selected: _statusFilter,
                        onSelected: (s) => setState(() => _statusFilter = s),
                      ),
                      const SizedBox(height: 4),
                      if (entries.isEmpty)
                        _Empty(text: l10n.histEmpty)
                      else
                        ..._grouped(entries, l10n, locale, grace),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _grouped(
    List<DoseEntry> entries,
    AppLocalizations l10n,
    String locale,
    Duration grace,
  ) {
    final now = DateTime.now();
    final groups = <DateTime, List<DoseEntry>>{};
    for (final e in entries) {
      final day = AppDateUtils.startOfDay(e.dose.scheduledAt);
      groups.putIfAbsent(day, () => []).add(e);
    }
    final days = groups.keys.toList()..sort((a, b) => b.compareTo(a));

    final widgets = <Widget>[];
    for (final day in days) {
      final list = groups[day]!
        ..sort((a, b) => b.dose.scheduledAt.compareTo(a.dose.scheduledAt));
      widgets.add(
        SectionHeader(
          AppDateUtils.sameDay(day, now)
              ? l10n.histToday
              : AppDateUtils.dayLabel(day, locale),
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
        ),
      );
      for (final e in list) {
        widgets.add(_HistoryTile(entry: e, grace: grace, locale: locale));
      }
    }
    return widgets;
  }

  /// Entries of the range currently on screen (for Export).
  List<DoseEntry> _lastEntries = const [];

  void _exportFromCurrent(AppLocalizations l10n) =>
      _exportCsv(_lastEntries, l10n);

  void _exportCsv(List<DoseEntry> entries, AppLocalizations l10n) {
    final locale = context.read<AppState>().settings.settings.locale;
    final buffer = StringBuffer();
    buffer.writeln('Date,Scheduled,Actual,Medicine,Dose,Food,Status');
    for (final e in entries) {
      final date = AppDateUtils.dateLabel(e.dose.scheduledAt, locale);
      final sched = AppDateUtils.timeLabel(e.dose.scheduledAt, locale);
      final actual = e.dose.takenAt != null
          ? AppDateUtils.timeLabel(e.dose.takenAt!, locale)
          : e.dose.skippedAt != null
          ? AppDateUtils.timeLabel(e.dose.skippedAt!, locale)
          : '';
      final name = e.medicine.name.replaceAll(',', ';');
      final dose = e.medicine.doseLabel.replaceAll(',', ';');
      final food = e.medicine.foodInstruction.name;
      buffer.writeln(
        '$date,$sched,$actual,$name,$dose,$food,${e.dose.status.name}',
      );
    }
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.histExport),
        content: SizedBox(
          width: double.maxFinite,
          height: 300,
          child: SingleChildScrollView(
            child: SelectableText(
              buffer.toString(),
              style: Theme.of(
                ctx,
              ).textTheme.bodySmall?.copyWith(fontFamily: 'monospace'),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.btnClose),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _StatusFilterBar extends StatelessWidget {
  const _StatusFilterBar({required this.selected, required this.onSelected});

  final DoseStatus? selected;
  final ValueChanged<DoseStatus?> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final items = <(DoseStatus?, String)>[
      (null, l10n.histAll),
      (DoseStatus.taken, l10n.statusTaken),
      (DoseStatus.missed, l10n.statusMissed),
      (DoseStatus.skipped, l10n.statusSkipped),
      (DoseStatus.pending, l10n.statusPending),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (value, label) in items)
          Builder(
            builder: (context) {
              final isSel = value == selected;
              final (Color fg, Color bg) = value == null
                  ? (
                      theme.colorScheme.onPrimaryContainer,
                      theme.colorScheme.primaryContainer,
                    )
                  : (() {
                      final (_, c, b) = statusPalette(theme, value);
                      return (c, b);
                    })();
              return FilterChip(
                label: Text(label),
                selected: isSel,
                showCheckmark: isSel,
                onSelected: (_) => onSelected(value),
                selectedColor: bg,
                checkmarkColor: fg,
                labelStyle: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: isSel ? fg : theme.colorScheme.onSurface,
                ),
                side: BorderSide(
                  color: isSel ? fg : theme.colorScheme.outlineVariant,
                  width: isSel ? 1.5 : 1.2,
                ),
              );
            },
          ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.stats, required this.l10n});

  final AdherenceStats stats;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pct = stats.adherencePercent;
    final ringColor = pct >= 80 ? theme.successColor : theme.accentColor;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            height: 84,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: (pct / 100).clamp(0.0, 1.0),
                    strokeWidth: 8,
                    strokeCap: StrokeCap.round,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation(ringColor),
                  ),
                ),
                Text(
                  '$pct%',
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
                Text(
                  l10n.histAdherence,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  l10n.histTotal(stats.total),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: [
                    _Count(
                      theme.successColor,
                      l10n.histTakenCount,
                      stats.taken,
                    ),
                    _Count(
                      theme.missedColor,
                      l10n.histMissedCount,
                      stats.missed,
                    ),
                    _Count(
                      theme.colorScheme.outline,
                      l10n.histSkippedCount,
                      stats.skipped,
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
  const _Count(this.color, this.label, this.value);
  final Color color;
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          '$value $label',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({
    required this.entry,
    required this.grace,
    required this.locale,
  });

  final DoseEntry entry;
  final Duration grace;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final status = entry.effectiveStatus(grace, DateTime.now());

    final (Color color, IconData icon, String label) = switch (status) {
      DoseStatus.taken => (
        theme.successColor,
        Icons.check_circle_rounded,
        l10n.statusTaken,
      ),
      DoseStatus.skipped => (
        theme.colorScheme.outline,
        Icons.do_not_disturb_on_rounded,
        l10n.statusSkipped,
      ),
      DoseStatus.missed => (
        theme.missedColor,
        Icons.cancel_rounded,
        l10n.statusMissed,
      ),
      DoseStatus.pending => (
        theme.pendingColor,
        Icons.schedule_rounded,
        l10n.statusPending,
      ),
    };

    final food = switch (entry.medicine.foodInstruction) {
      FoodInstruction.none => '',
      FoodInstruction.before => l10n.foodBefore,
      FoodInstruction.after => l10n.foodAfter,
      FoodInstruction.withFood => l10n.foodWith,
    };
    final sub = [
      if (entry.medicine.doseLabel.isNotEmpty) entry.medicine.doseLabel,
      if (food.isNotEmpty) food,
    ].join('  •  ');

    final actualTime = entry.dose.takenAt ?? entry.dose.skippedAt;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: status == DoseStatus.missed
              ? theme.missedColor.withValues(alpha: 0.4)
              : theme.colorScheme.outlineVariant,
        ),
      ),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.medicine.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    _Badge(color: color, label: label),
                  ],
                ),
                if (sub.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      sub,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                _TimeLine(
                  label: l10n.histScheduled,
                  time: AppDateUtils.timeLabel(entry.dose.scheduledAt, locale),
                ),
                if (actualTime != null)
                  _TimeLine(
                    label: l10n.histActual,
                    time: AppDateUtils.timeLabel(actualTime, locale),
                    color: color,
                  ),
                if (status == DoseStatus.pending &&
                    entry.dose.snoozedUntil != null)
                  _TimeLine(
                    label: l10n.statusSnoozed,
                    time: AppDateUtils.timeLabel(
                      entry.dose.snoozedUntil!,
                      locale,
                    ),
                    color: theme.pendingColor,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeLine extends StatelessWidget {
  const _TimeLine({required this.label, required this.time, this.color});

  final String label;
  final String time;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = color ?? theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: 1),
      child: Row(
        children: [
          Icon(Icons.schedule_rounded, size: 13, color: c),
          const SizedBox(width: 5),
          Text(
            '$label  $time',
            style: theme.textTheme.bodySmall?.copyWith(color: c),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.history_rounded,
              size: 48,
              color: theme.colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Whether adherence improved or declined vs a 70% baseline.
class _TrendIndicator extends StatelessWidget {
  const _TrendIndicator({required this.currentPercent, required this.l10n});

  final int currentPercent;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isGood = currentPercent >= 70;
    final icon = isGood
        ? Icons.trending_up_rounded
        : currentPercent >= 50
        ? Icons.trending_flat_rounded
        : Icons.trending_down_rounded;
    final color = isGood
        ? theme.successColor
        : currentPercent >= 50
        ? theme.pendingColor
        : theme.missedColor;
    final label = isGood ? l10n.histTrendGood : l10n.histTrendNeedsWork;

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
