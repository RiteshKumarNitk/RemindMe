import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/localization/generated/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utilities/date_utils.dart';
import '../../data/models/food_instruction.dart';
import '../../data/models/medicine.dart';
import '../../data/models/medicine_frequency.dart';
import '../../services/settings_controller.dart';
import '../../state/app_state.dart';
import '../widgets/big_button.dart';
import '../widgets/ui.dart';
import 'medicine_form_screen.dart';

/// Lists all medicines with search, pause/resume, edit and delete actions,
/// styled to the DoseWise design language.
class MedicinesScreen extends StatefulWidget {
  const MedicinesScreen({super.key});

  @override
  State<MedicinesScreen> createState() => _MedicinesScreenState();
}

class _MedicinesScreenState extends State<MedicinesScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openForm({Medicine? medicine}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MedicineFormScreen(medicine: medicine),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final settings = context.watch<SettingsController>();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    final all = appState.medicines;
    final filtered = _query.isEmpty
        ? all
        : all
              .where((m) => m.name.toLowerCase().contains(_query.toLowerCase()))
              .toList();
    final activeCount = all.where((m) => m.active).length;

    final active = filtered.where((m) => m.active).toList();
    final paused = filtered.where((m) => !m.active).toList();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: appState.loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  PageHeader(
                    title: l10n.medTitle,
                    subtitle: all.isEmpty
                        ? null
                        : l10n.medActiveCount(activeCount, all.length),
                    trailing: all.isEmpty
                        ? null
                        : FilledButton.icon(
                            onPressed: () => _openForm(),
                            icon: const Icon(Icons.add_rounded),
                            label: Text(l10n.medAdd),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 52),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(height: 18),

                  if (all.isEmpty)
                    _EmptyState(onAdd: () => _openForm())
                  else ...[
                    TextField(
                      controller: _searchController,
                      style: theme.textTheme.bodyLarge,
                      decoration: InputDecoration(
                        hintText: l10n.medSearch,
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _query = '');
                                },
                              )
                            : null,
                      ),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                    if (filtered.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: Text(
                            l10n.medSearchEmpty,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    if (active.isNotEmpty) ...[
                      SectionHeader('${l10n.medActive} · ${active.length}'),
                      for (final med in active)
                        _MedicineCard(
                          medicine: med,
                          locale: settings.settings.locale,
                        ),
                    ],
                    if (paused.isNotEmpty) ...[
                      SectionHeader('${l10n.medInactive} · ${paused.length}'),
                      for (final med in paused)
                        _MedicineCard(
                          medicine: med,
                          locale: settings.settings.locale,
                        ),
                    ],
                  ],
                ],
              ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      child: Column(
        children: [
          Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.primaryContainer,
            ),
            child: Icon(
              Icons.medication_rounded,
              size: 56,
              color: theme.colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            l10n.medNoMedicines,
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          BigButton(
            label: l10n.medAdd,
            icon: Icons.add_rounded,
            onPressed: onAdd,
          ),
        ],
      ),
    );
  }
}

class _MedicineCard extends StatelessWidget {
  const _MedicineCard({required this.medicine, required this.locale});

  final Medicine medicine;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final appState = context.read<AppState>();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final active = medicine.active;
    final food = _foodLabel(l10n, medicine.foodInstruction);
    final subColor = scheme.onSurfaceVariant;
    final details = [
      if (medicine.doseLabel.isNotEmpty) medicine.doseLabel,
      if (food.isNotEmpty) food,
    ].join('  ·  ');

    void edit() => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MedicineFormScreen(medicine: medicine),
      ),
    );

    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      color: active ? scheme.surface : scheme.surfaceContainerLow,
      onTap: edit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconTile(
                icon: Icons.medication_rounded,
                color: active ? scheme.primary : scheme.outline,
                background: active
                    ? scheme.primaryContainer
                    : scheme.surfaceContainerHighest,
                size: 52,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      medicine.name,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: active ? scheme.onSurface : subColor,
                      ),
                    ),
                    if (details.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          details,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: subColor,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (!active)
                Pill(
                  label: l10n.medInactive,
                  icon: Icons.pause_circle_rounded,
                  color: theme.skippedColor,
                  background: theme.skippedContainer,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final s in medicine.schedules)
                Pill(
                  large: true,
                  icon: Icons.schedule_rounded,
                  label: AppDateUtils.timeLabel(
                    DateTime(2024, 1, 1, s.hour, s.minute),
                    locale,
                  ),
                  color: active ? scheme.onSurface : subColor,
                  background: scheme.surfaceContainer,
                ),
              Text(
                _frequencyLabel(l10n, locale),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: subColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          if (medicine.hasStockTracking && medicine.stockCount != null) ...[
            const SizedBox(height: 10),
            Pill(
              icon: medicine.needsRefill
                  ? Icons.warning_amber_rounded
                  : Icons.inventory_2_rounded,
              label: l10n.medStockLeft(medicine.stockCount!),
              color: medicine.needsRefill
                  ? theme.missedColor
                  : theme.successColor,
              background: medicine.needsRefill
                  ? theme.missedContainer
                  : theme.successContainer,
            ),
          ],
          if (medicine.notes.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            _IconLine(
              icon: Icons.sticky_note_2_outlined,
              text: medicine.notes.trim(),
              maxLines: 3,
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: edit,
                  icon: const Icon(Icons.edit_rounded, size: 20),
                  label: Text(
                    l10n.medEdit,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () =>
                    appState.setMedicineActive(medicine.id!, !active),
                icon: Icon(
                  active ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 22,
                ),
                label: Text(active ? l10n.medPause : l10n.medResume),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: l10n.medDelete,
                onPressed: () => _confirmDelete(context, appState, l10n),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: theme.missedColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _confirmDelete(
    BuildContext context,
    AppState appState,
    AppLocalizations l10n,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          Icons.delete_forever_rounded,
          size: 36,
          color: Theme.of(dialogContext).missedColor,
        ),
        title: Text(l10n.medDeleteTitle),
        content: Text(l10n.medDeleteBody(medicine.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.btnCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).missedColor,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.medDelete),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await appState.deleteMedicine(medicine.id!);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.medDeleted)));
      }
    }
  }

  String _frequencyLabel(AppLocalizations l10n, String locale) =>
      switch (medicine.frequency) {
        MedicineFrequency.daily => l10n.freqEveryDay,
        MedicineFrequency.multiple => l10n.freqMultiple,
        MedicineFrequency.specificDays =>
          medicine.selectedDays.isEmpty
              ? l10n.freqSpecificDays
              : medicine.selectedDays
                    .map((d) => AppDateUtils.weekdayShort(d, locale))
                    .join(', '),
        MedicineFrequency.once =>
          medicine.onceDate == null
              ? l10n.freqOnce
              : '${l10n.freqOnce} — '
                    '${AppDateUtils.dateLabel(medicine.onceDate!, locale)}',
      };

  String _foodLabel(AppLocalizations l10n, FoodInstruction food) =>
      switch (food) {
        FoodInstruction.none => '',
        FoodInstruction.before => l10n.foodBefore,
        FoodInstruction.after => l10n.foodAfter,
        FoodInstruction.withFood => l10n.foodWith,
      };
}

class _IconLine extends StatelessWidget {
  const _IconLine({required this.icon, required this.text, this.maxLines = 2});

  final IconData icon;
  final String text;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme.onSurfaceVariant;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 16, color: c),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(color: c),
          ),
        ),
      ],
    );
  }
}
