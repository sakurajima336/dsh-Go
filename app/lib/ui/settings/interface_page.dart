// 界面: 精简模式 (which parts of the app show), which home the app opens to
// (原生 / 网页), the native start page, then everything about the
// web app — opening it once, its phone layout, and the display and sending
// preferences the official General settings keep on the host's engine (only
// the web app reads them; they were 通用设置).

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../desktop/platform.dart';
import '../../feel/feel.dart';
import '../../l10n/l10n.dart';
import '../../state/android_features.dart';
import '../../state/app_mode_state.dart';
import '../../state/engine_settings_state.dart';
import '../../state/quick_panel_state.dart';
import '../../state/settings_state.dart';
import '../burn_in/burn_in_guard_channel.dart';
import '../../state/slim_mode_state.dart';
import '../../state/table_tint_state.dart';
import '../../state/ui_mode_state.dart';
import '../engine_settings/namespace_copy.dart';
import '../modes/mode_switch.dart';
import '../engine_settings/schema_form.dart';
import '../shell/page_frame.dart';
import '../shell/quick_panel.dart';
import '../theme/app_icons.dart';
import '../theme/theme.dart';
import '../web/dsh_web_launcher.dart';
import 'quick_panel_items_sheet.dart';
import 'settings_widgets.dart';
import 'slim_mode_section.dart';

SchemaFieldSpec _field(String ns, String key) => SchemaFieldSpec(ns, [key], copy: copyOf(ns, [key]));

class InterfacePage extends ConsumerWidget {
  const InterfacePage({super.key});

  /// The web app's settings on the host's engine.
  static const namespaces = ['ui-settings', 'ui-chat', 'ui-conversation'];

