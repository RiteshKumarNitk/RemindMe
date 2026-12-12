import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/localization/generated/app_localizations.dart';
import '../../core/utilities/date_utils.dart';
import '../../data/models/dose_entry.dart';
import '../../data/models/dose_status.dart';
import '../../services/settings_controller.dart';
import '../../state/app_state.dart';
import '../widgets/status_view.dart';
import '../widgets/ui.dart';

/// Weekly adherence grid: one row per medicine + time, one column per day.
/// Medicine names stay fully readable; each cell is a status icon.
class WeeklyCalendarScreen extends StatefulWidget {
  const WeeklyCalendarScreen({super.key});

  @override
  State<WeeklyCalendarScreen> createState() => _WeeklyCalendarScreenState();
}

class _WeeklyCalendarScreenState extends State<WeeklyCalendarScreen> {
  late DateTime _weekStart;

  @override
  void initState() {
    super.initState();
    _weekStart = AppDateUtils.startOfWeek(DateTime.now());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final appState = context.watch<AppState>();
    final settings = context.watch<SettingsController>();
    final now = DateTime.now();
    final locale = settings.settings.locale;
    final grace = settings.graceDuration;

    final days = List.generate(7, (i) => _weekStart.add(Duration(days: i)));
    final weekEnd = days.last;
    final isThisWeek = AppDateUtils.sameDay(
      _weekStart,
      AppDateUtils.startOfWeek(now),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.qaWeeklyCalendar)),
      body: FutureBuilder<List<DoseEntry>>(
        future: appState
            .historyFor(_weekStart, _weekStart.add(const Duration(days: 7)))
            .then((r) => r.$1),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final rows = _buildRows(snapshot.data ?? const []);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              // Week navigator
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).previousPageTooltip,
                      onPressed: () => setState(() {
                        _weekStart = _weekStart.subtract(
                          const Duration(days: 7),
                        );
                      }),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Expanded(
                      child: Text(
                        '${DateFormat('d MMM', locale).format(_weekStart)}'
                        ' – ${DateFormat('d MMM', locale).format(weekEnd)}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (!isThisWeek)
                      TextButton(
                        onPressed: () => setState(() {
                          _weekStart = AppDateUtils.startOfWeek(now);
                        }),
                        child: Text(l10n.histToday),
                      ),
                    IconButton(
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).nextPageTooltip,
                      onPressed: () => setState(() {
                        _weekStart = _weekStart.add(const Duration(days: 7));
                      }),
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              AppCard(
                padding: const EdgeInsets.fromLTRB(14, 14, 10, 8),
                child: Column(
                  children: [
                    _HeaderRow(days: days, now: now, locale: locale),
                    const SizedBox(height: 6),
                    if (rows.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32),
                        child: Text(
                          l10n.homeEmptySchedule,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    else
                      for (var i = 0; i < rows.length; i++) ...[
                        Divider(color: theme.colorScheme.outlineVariant),
                        _MedicineRow(
                          row: rows[i],
                          days: days,
                          grace: grace,
                          now: now,
                          locale: locale,
                          l10n: l10n,
                        ),
                      ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 16,
                runSpacing: 8,
                children: [
                  for (final s in [
                    DoseStatus.taken,
                    DoseStatus.missed,
                    DoseStatus.skipped,
                    DoseStatus.pending,
                  ])
                    _Legend(status: s, label: _statusLabel(l10n, s)),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  /// Groups the week's doses by medicine + time of day.
  List<_Row> _buildRows(List<DoseEntry> entries) {
    final map = <String, _Row>{};
    for (final e in entries) {
      final t = e.dose.scheduledAt;
      final key = '${e.medicine.id}_${t.hour}_${t.minute}';
      map
          .putIfAbsent(key, () => _Row(e, t.hour * 60 + t.minute))
          .entries
          .add(e);
    }
    return map.values.toList()..sort((a, b) {
      final c = a.minuteOfDay.compareTo(b.minuteOfDay);
      return c != 0
          ? c
          : a.sample.medicine.name.compareTo(b.sample.medicine.name);
    });
  }
}

class _Row {
  _Row(this.sample, this.minuteOfDay);
  final DoseEntry sample;
  final int minuteOfDay;
  final List<DoseEntry> entries = [];
}

String _statusLabel(AppLocalizations l10n, DoseStatus s) => switch (s) {
  DoseStatus.taken => l10n.statusTaken,
  DoseStatus.missed => l10n.statusMissed,
  DoseStatus.skipped => l10n.statusSkipped,
  DoseStatus.pending => l10n.statusPending,
};

const double _nameWidth = 112;

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({
    required this.days,
    required this.now,
    required this.locale,
  });

  final List<DateTime> days;
  final DateTime now;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      children: [
        const SizedBox(width: _nameWidth),
        for (final day in days)
          Expanded(
            child: Builder(
              builder: (context) {
                final today = AppDateUtils.sameDay(day, now);
                return Column(
                  children: [
                    Text(
                      AppDateUtils.weekdayShort(
                        day.weekday,
                        locale,
                      ).characters.first,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: today ? scheme.primary : Colors.transparent,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${day.day}',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: today ? scheme.onPrimary : scheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}

class _MedicineRow extends StatelessWidget {
  const _MedicineRow({
    required this.row,
    required this.days,
    required this.grace,
    required this.now,
    required this.locale,
    required this.l10n,
  });

  final _Row row;
  final List<DateTime> days;
  final Duration grace;
  final DateTime now;
  final String locale;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final med = row.sample.medicine;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: _nameWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  med.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
                Text(
                  AppDateUtils.timeLabel(row.sample.dose.scheduledAt, locale),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          for (final day in days)
            Expanded(
              child: Center(
                child: _Cell(
                  entry: row.entries
                      .where(
                        (e) => AppDateUtils.sameDay(e.dose.scheduledAt, day),
                      )
                      .firstOrNull,
                  grace: grace,
                  now: now,
                  l10n: l10n,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.entry,
    required this.grace,
    required this.now,
    required this.l10n,
  });

  final DoseEntry? entry;
  final Duration grace;
  final DateTime now;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (entry == null) {
      return Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(
          color: theme.colorScheme.outlineVariant,
          shape: BoxShape.circle,
        ),
      );
    }
    final status = entry!.effectiveStatus(grace, now);
    final (_, color, bg) = statusPalette(theme, status);
    final icon = switch (status) {
      DoseStatus.taken => Icons.check_rounded,
      DoseStatus.missed => Icons.close_rounded,
      DoseStatus.skipped => Icons.remove_rounded,
      DoseStatus.pending => Icons.schedule_rounded,
    };
    return Tooltip(
      message: '${entry!.medicine.name} · ${_statusLabel(l10n, status)}',
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
        child: Icon(icon, size: 20, color: color),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.status, required this.label});
  final DoseStatus status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (_, color, bg) = statusPalette(theme, status);
    final icon = switch (status) {
      DoseStatus.taken => Icons.check_rounded,
      DoseStatus.missed => Icons.close_rounded,
      DoseStatus.skipped => Icons.remove_rounded,
      DoseStatus.pending => Icons.schedule_rounded,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
