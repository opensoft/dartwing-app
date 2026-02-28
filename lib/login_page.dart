import 'dart:async';
import 'dart:io';

import 'package:dart_wing_mobile/dart_wing_apps_routers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get_it/get_it.dart';
import 'package:loading_overlay/loading_overlay.dart';
import 'package:upgrader/upgrader.dart';

import 'dart_wing/core/app_state.dart';
import 'dart_wing/core/auth/i_auth_service.dart';
import 'dart_wing/core/auth/keycloak_auth_service.dart';
import 'dart_wing/core/custom_exceptions.dart';
import 'dart_wing/core/logging/i_logger.dart';
import 'dart_wing/gui/notification.dart';
import 'dart_wing/gui/theme/dartwing_theme.dart';
import 'dart_wing/gui/widgets/base_scaffold.dart';
import 'dart_wing/network/dart_wing/data/user.dart';
import 'dart_wing/network/interfaces/i_dart_wing_api.dart';
import 'dart_wing/network/network_service.dart';

// Gateway preset enum
enum GatewayPreset {
  production,
  qa,
  local,
  custom,
}

class LoginPage extends StatefulWidget {
  const LoginPage({Key? key}) : super(key: key);

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with WidgetsBindingObserver {
  bool _loadingOverlayEnabled = false;
  bool _hasLoadedSession = false;
  StreamSubscription<bool>? _authSubscription;
  bool _isUpdatingSession = false;

  final bool _isDebugMode = !bool.fromEnvironment('dart.vm.product');
  GatewayPreset _selectedPreset = GatewayPreset.local;

  IAuthService get _authService => GetIt.I<IAuthService>();
  KeycloakAuthService get _keycloakAuth => _authService as KeycloakAuthService;
  AppState get _appState => GetIt.I<AppState>();
  ILogger get _logger => GetIt.I<ILogger>();
  NetworkService get _networkService => GetIt.I<NetworkService>();

  Future<bool> _logout() {
    if (kIsWeb) {
      return Future.value(false);
    }
    _hasLoadedSession = false;
    _networkService.dartWingRestClient.token = "";
    _networkService.frappeRestClient.token = "";
    return _authService.logout();
  }

  Future<bool> _login() async {
    if (kIsWeb) {
      return false;
    }

    _logger.info(
      'DEBUG: _login called, isDebugMode=$_isDebugMode',
    );

    setState(() {
      _loadingOverlayEnabled = true;
    });
    _hasLoadedSession = false;
    final success = await _authService.login();
    if (!success && mounted) {
      setState(() {
        _loadingOverlayEnabled = false;
      });
    }
    return success;
  }

  Future<bool> _goToHomePage() {
    return Navigator.of(context)
        .pushNamed(DartWingAppsRouters.homePage, arguments: "")
        .then((value) {
          return _logout();
        })
        .then((_) {
          setState(() {
            _loadingOverlayEnabled = false;
          });
          return true;
        })
        .catchError((e) {
          setState(() {
            _loadingOverlayEnabled = false;
          });
          showWarningNotification(context, e.toString());
          return false;
        });
  }

  Future<bool> _updateTokenAndUserInfo() async {
    if (_isUpdatingSession) {
      return true;
    }
    _isUpdatingSession = true;
    setState(() {
      _loadingOverlayEnabled = true;
    });
    try {
      Map<String, dynamic>? userInfo =
          await _authService.getUserInfo() ?? _authService.idClaims;

      _appState.applicationInfo.username =
          userInfo != null && userInfo.containsKey('name')
          ? userInfo['name'] as String
          : userInfo != null && userInfo.containsKey('preferred_username')
          ? userInfo['preferred_username'] as String
          : '';
      _appState.applicationInfo.userEmail =
          userInfo != null && userInfo.containsKey('email')
          ? userInfo['email'] as String
          : '';

      String userId = _appState.applicationInfo.userEmail;
      if (userId.isEmpty && _appState.applicationInfo.username.isNotEmpty) {
        userId = _appState.applicationInfo.username
            .replaceAll(' ', '.')
            .toLowerCase();
      }
      _appState.applicationInfo.deviceId =
          "${kIsWeb ? "web" : Platform.operatingSystem.toLowerCase()}-$userId";

      await _networkService.init(token: _authService.accessToken);

      if (_authService.accessToken != null) {
        _logger.info("Token ${_authService.accessToken}");
      }
      if (_authService.accessTokenExpiration != null) {
        _logger.info(
          "New Token expires in ${_authService.accessTokenExpiration}",
        );
      }

      User user;
      try {
        user = await GetIt.I<IDartWingApi>().fetchUser();
      } catch (_) {
        user = await _launchUserProfileSetup();
      }

      _appState.user = user;
      _hasLoadedSession = true;

      if (!mounted) {
        return true;
      }

      setState(() {
        _loadingOverlayEnabled = false;
      });

      if ((ModalRoute.of(context)?.isCurrent ?? false) &&
          user.email.isNotEmpty) {
        await _goToHomePage();
      }
      return true;
    } catch (e) {
      _hasLoadedSession = false;
      if (!mounted) {
        return false;
      }
      setState(() {
        _loadingOverlayEnabled = false;
      });
      if ((e is! CancelLoginException) && (e is! PlatformException)) {
        showWarningNotification(context, e.toString());
      }
      if (ModalRoute.of(context)?.isCurrent ?? false) {
        setState(() {});
      }
      return false;
    } finally {
      _isUpdatingSession = false;
    }
  }

  Future<User> _launchUserProfileSetup() async {
    if (!mounted) {
      return _appState.user;
    }
    final result = await Navigator.of(
      context,
    ).pushNamed(DartWingAppsRouters.addUserInfoPage);
    if (result is User) {
      return result;
    }
    return _appState.user;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _networkService.init(token: _authService.accessToken);

    _authSubscription = _authService.authenticationStream
        .listen((success) {
          if (!success ||
              _authService.accessToken == null ||
              _authService.accessToken!.isEmpty) {
            return;
          }
          _handleAuthenticatedEvent();
        });

    _authService.onError = (message, error, stackTrace) {
      _logger.warning(message);
      if (!mounted) {
        return;
      }
      setState(() {
        _loadingOverlayEnabled = false;
      });
    };

    if (_isDebugMode) {
      // Gateway loading would go here if needed
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bootstrapSession();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<void> _bootstrapSession() async {
    if (_isDebugMode) {
      return;
    }

    if (_authService.accessToken != null && !_hasLoadedSession) {
      await _updateTokenAndUserInfo();
    }
  }

  void _updateRestClientsToken() {
    final token = _authService.accessToken;
    if (token != null && token.isNotEmpty) {
      _networkService.dartWingRestClient.token = token;
      _networkService.frappeRestClient.token = token;
    }
  }

  Future<void> _handleAuthenticatedEvent() async {
    _updateRestClientsToken();
    if (_hasLoadedSession) {
      if (_authService.accessToken != null) {
        _logger.info("Refreshed token ${_authService.accessToken}");
      }
      if (_authService.accessTokenExpiration != null) {
        _logger.info(
          "Token now expires in ${_authService.accessTokenExpiration}",
        );
      }
      return;
    }
    await _updateTokenAndUserInfo();
  }

  @override
  Widget build(BuildContext context) {
    return UpgradeAlert(
      child: BaseScaffold(
        loadingOverlayEnabled: _loadingOverlayEnabled,
        enableKeyboardListener: false,
        body: Column(
          children: [
            Visibility(
              visible: _appState.qaModeEnabled,
              child: const SizedBox(
                child: Text(
                  'QA',
                  style: TextStyle(fontSize: 30, color: Colors.red),
                ),
              ),
            ),
            const SizedBox(height: 20),
            SvgPicture.asset(
              'lib/dart_wing/gui/images/dart_wing_icon.svg',
              alignment: Alignment.center,
              height: 120,
            ),
            const SizedBox(height: 20),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange[200],
                  minimumSize: const Size(160, 50),
                ),
                onPressed: () {
                  _login();
                },
                child: const Text("Login", style: TextStyle(fontSize: 18)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(15),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Text(
                  _appState.applicationInfo.version,
                  style: const TextStyle(fontSize: 18, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