  /// The new home takes over from the bottom of the stack (this page closes
  /// with the rest; the way back is the new home).
  static void choose(BuildContext context, WidgetRef ref, UiMode mode) {
    if (mode == ref.read(uiModeProvider).mode) return;
    Navigator.of(context, rootNavigator: true).popUntil((route) => route.isFirst);
    unawaited(ref.read(uiModeProvider.notifier).set(mode));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final mode = ref.watch(uiModeProvider.select((s) => s.mode));
    final settings = ref.watch(settingsProvider);
    final tableTint = ref.watch(tableTintProvider);
    final engine = ref.watch(engineSettingsProvider).value;
    final quickPanel = ref.watch(quickPanelProvider);
    final startup = ref.watch(appModeProvider.select((s) => s.startup));
    final modes = ref.watch(slimModeProvider.select((s) => s.modes));
    final os = ref.watch(operatingSystemProvider);
    final desktop = isDesktop;
    final sounds = os != 'ohos';
    return AppPage.list(
      title: l10n.hubSettingsInterface,
      children: [
        const SlimModeSection(),
        // Nothing to choose with 伙伴 and 酒馆 both put away.
        if (modes.length > 1)
          SettingsSection(
            title: l10n.modeSheetTitle,
            children: [
              SettingsSegmentTile<AppMode>(
                key: const ValueKey('interface-startup-mode'),
                title: l10n.modeStartup,
                segments: [for (final m in modes) PillSegment(m, appModeShortLabel(l10n, m))],
                selected: modes.contains(startup) ? startup : AppMode.work,
                // 工作 stands in for a mode put away: tapping it makes it the choice.
                onReselect: modes.contains(startup)
                    ? null
                    : (m) => unawaited(ref.read(appModeProvider.notifier).setStartup(m)),
                onChanged: (m) => unawaited(ref.read(appModeProvider.notifier).setStartup(m)),
              ),
            ],
          ),
        SettingsSection(
          title: l10n.hubInterfaceHome,
          spot: Spots.uiMode,
          children: [
            for (final m in UiMode.values)
              Semantics(
                checked: m == mode,
                inMutuallyExclusiveGroup: true,
                child: SettingsTile(
                  key: ValueKey('ui-mode-${m.name}'),
                  title: m.label,
                  subtitle: m == UiMode.web ? l10n.hubInterfaceWebHint : null,
                  trailing: SizedBox.square(
                    dimension: 32,
                    child: Icon(m == mode ? AppIcons.radioOn : AppIcons.radioOff, size: 24),
                  ),
                  onTap: () => choose(context, ref, m),
                ),
              ),
          ],
        ),
        SettingsSection(
          title: l10n.hubStartPage,
          children: [
            SettingsSwitchTile(
              spot: Spots.chatSuggestions,
              subtitle: l10n.hubChatSuggestionsHint,
              value: settings.chatSuggestions,
              onChanged: (v) => unawaited(ref.read(settingsProvider.notifier).setChatSuggestions(v)),
            ),
          ],
        ),
        SettingsSection(
          title: l10n.commonWeb,
          spot: Spots.webApp,
          children: [
            SettingsTile(
              spot: Spots.openWeb,
              // The active host's DSH Web; in 网页模式 it is the home underneath.
              onTap: () => mode == UiMode.web
                  ? Navigator.of(context, rootNavigator: true).popUntil((route) => route.isFirst)
                  : openDshWeb(context, ref),
            ),
            if (!desktop)
              SettingsSwitchTile(
                spot: Spots.webPhoneLayout,
                subtitle: l10n.hubSettingsWebPhoneLayoutHint,
                value: settings.webPhoneLayout,
                onChanged: (v) => unawaited(ref.read(settingsProvider.notifier).setWebPhoneLayout(v)),
              ),
          ],
        ),
        SettingsSection(
          title: l10n.hubSettingsChat,
          children: [
            SettingsSwitchTile(
              spot: Spots.hardwareEnterSends,
              title: desktop ? l10n.desktopEnterSends : null,
              subtitle: desktop ? l10n.desktopEnterSendsHint : l10n.hubHardwareEnterSendsHint,
              value: settings.hardwareEnterSends,
              onChanged: (v) => unawaited(ref.read(settingsProvider.notifier).setHardwareEnterSends(v)),
            ),
          ],
        ),
        ValueListenableBuilder(
          valueListenable: Feel.prefs,
          builder: (context, feel, _) => SettingsSection(
            title: desktop ? l10n.desktopSoundsSection : l10n.feelSection,
            children: [
              if (!desktop) ...[
                SettingsSwitchTile(
                  spot: Spots.feelHaptics,
                  subtitle: l10n.feelHapticsHint,
                  value: feel.haptics,
                  onChanged: (v) {
                    unawaited(Feel.set(feel.copyWith(haptics: v)));
                    // The tile's own tick came while they were still off (its sound was heard).
                    if (v) Feel.haptic(Haptic.on);
                  },
                ),
                // A rotor motor plays none of the faint, quick beats: say why the row is off.
                ValueListenableBuilder<bool>(
                  valueListenable: Feel.fineMotor,
                  builder: (context, fine, _) => SettingsSwitchTile(
                    spot: Spots.feelStreamHaptics,
                    subtitle: fine ? l10n.feelStreamHapticsHint : l10n.feelStreamHapticsCoarse,
                    value: feel.haptics && feel.streamHaptics && fine,
                    onChanged: feel.haptics && fine
                        ? (v) => unawaited(Feel.set(feel.copyWith(streamHaptics: v)))
                        : null,
                  ),
                ),
              ],
              // HarmonyOS has no player for them yet.
              if (sounds) ...[
                SettingsSwitchTile(
                  spot: Spots.feelSounds,
                  // Android's play on the media stream, iOS's are system sounds (lib/feel/feel.dart).
                  subtitle: desktop
                      ? l10n.desktopFeelSoundsHint
                      : os == 'ios'
                      ? l10n.feelSoundsHintIos
                      : l10n.feelSoundsHint,
                  value: feel.sounds,
                  onChanged: (v) {
                    unawaited(Feel.set(feel.copyWith(sounds: v)));
                    // The tile's own sound came while they were still off (heard if they are loaded).
                    if (v) Feel.cue(Cue.on);
                  },
                ),
                SettingsSwitchTile(
                  spot: Spots.feelLaunchSound,
                  subtitle: l10n.feelLaunchSoundHint,
                  value: feel.sounds && feel.launchSound,
                  onChanged: feel.sounds ? (v) => unawaited(Feel.set(feel.copyWith(launchSound: v))) : null,
                ),
              ],
            ],
          ),
        ),
        if (!desktop)
          SettingsSection(
            title: l10n.hubQuickPanel,
            spot: Spots.quickPanel,
            children: [
              SettingsSwitchTile(
                key: const ValueKey('quick-panel-swipe'),
                title: l10n.hubQuickPanelSwipe,
                subtitle: l10n.hubQuickPanelSwipeHint,
                value: quickPanel.swipe,
                onChanged: (v) => unawaited(ref.read(quickPanelProvider.notifier).setSwipe(v)),
              ),
              SettingsTile(
                key: const ValueKey('quick-panel-items'),
                title: l10n.hubQuickPanelItems,
                subtitle: quickPanel.items.isEmpty
                    ? l10n.hubQuickPanelItemsNone
                    : quickPanel.items.map((d) => d.label(l10n)).join(l10n.shellListSeparator),
                onTap: () => unawaited(showQuickPanelItems(context)),
              ),
            ],
          ),
        SettingsSection(
          title: l10n.hubBurnInGuard,
          spot: Spots.burnInGuard,
          children: [
            SettingsSwitchTile(
              title: l10n.hubBurnInGuard,
              subtitle: l10n.hubBurnInGuardHint,
              value: settings.burnInGuard,
              onChanged: (v) => unawaited(ref.read(settingsProvider.notifier).setBurnInGuard(v)),
            ),
            if (settings.burnInGuard) ...[
              const _BurnInOverlayTile(),
              SettingsSwitchTile(
                title: l10n.hubBurnInGuardMove,
                subtitle: l10n.hubBurnInGuardMoveHint,
                value: settings.burnInGuardMove,
                onChanged: (v) => unawaited(ref.read(settingsProvider.notifier).setBurnInGuardMove(v)),
              ),
              if (settings.burnInGuardMove)
                for (final mode in BurnInGuardMode.values)
                  Semantics(
                    checked: mode == settings.burnInGuardMode,
                    inMutuallyExclusiveGroup: true,
                    child: SettingsTile(
                      key: ValueKey('burn-in-guard-${mode.name}'),
                      title: switch (mode) {
                        BurnInGuardMode.spots => l10n.hubBurnInGuardSpots,
                        BurnInGuardMode.bounce => l10n.hubBurnInGuardBounce,
                      },
                      subtitle: switch (mode) {
                        BurnInGuardMode.spots => l10n.hubBurnInGuardSpotsHint,
                        BurnInGuardMode.bounce => l10n.hubBurnInGuardBounceHint,
                      },
                      trailing: Icon(
                        mode == settings.burnInGuardMode ? AppIcons.radioOn : AppIcons.radioOff,
                        size: 24,
                        color: mode == settings.burnInGuardMode ? Theme.of(context).colorScheme.primary : null,
                      ),
                      onTap: () => unawaited(ref.read(settingsProvider.notifier).setBurnInGuardMode(mode)),
                    ),
                  ),
              if (settings.burnInGuardMove && settings.burnInGuardMode == BurnInGuardMode.bounce)
                _BurnInSpeedRow(
                  speed: settings.burnInGuardSpeed,
                  onChanged: (v) => unawaited(ref.read(settingsProvider.notifier).setBurnInGuardSpeed(v)),
                ),
            ],
          ],
        ),
        SettingsSection(
          title: l10n.hubTableTint,
          spot: Spots.tableTint,
          children: [
            for (final tint in TableTint.values)
              Semantics(
                checked: tint == tableTint,
                inMutuallyExclusiveGroup: true,
                child: SettingsTile(
                  key: ValueKey('table-tint-${tint.name}'),
                  title: switch (tint) {
                    TableTint.follow => l10n.hubTableTintFollow,
                    TableTint.fill => l10n.hubTableTintFill,
                    TableTint.none => l10n.hubTableTintNone,
                  },
                  subtitle: switch (tint) {
                    TableTint.follow => l10n.hubTableTintFollowHint,
                    TableTint.fill => l10n.hubTableTintFillHint,
                    TableTint.none => l10n.hubTableTintNoneHint,
                  },
                  // 一眼看出这一档长什么样：缩略图和正文表格同一套配色。
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _TableTintPreview(tint: tint, selected: tint == tableTint),
                      const SizedBox(width: 10),
                      Icon(
                        tint == tableTint ? AppIcons.radioOn : AppIcons.radioOff,
                        size: 24,
                        color: tint == tableTint ? Theme.of(context).colorScheme.primary : null,
                      ),
                    ],
                  ),
                  onTap: () => unawaited(ref.read(tableTintProvider.notifier).set(tint)),
                ),
              ),
          ],
        ),
        // The host's own: only once it has said what it keeps.
        if (engine != null && namespaces.any(engine.served))
          ...schemaFormGroups([
            SchemaFormSection(
              title: l10n.engineGeneralWebDisplay,
              footer: l10n.engineGeneralWebOnlyHint,
              fields: [
                _field('ui-settings', 'enabled'),
                _field('ui-chat', 'transcriptView'),
                _field('ui-chat', 'collapseTiming'),
                _field('ui-chat', 'foldedReplies'),
                _field('ui-chat', 'performanceUsage'),
              ],
            ),
            SchemaFormSection(
              title: l10n.engineGeneralWebSending,
              footer: l10n.engineGeneralWebOnlyHint,
              fields: [
                _field('ui-conversation', 'busyEnter'),
                _field('ui-chat', 'linkOpening'),
                _field('ui-conversation', 'maxConcurrentFileUploads'),
              ],
            ),
          ], settings: engine),
      ],
    );
  }
}

