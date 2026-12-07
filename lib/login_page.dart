import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:dart_wing_mobile/dart_wing_apps_routers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/svg.dart';
import 'package:loading_overlay/loading_overlay.dart';
import 'package:upgrader/upgrader.dart';

import 'dart_wing/core/custom_exceptions.dart';
import 'dart_wing/core/globals.dart';
import 'dart_wing/gui/notification.dart';
import 'dart_wing/gui/widgets/base_colors.dart';
import 'dart_wing/network/dart_wing/data/user.dart';
import 'dart_wing/network/network_clients.dart';
import 'dart_wing/network/paper_trail.dart';
import 'dart_wing_mobile_global.dart';
import 'dartwing_healthcare_api.dart';
import 'gateway_config.dart';

// Gateway preset enum
enum GatewayPreset { production, qa, local, custom }

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with WidgetsBindingObserver {
  bool _loadingOverlayEnabled = false;
  bool _hasLoadedSession = false;
  StreamSubscription<bool>? _authSubscription;
  bool _isUpdatingSession = false;

  // Gateway selection state
  List<GatewayConfig> _availableGateways = [];
  GatewayConfig? _selectedKeycloakGateway;
  GatewayConfig? _selectedDartWingGateway;
  GatewayConfig? _selectedHealthcareGateway;
  GatewayConfig? _activeGateway;
  final bool _isDebugMode = !bool.fromEnvironment('dart.vm.product');
  bool _isLoadingGateways = true;
  GatewayPreset _selectedPreset = GatewayPreset.local;

  // Gateway availability
  bool _isProductionAvailable = false;
  bool _isQAAvailable = false;
  bool _isLocalAvailable = false;

  Future<bool> _logout() {
    if (kIsWeb) {
      return Future.value(false); // TODO: ADDWEB
    }
    _hasLoadedSession = false;
    NetworkClients.dartWingRestClient.token = "";
    NetworkClients.frappeRestClient.token = "";
    return DartWingAppGlobals.authService.logout();
  }

  Future<bool> _login() async {
    if (kIsWeb) {
      return false; // TODO: ADDWEB
    }

    PaperTrailClient.sendInfoMessageToPaperTrail(
      'DEBUG: _login called, isDebugMode=$_isDebugMode, '
      'keycloak=${_selectedKeycloakGateway?.name}, '
      'dartwing=${_selectedDartWingGateway?.name}, '
      'healthcare=${_selectedHealthcareGateway?.name}',
    );

    // Apply selected gateways before login (debug mode only)
    if (_isDebugMode &&
        _selectedKeycloakGateway != null &&
        _selectedDartWingGateway != null &&
        _selectedHealthcareGateway != null) {
      PaperTrailClient.sendInfoMessageToPaperTrail(
        'DEBUG: Applying gateway selection: Keycloak URL=${_selectedKeycloakGateway!.keycloakUrl}',
      );

      // Update auth service with selected Keycloak gateway
      final keycloak = _selectedKeycloakGateway!.keycloakUrl;
      final healthcare = _selectedHealthcareGateway!.healthcareUrl;
      final auth = DartWingAppGlobals.authService;
      final scopes = auth.config.scopes
          .where((scope) => scope != dartwingQaHealthcareScope)
          .toList();
      if (keycloak == dartwingQaKeycloakIssuer &&
          healthcare == dartwingQaHealthcareUrl) {
        scopes.add(dartwingQaHealthcareScope);
      }
      auth.updateAuthConfig(
        auth.config.copyWith(issuer: keycloak, scopes: scopes),
      );

      // Create a composite gateway config combining all selections
      _activeGateway = GatewayConfig(
        name: 'Custom',
        keycloakUrl: _selectedKeycloakGateway!.keycloakUrl,
        dartWingUrl: _selectedDartWingGateway!.dartWingUrl,
        healthcareUrl: _selectedHealthcareGateway!.healthcareUrl,
      );

      PaperTrailClient.sendInfoMessageToPaperTrail(
        'Login using gateways: Keycloak=${_selectedKeycloakGateway!.name}, '
        'DartWing=${_selectedDartWingGateway!.name}, '
        'Healthcare=${_selectedHealthcareGateway!.name}',
      );
    } else {
      PaperTrailClient.sendInfoMessageToPaperTrail(
        'DEBUG: Skipping gateway selection - condition not met',
      );
    }

    setState(() {
      _loadingOverlayEnabled = true;
    });
    _hasLoadedSession = false;
    final success = await DartWingAppGlobals.authService.login();
    if (!success && mounted) {
      setState(() {
        _loadingOverlayEnabled = false;
      });
    }
    return success;
  }

  Future<bool> _goToHomePage() async {
    try {
      await Navigator.of(
        context,
      ).pushNamed(DartWingAppsRouters.homePage, arguments: "");
      await _logout();
      if (!mounted) return false;
      setState(() {
        _loadingOverlayEnabled = false;
      });
      return true;
    } catch (error) {
      if (!mounted) return false;
      setState(() {
        _loadingOverlayEnabled = false;
      });
      showWarningNotification(context, error.toString());
      return false;
    }
  }

  Future<bool> _updateTokenAndUserInfo() async {
    if (_isUpdatingSession) {
      return true;
    }
    _isUpdatingSession = true;
    setState(() {
      _loadingOverlayEnabled = true;
    });
    final auth = DartWingAppGlobals.authService;
    try {
      Map<String, dynamic>? userInfo =
          await auth.getUserInfo() ?? auth.idClaims;

      Globals.applicationInfo.username =
          userInfo != null && userInfo.containsKey('name')
          ? userInfo['name'] as String
          : userInfo != null && userInfo.containsKey('preferred_username')
          ? userInfo['preferred_username'] as String
          : '';
      Globals.applicationInfo.userEmail =
          userInfo != null && userInfo.containsKey('email')
          ? userInfo['email'] as String
          : '';

      String userId = Globals.applicationInfo.userEmail;
      if (userId.isEmpty && Globals.applicationInfo.username.isNotEmpty) {
        userId = Globals.applicationInfo.username
            .replaceAll(' ', '.')
            .toLowerCase();
      }
      Globals.applicationInfo.deviceId =
          "${kIsWeb ? "web" : Platform.operatingSystem.toLowerCase()}-$userId";

      await NetworkClients.init(token: auth.accessToken);
      final gateway = _activeGateway;
      if (gateway != null) {
        final site = Globals.applicationInfo.defaultSite;
        NetworkClients.dartWingApi.init(gateway.dartWingUrl, site);
        if (gateway.healthcareUrl == dartwingQaHealthcareUrl &&
            NetworkClients.healthcareApi is! DartwingHealthcareApi) {
          NetworkClients.healthcareApi = DartwingHealthcareApi(
            NetworkClients.healthcareApi,
          );
        }
        NetworkClients.healthcareApi.init(gateway.healthcareUrl, site);
        NetworkClients.usersApi.init(gateway.healthcareUrl, site);
      }

      if (auth.accessTokenExpiration != null) {
        PaperTrailClient.sendInfoMessageToPaperTrail(
          "New Token expires in ${auth.accessTokenExpiration}",
        );
      }

      unawaited(_verifyQaHealthcare());
      User user;
      try {
        user = await NetworkClients.dartWingApi.fetchUser();
      } catch (_) {
        user = await _launchUserProfileSetup();
      }

      Globals.user = user;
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

  Future<void> _verifyQaHealthcare() async {
    final healthcare = NetworkClients.healthcareApi;
    if (!kDebugMode ||
        healthcare.host != dartwingQaHealthcareUrl ||
        healthcare.restClient.token.isEmpty) {
      return;
    }
    const probeName = 'Dartwing QA Connectivity Probe';
    const timeout = Duration(seconds: 8);
    final endpoint = Uri.parse(healthcare.host).replace(
      pathSegments: ['api', 'resource', 'Healthcare Practitioner'],
      queryParameters: {
        'fields': '["first_name"]',
        'filters': '[["first_name","=","$probeName"]]',
        'limit_page_length': '1',
      },
    );
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final request = await client.getUrl(endpoint).timeout(timeout);
      request.followRedirects = false;
      healthcare.createTokenAuthNetworkHeaders().forEach(request.headers.set);
      final response = await request.close().timeout(timeout);
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>().timeout(timeout);
        debugPrint(
          'Dartwing QA Healthcare: ${endpoint.host} HTTP ${response.statusCode}',
        );
        return;
      }
      final data = jsonDecode(
        await utf8.decoder.bind(response).join().timeout(timeout),
      );
      final rows = (data as Map<String, dynamic>)['data'] as List<dynamic>;
      final found = rows.length == 1 && rows.single['first_name'] == probeName;
      debugPrint(
        'Dartwing QA Healthcare: ${endpoint.host} HTTP 200 synthetic record ${found ? 'loaded' : 'missing'}',
      );
    } catch (error) {
      debugPrint('Dartwing QA Healthcare: ${error.runtimeType}');
    } finally {
      client.close(force: true);
    }
  }

  Future<User> _launchUserProfileSetup() async {
    if (!mounted) {
      return Globals.user;
    }
    final result = await Navigator.of(
      context,
    ).pushNamed(DartWingAppsRouters.addUserInfoPage);
    if (result is User) {
      return result;
    }
    return Globals.user;
  }

  Future<void> _loadGateways() async {
    final List<GatewayConfig> gateways;
    try {
      gateways = await GatewayConfig.load();
    } finally {
      if (mounted) {
        setState(() => _isLoadingGateways = false);
      }
    }
    if (!mounted) {
      return;
    }
    _availableGateways = gateways;

    // Check which presets are available
    _isProductionAvailable = _availableGateways.any((g) => g.isDefaultRelease);
    _isQAAvailable = _availableGateways.any(
      (g) => g.isDefaultDebug && !g.isLocalContainer,
    );
    _isLocalAvailable = _availableGateways.any(
      (g) => g.isLocalContainer && g.isRunning,
    );

    // Set initial preset based on availability
    if (_isLocalAvailable) {
      _selectedPreset = GatewayPreset.local;
    } else if (_isQAAvailable) {
      _selectedPreset = GatewayPreset.qa;
    } else if (_isProductionAvailable) {
      _selectedPreset = GatewayPreset.production;
    } else {
      _selectedPreset = GatewayPreset.custom;
    }

    _applyPreset(_selectedPreset);
  }

  void _applyPreset(GatewayPreset preset) {
    setState(() {
      _selectedPreset = preset;

      try {
        switch (preset) {
          case GatewayPreset.production:
            debugPrint(
              'DEBUG: Applying Production preset, available gateways: ${_availableGateways.length}',
            );
            final gateway = _availableGateways.firstWhere(
              (g) => g.isDefaultRelease,
              orElse: () {
                debugPrint(
                  'DEBUG: No production gateway found! Using first gateway.',
                );
                return _availableGateways.first;
              },
            );
            debugPrint('DEBUG: Production gateway selected: ${gateway.name}');
            _selectedKeycloakGateway = gateway;
            _selectedDartWingGateway = gateway;
            _selectedHealthcareGateway = gateway;
            debugPrint(
              'DEBUG: Keycloak: ${_selectedKeycloakGateway?.keycloakUrl}',
            );
            break;

          case GatewayPreset.qa:
            debugPrint('DEBUG: Applying QA preset');
            final gateway = _availableGateways.firstWhere(
              (g) => g.isDefaultDebug && !g.isLocalContainer,
              orElse: () => _availableGateways.first,
            );
            debugPrint('DEBUG: QA gateway selected: ${gateway.name}');
            _selectedKeycloakGateway = gateway;
            _selectedDartWingGateway = gateway;
            _selectedHealthcareGateway = gateway;
            break;

          case GatewayPreset.local:
            final localGateway = _availableGateways.firstWhere(
              (g) => g.isLocalContainer && g.isRunning,
            );
            final qaGateway = _availableGateways.firstWhere(
              (g) => g.isDefaultDebug && !g.isLocalContainer,
            );
            // Local uses local DartWing but QA Keycloak and Healthcare
            _selectedKeycloakGateway = qaGateway;
            _selectedDartWingGateway = localGateway;
            _selectedHealthcareGateway = qaGateway;
            break;

          case GatewayPreset.custom:
            // Keep current selections or use first available
            _selectedKeycloakGateway ??= _availableGateways.first;
            _selectedDartWingGateway ??= _availableGateways.first;
            _selectedHealthcareGateway ??= _availableGateways.first;
            break;
        }
      } catch (e) {
        debugPrint('DEBUG: Error applying preset $preset: $e');
        // Fallback to first available gateway
        if (_availableGateways.isNotEmpty) {
          _selectedKeycloakGateway = _availableGateways.first;
          _selectedDartWingGateway = _availableGateways.first;
          _selectedHealthcareGateway = _availableGateways.first;
        }
      }
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    NetworkClients.init(token: DartWingAppGlobals.authService.accessToken);

    _authSubscription = DartWingAppGlobals.authService.authenticationStream
        .listen((success) {
          if (!success ||
              DartWingAppGlobals.authService.accessToken == null ||
              DartWingAppGlobals.authService.accessToken!.isEmpty) {
            return;
          }
          _handleAuthenticatedEvent();
        });

    DartWingAppGlobals.authService.onError = (message, error, stackTrace) {
      PaperTrailClient.sendWarningMessageToPaperTrail(message);
      if (!mounted) {
        return;
      }
      setState(() {
        _loadingOverlayEnabled = false;
      });
    };

    // Load gateways immediately in debug mode so they're available
    // even if user has an existing session
    if (_isDebugMode) {
      _loadGateways();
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
    // In debug mode, always show the login screen with gateway selector
    // so user can change backend services before logging in
    if (_isDebugMode) {
      return;
    }

    final auth = DartWingAppGlobals.authService;
    if (auth.accessToken != null && !_hasLoadedSession) {
      await _updateTokenAndUserInfo();
    }
  }

  void _updateRestClientsToken() {
    final token = DartWingAppGlobals.authService.accessToken;
    if (token != null && token.isNotEmpty) {
      NetworkClients.dartWingRestClient.token = token;
      NetworkClients.frappeRestClient.token = token;
    }
  }

  Future<void> _handleAuthenticatedEvent() async {
    _updateRestClientsToken();
    if (_hasLoadedSession) {
      final auth = DartWingAppGlobals.authService;
      if (auth.accessTokenExpiration != null) {
        PaperTrailClient.sendInfoMessageToPaperTrail(
          "Token now expires in ${auth.accessTokenExpiration}",
        );
      }
      return;
    }
    await _updateTokenAndUserInfo();
  }

  Widget _buildGatewayButton({
    required String title,
    required GatewayPreset preset,
    required bool isAvailable,
    GatewayConfig? gateway,
  }) {
    final isSelected = _selectedPreset == preset;
    final isReachable =
        isAvailable &&
        (gateway == null ||
            (gateway.isDartWingAvailable && gateway.isKeycloakAvailable));
    // Configured presets are selectable while their probes report reachability.
    final isEnabled = preset == GatewayPreset.local ? isReachable : isAvailable;

    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: isSelected ? Colors.blue[300] : Colors.grey[300],
        foregroundColor: Colors.black,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      onPressed: isEnabled
          ? () {
              _applyPreset(preset);
            }
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Icon(
                isReachable ? Icons.check_circle : Icons.cancel,
                color: isReachable ? Colors.green : Colors.red,
              ),
            ],
          ),
          if (gateway != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  _buildServiceStatusIcon(
                    'Gateway',
                    gateway.isDartWingAvailable,
                  ),
                  _buildServiceStatusIcon(
                    'Keycloak',
                    gateway.isKeycloakAvailable,
                  ),
                  _buildServiceStatusIcon(
                    'Healthcare',
                    gateway.isHealthcareAvailable,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildServiceStatusIcon(String serviceName, bool isAvailable) {
    final textColor = isAvailable ? Colors.green[700] : Colors.red[700];
    final iconColor = isAvailable ? Colors.green : Colors.red;

    return Semantics(
      label: '$serviceName ${isAvailable ? 'reachable' : 'unreachable'}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isAvailable ? Icons.check_circle_outline : Icons.cancel_outlined,
            size: 16,
            color: iconColor,
          ),
          const SizedBox(width: 4),
          Text(serviceName, style: TextStyle(fontSize: 12, color: textColor)),
        ],
      ),
    );
  }

  Widget _buildPresetRadioGroup() {
    final productionGateway = _availableGateways
        .where((gateway) => gateway.isDefaultRelease)
        .firstOrNull;
    final qaGateway = _availableGateways
        .where((gateway) => gateway.isDefaultDebug && !gateway.isLocalContainer)
        .firstOrNull;
    final localGateway = _availableGateways
        .where((gateway) => gateway.isLocalContainer)
        .firstOrNull;

    return Container(
      margin: const EdgeInsets.all(8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Gateway Environment',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 16),
          _buildGatewayButton(
            title: 'Production',
            preset: GatewayPreset.production,
            isAvailable: _isProductionAvailable,
            gateway: productionGateway,
          ),
          const SizedBox(height: 8),
          _buildGatewayButton(
            title: 'QA',
            preset: GatewayPreset.qa,
            isAvailable: _isQAAvailable,
            gateway: qaGateway,
          ),
          const SizedBox(height: 8),
          _buildGatewayButton(
            title: 'Local',
            preset: GatewayPreset.local,
            isAvailable: _isLocalAvailable,
            gateway: localGateway,
          ),
          const SizedBox(height: 8),
          _buildGatewayButton(
            title: 'Custom',
            preset: GatewayPreset.custom,
            isAvailable: true,
          ),
        ],
      ),
    );
  }

  Widget _buildGatewaySelector(
    String label,
    GatewayConfig? selected,
    ValueChanged<GatewayConfig?> onChanged,
  ) {
    final enabled = _selectedPreset == GatewayPreset.custom;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          DropdownButtonFormField<GatewayConfig>(
            isExpanded: true,
            initialValue: selected,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              enabled: enabled,
            ),
            items: _availableGateways.map((gateway) {
              return DropdownMenuItem(
                value: gateway,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        gateway.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (gateway.isLocalContainer)
                      Icon(
                        gateway.isRunning ? Icons.check_circle : Icons.warning,
                        color: gateway.isRunning ? Colors.green : Colors.orange,
                        size: 16,
                      ),
                  ],
                ),
              );
            }).toList(),
            onChanged: enabled ? onChanged : null,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return UpgradeAlert(
      child: _LoginScaffold(
        loadingOverlayEnabled: _loadingOverlayEnabled,
        body: Column(
          children: [
            Visibility(
              visible: Globals.qaModeEnabled,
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
                    if (_isDebugMode && _availableGateways.isNotEmpty)
                      _buildPresetRadioGroup(),
                    const SizedBox(height: 20),
                    if (_isDebugMode &&
                        _availableGateways.isNotEmpty &&
                        _selectedPreset == GatewayPreset.custom) ...[
                      const SizedBox(height: 8),
                      _buildGatewaySelector(
                        'Keycloak Gateway',
                        _selectedKeycloakGateway,
                        (value) =>
                            setState(() => _selectedKeycloakGateway = value),
                      ),
                      _buildGatewaySelector(
                        'DartWing Gateway',
                        _selectedDartWingGateway,
                        (value) =>
                            setState(() => _selectedDartWingGateway = value),
                      ),
                      _buildGatewaySelector(
                        'Healthcare Gateway',
                        _selectedHealthcareGateway,
                        (value) =>
                            setState(() => _selectedHealthcareGateway = value),
                      ),
                      const SizedBox(height: 20),
                    ],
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
                onPressed: _isDebugMode && _isLoadingGateways ? null : _login,
                child: const Text("Login", style: TextStyle(fontSize: 18)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(15),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Text(
                  Globals.applicationInfo.version,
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

class _LoginScaffold extends StatelessWidget {
  const _LoginScaffold({
    required this.loadingOverlayEnabled,
    required this.body,
  });

  final bool loadingOverlayEnabled;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BaseColors.backgroundColor,
      resizeToAvoidBottomInset: false,
      body: PopScope(
        canPop: !loadingOverlayEnabled,
        child: Center(
          child: LoadingOverlay(
            isLoading: loadingOverlayEnabled,
            child: SafeArea(left: false, right: false, child: body),
          ),
        ),
      ),
    );
  }
}
