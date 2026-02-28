import 'dart:async';

import 'package:dart_wing_mobile/dart_wing_apps_routers.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'dart_wing/core/app_state.dart';
import 'dart_wing/core/auth/auth_config.dart';
import 'dart_wing/core/auth/i_auth_service.dart';
import 'dart_wing/core/auth/keycloak_auth_service.dart';
import 'dart_wing/core/di/service_locator.dart';
import 'dart_wing/core/logging/i_logger.dart';
import 'dart_wing/core/persistent_storage.dart';
import 'dart_wing/gui/theme/dartwing_theme.dart';
import 'dart_wing/network/network_service.dart';
import 'dart_wing/network/paper_trail.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

const keycloakAuthConfig = AuthConfig(
  issuer: 'https://qa.keycloak.tech-corps.com/realms/DartWing',
  clientId: 'dartwingmobile',
  redirectUri: 'com.opensoft.dartwing://login-callback',
  postLogoutRedirectUri: 'com.opensoft.dartwing://login-callback',
  scopes: <String>['openid', 'profile', 'email', 'offline_access'],
);

Future<void> main() async {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    // Register auth service in DI before framework init
    final getIt = GetIt.I;
    getIt.registerSingleton<IAuthService>(
      KeycloakAuthService(config: keycloakAuthConfig),
    );

    // Initialize framework DI (AppState, ILogger, NetworkService, etc.)
    DartwingServiceLocator.init();

    try {
      await getIt<IAuthService>().initialize();
    } catch (error, stackTrace) {
      getIt<ILogger>().warning('Auth init failed: $error');
      debugPrint('Auth init failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }

    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
      ),
    );

    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    await EasyLocalization.ensureInitialized();

    await SentryFlutter.init(
    (options) {
      options.dsn = 'https://f1cdc172a791f976c197b2da752313a5@o4510245301583872.ingest.us.sentry.io/4510245303222272';
      options.sendDefaultPii = true;
      options.enableLogs = true;
      options.tracesSampleRate = 1.0;
      options.profilesSampleRate = 1.0;
      options.replay.sessionSampleRate = 0.1;
      options.replay.onErrorSampleRate = 1.0;
    },
    appRunner: () => runApp(SentryWidget(child:
      EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('de')],
        path: 'lib/dart_wing/localization',
        useFallbackTranslations: true,
        fallbackLocale: const Locale('en'),
        child: const MyApp(),
      ),
    )),
  );
  await Sentry.captureException(StateError('This is a sample exception.'));
  }, (e, s) => PaperTrailClient.sendWarningMessageToPaperTrail(e.toString()));

  final appState = GetIt.I<AppState>();
  appState.applicationInfo.appName = 'DartWing-Mobile';

  PackageInfo.fromPlatform()
      .then((PackageInfo packageInfo) {
        appState.applicationInfo.version = packageInfo.version;
        GetIt.I<NetworkService>().qaModeEnabled = !bool.fromEnvironment('dart.vm.product');

        return PersistentStorage.getAppId();
      })
      .then((appId) {
        if (appId.isEmpty) {
          appId = DateFormat('yyMMddhhmmSSS').format(DateTime.now());
          PersistentStorage.saveAppId(appId);
        }
        appState.applicationInfo.appId = appId;
      });
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: GetIt.I<AppState>().applicationInfo.appName,
      initialRoute: DartWingAppsRouters.loginPage,
      onGenerateRoute: DartWingAppsRouters().generateRouters,
      localizationsDelegates: context.localizationDelegates,
      supportedLocales: context.supportedLocales,
      locale: context.locale,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        extensions: const <ThemeExtension>[
          DartwingTheme.defaultTheme,
        ],
      ),
    );
  }
}