/// 表格底色每档的迷你示意：两列三行，表头一档、隔行一档，和正文表格
/// 用同一套颜色，深浅主题都对得上。
class _TableTintPreview extends StatelessWidget {
  const _TableTintPreview({required this.tint, required this.selected});

  final TableTint tint;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dsh = DshColors.of(context);
    return SizedBox(
      width: 58,
      height: 38,
      child: CustomPaint(
        painter: _TableTintPainter(
          header: tint == TableTint.none ? null : dsh.codeWellHeader,
          stripe: tint == TableTint.fill ? colors.onSurface.withValues(alpha: 0.05) : null,
          line: colors.outlineVariant,
          border: selected ? colors.primary : colors.outlineVariant,
          borderWidth: selected ? 1.4 : 0.8,
        ),
      ),
    );
  }
}

class _TableTintPainter extends CustomPainter {
  const _TableTintPainter({
    required this.header,
    required this.stripe,
    required this.line,
    required this.border,
    required this.borderWidth,
  });

  final Color? header;
  final Color? stripe;
  final Color line;
  final Color border;
  final double borderWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final row = size.height / 3;
    final outline = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(5));

    // 填充和网格都裁进圆角里，和修好之后的正文表格一个规矩。
    canvas.save();
    canvas.clipRRect(outline);
    final fill = Paint();
    if (header != null) {
      canvas.drawRect(Rect.fromLTWH(0, 0, size.width, row), fill..color = header!);
    }
    if (stripe != null) {
      canvas.drawRect(Rect.fromLTWH(0, row * 2, size.width, row), fill..color = stripe!);
    }
    final grid = Paint()
      ..color = line
      ..strokeWidth = 0.7
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()
        ..moveTo(size.width / 2, 0)
        ..lineTo(size.width / 2, size.height)
        ..moveTo(0, row)
        ..lineTo(size.width, row)
        ..moveTo(0, row * 2)
        ..lineTo(size.width, row * 2),
      grid,
    );
    canvas.restore();

    canvas.drawRRect(
      outline,
      Paint()
        ..color = border
        ..strokeWidth = borderWidth
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_TableTintPainter old) =>
      old.header != header ||
      old.stripe != stripe ||
      old.line != line ||
      old.border != border ||
      old.borderWidth != borderWidth;
}

