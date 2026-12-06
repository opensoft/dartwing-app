// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:dart_wing_mobile/gateway_config.dart';
import 'package:dart_wing_mobile/main.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _TestAssetLoader extends AssetLoader {
  const _TestAssetLoader();

  @override
  Future<Map<String, dynamic>> load(String fullPath, Locale locale) async {
    return const <String, dynamic>{};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('supports presets and custom gateways when probes fail', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 600);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await http.runWithClient(() async {
      await tester.pumpWidget(
        EasyLocalization(
          supportedLocales: const [Locale('en'), Locale('de')],
          path: 'lib/dart_wing/localization',
          fallbackLocale: const Locale('en'),
          useFallbackTranslations: true,
          saveLocale: false,
          assetLoader: const _TestAssetLoader(),
          child: const MyApp(),
        ),
      );
      await tester.pumpAndSettle();
    }, () => MockClient((_) async => http.Response('', 503)));

    expect(find.text('Gateway Environment'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Login'), findsOneWidget);
    expect(tester.takeException(), isNull);

    for (final name in ['Production', 'QA']) {
      final preset = find.widgetWithText(ElevatedButton, name);
      expect(tester.widget<ElevatedButton>(preset).onPressed, isNotNull);
      await tester.ensureVisible(preset);
      await tester.tap(preset);
      await tester.pumpAndSettle();
    }

    final custom = find.widgetWithText(ElevatedButton, 'Custom');
    await tester.ensureVisible(custom);
    await tester.tap(custom);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final selectors = find.byType(DropdownButtonFormField<GatewayConfig>);
    expect(selectors, findsNWidgets(3));
    await tester.ensureVisible(selectors.first);
    await tester.tap(selectors.first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Production').last);
    await tester.pumpAndSettle();

    expect(
      tester.state<FormFieldState<GatewayConfig>>(selectors.first).value?.name,
      'Production',
    );
    expect(
      tester.state<FormFieldState<GatewayConfig>>(selectors.at(1)).value?.name,
      'QA',
    );
    expect(tester.takeException(), isNull);
  });
}
