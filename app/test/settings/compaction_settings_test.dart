import 'dart:convert';

import 'package:dsh_app/runtime/runtime_state.dart';
import 'package:dsh_app/share_code/guest_fs.dart';
import 'package:dsh_app/state/hosts_state.dart';
import 'package:dsh_app/state/settings_state.dart';
import 'package:dsh_app/ui/settings/personalization_page.dart';
import 'package:dsh_app/ui/settings/settings_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../phone/support.dart' show FixedActiveHost;
import '../share_code/support/fake_engine.dart' show tempGuest;
import '../shell/golden_harness.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('writeCompactionSettings writes the guest JSON the engine patch reads', () {
    final fs = tempGuest();
    addTearDown(() => fs.root.parent.deleteSync(recursive: true));
    fs.writeCompactionSettings(provider: 'prov-a', model: 'model-b', reasoningEffort: 'low');
    final decoded = jsonDecode(fs.file(GuestFs.compactionSettings).readAsStringSync());
    expect(decoded, {'provider': 'prov-a', 'model': 'model-b', 'reasoningEffort': 'low'});
    fs.writeCompactionSettings(provider: '', model: '', reasoningEffort: 'follow');
    expect(jsonDecode(fs.file(GuestFs.compactionSettings).readAsStringSync()), {
      'provider': '',
      'model': '',
      'reasoningEffort': 'follow',
    });
  });

  testWidgets('个性化 › 上下文压缩 defaults to follow and picks an effort', (tester) async {
    final fs = tempGuest();
    addTearDown(() => fs.root.parent.deleteSync(recursive: true));
    usePhoneSurface(tester);
    await tester.pumpWidget(
      goldenApp(
        home: const PersonalizationPage(),
        brightness: Brightness.light,
        overrides: [
          activeHostProvider.overrideWith(() => FixedActiveHost(HostRef.local)),
          localRuntimeProvider.overrideWith(
            () => FakeRuntime(const LocalRuntimeState(loaded: true, status: runningStatus)),
          ),
          settingsProvider.overrideWith(() => FakeSettings(const AppSettings(loaded: true))),
          guestFsProvider.overrideWith((ref) async => fs),
        ],
      ),
    );
    await tester.pumpAndSettle();
    final modelTile = find.widgetWithText(SettingsTile, '压缩模型');
    final effortTile = find.widgetWithText(SettingsTile, '压缩思考');
    expect(modelTile, findsOneWidget);
    expect(tester.widget<SettingsTile>(modelTile).subtitle, '跟随对话模型');
    expect(tester.widget<SettingsTile>(effortTile).subtitle, '跟随对话');

    await tester.ensureVisible(effortTile);
    await tester.pumpAndSettle();
    await tester.tap(effortTile);
    await tester.pumpAndSettle();
    await tester.tap(find.text('低'));
    await tester.pumpAndSettle();
    expect(tester.widget<SettingsTile>(find.widgetWithText(SettingsTile, '压缩思考')).subtitle, '低');
  });
}