/// 悬浮窗权限行：Android 上没授予「显示在其他应用上层」时才出现，
/// 点了去系统设置页授予；从设置页回来（resumed）会重新检查。
class _BurnInOverlayTile extends StatefulWidget {
  const _BurnInOverlayTile();

  @override
  State<_BurnInOverlayTile> createState() => _BurnInOverlayTileState();
}

class _BurnInOverlayTileState extends State<_BurnInOverlayTile> with WidgetsBindingObserver {
  // 先按已授予处理，查清之前不闪这一行。
  bool _granted = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_check());
  }

  Future<void> _check() async {
    final granted = await BurnInGuardChannel.canDraw();
    if (mounted && granted != _granted) setState(() => _granted = granted);
  }

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.android || _granted) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    return SettingsTile(
      title: l10n.hubBurnInGuardOverlay,
      subtitle: l10n.hubBurnInGuardOverlayHint,
      onTap: () => unawaited(BurnInGuardChannel.openPermissionSettings()),
    );
  }
}

/// 弹跳速度滑块行（0.5×–2.5×，0.25 一档），样子对齐设置里的其他滑块行。
class _BurnInSpeedRow extends StatelessWidget {
  const _BurnInSpeedRow({required this.speed, required this.onChanged});

  final double speed;
  final ValueChanged<double> onChanged;

  static double snap(double v) => (v * 4).round() / 4;

  static String label(double v) {
    final s = v.toStringAsFixed(2);
    return '${s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '')}×';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final v = speed.clamp(0.5, 2.5).toDouble();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(child: Text(l10n.hubBurnInGuardSpeed, style: theme.textTheme.titleMedium)),
              const SizedBox(width: 12),
              Text(label(v), style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
            ],
          ),
          const SizedBox(height: 10),
          Slider(
            value: v,
            min: 0.5,
            max: 2.5,
            padding: EdgeInsets.zero,
            activeColor: scheme.onSurfaceVariant,
            inactiveColor: scheme.onSurface.withValues(alpha: 0.1),
            semanticFormatterCallback: label,
            onChanged: (raw) {
              final next = snap(raw);
              if (next == snap(v)) return;
              HapticFeedback.selectionClick();
              onChanged(next);
            },
          ),
        ],
      ),
    );
  }
}
