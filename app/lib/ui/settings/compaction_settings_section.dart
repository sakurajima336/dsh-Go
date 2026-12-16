// 上下文压缩 (个性化): the model and thinking level manual/automatic
// compaction summarizes with, on this phone's engine. Stored as app
// preferences and mirrored into the guest `compaction-settings.json` the
// fork's compaction patch reads at compaction time.

import 'dart:async';

import 'package:dsh_client/dsh_client.dart' hide SettingsSection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../../state/models_state.dart';
import '../../state/settings_state.dart';
import '../chat/model_sheet.dart';
import '../common/app_sheet.dart';
import '../common/list_page_row.dart';
import '../theme/app_icons.dart';
import 'settings_widgets.dart';

/// Effort choices in order: follow the conversation, off, then levels.
const compactionEfforts = ['follow', 'off', 'minimal', 'low', 'medium', 'high', 'xhigh', 'max'];

String compactionEffortLabel(BuildContext context, String effort) =>
    effort == 'follow' ? context.l10n.hubCompactionEffortFollow : effortLabel(effort);

class CompactionSettingsSection extends ConsumerWidget {
  const CompactionSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final settings = ref.watch(settingsProvider);
    final catalog = ref.watch(currentModelCatalogProvider);
    final following = settings.compactionProvider.isEmpty || settings.compactionModel.isEmpty;
    final modelName = following
        ? l10n.hubCompactionModelFollow
        : shortModelName(
            findModel(
                  catalog,
                  ModelSelection(provider: settings.compactionProvider, model: settings.compactionModel),
                )?.name ??
                '${settings.compactionProvider} / ${settings.compactionModel}',
          );
    return SettingsSection(
      title: l10n.hubCompactionSection,
      footer: Text(l10n.hubCompactionHint),
      children: [
        SettingsTile(
          spot: Spots.compactionModel,
          subtitle: modelName,
          onTap: () => unawaited(_pickModel(context, ref)),
        ),
        SettingsTile(
          spot: Spots.compactionEffort,
          subtitle: compactionEffortLabel(context, settings.compactionEffort),
          onTap: () => unawaited(_pickEffort(context, ref)),
        ),
      ],
    );
  }

  Future<void> _pickModel(BuildContext context, WidgetRef ref) async {
    final settings = ref.read(settingsProvider);
    final following = settings.compactionProvider.isEmpty || settings.compactionModel.isEmpty;
    final choice = await showAppSheet<String>(
      context,
      builder: (context) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(context.l10n.hubCompactionModel),
            SheetGroup(
              children: [
                _ChoiceRow(
                  title: context.l10n.hubCompactionModelFollow,
                  selected: following,
                  onTap: () => Navigator.pop(context, 'follow'),
                ),
                _ChoiceRow(
                  title: context.l10n.viewModelSelect,
                  selected: false,
                  onTap: () => Navigator.pop(context, 'pick'),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (!context.mounted || choice == null) return;
    final notifier = ref.read(settingsProvider.notifier);
    if (choice == 'follow') {
      await notifier.setCompactionModel('', '');
      return;
    }
    ModelSelection? picked;
    await showModelSheet(
      context,
      current: following
          ? null
          : ModelSelection(provider: settings.compactionProvider, model: settings.compactionModel),
      confirmSelection: true,
      onSelected: (selection) => picked = selection,
    );
    if (picked case final selection?) {
      await notifier.setCompactionModel(selection.provider, selection.model);
    }
  }

  Future<void> _pickEffort(BuildContext context, WidgetRef ref) async {
    final current = ref.read(settingsProvider).compactionEffort;
    final picked = await showAppSheet<String>(
      context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(context.l10n.hubCompactionEffort),
            SheetGroup(
              children: [
                for (final effort in compactionEfforts)
                  _ChoiceRow(
                    title: compactionEffortLabel(context, effort),
                    selected: effort == current,
                    onTap: () => Navigator.pop(context, effort),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (picked != null) await ref.read(settingsProvider.notifier).setCompactionEffort(picked);
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({required this.title, required this.selected, required this.onTap});

  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListPageRow(
      title: title,
      trailing: selected ? const Icon(AppIcons.selected, size: 20) : null,
      onTap: onTap,
    );
  }
}
