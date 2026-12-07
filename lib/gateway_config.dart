import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

const dartwingQaHealthcareUrl = 'https://frappe.dartwing.opensoft.dev';
const dartwingQaKeycloakIssuer =
    'https://qa.keycloak.dartwing.opensoft.one/realms/DartWing';
const dartwingQaHealthcareScope = 'dartwing-frappe-qa';

class GatewayConfig {
  const GatewayConfig({
    required this.name,
    required this.keycloakUrl,
    required this.dartWingUrl,
    required this.healthcareUrl,
    this.isDefaultRelease = false,
    this.isDefaultDebug = false,
    this.isLocalContainer = false,
    this.isDartWingAvailable = false,
    this.isKeycloakAvailable = false,
    this.isHealthcareAvailable = false,
  });

  final String name;
  final String keycloakUrl;
  final String dartWingUrl;
  final String healthcareUrl;
  final bool isDefaultRelease;
  final bool isDefaultDebug;
  final bool isLocalContainer;
  final bool isDartWingAvailable;
  final bool isKeycloakAvailable;
  final bool isHealthcareAvailable;

  bool get isRunning => isLocalContainer && isDartWingAvailable;

  static Future<List<GatewayConfig>> load() async {
    final environment = DotEnv();
    await environment.load();
    final gateways = fromEnvironment(environment.env);
    final client = http.Client();
    try {
      return await Future.wait(
        gateways.map((gateway) => gateway._probe(client)),
      );
    } finally {
      client.close();
    }
  }

  static List<GatewayConfig> fromEnvironment(Map<String, String> environment) {
    final count = int.tryParse(environment['GATEWAY_COUNT'] ?? '') ?? 0;
    final gateways = <GatewayConfig>[];
    for (var index = 1; index <= count; index++) {
      String? value(String key) => environment['GATEWAY_${index}_$key']?.trim();
      bool enabled(String key) => value(key)?.toLowerCase() == 'true';

      final name = value('NAME');
      final keycloak = _endpoint(value('KEYCLOAK_URL'));
      final dartWing = _endpoint(value('DARTWING_URL'));
      final healthcare = _endpoint(value('HEALTHCARE_URL'));
      if (enabled('ENABLED') &&
          name != null &&
          name.isNotEmpty &&
          keycloak != null &&
          dartWing != null &&
          healthcare != null) {
        gateways.add(
          GatewayConfig(
            name: name,
            keycloakUrl: keycloak,
            dartWingUrl: dartWing,
            healthcareUrl: healthcare,
            isDefaultRelease: enabled('IS_DEFAULT_RELEASE'),
            isDefaultDebug: enabled('IS_DEFAULT_DEBUG'),
            isLocalContainer: enabled('IS_LOCAL_CONTAINER'),
          ),
        );
      }
    }
    if (count > 0) {
      return gateways;
    }
    return const [
      GatewayConfig(
        name: 'Production',
        keycloakUrl: 'https://keycloak.dartwing.opensoft.one/realms/DartWing',
        dartWingUrl: 'https://gateway.dartwing.opensoft.one',
        healthcareUrl: 'https://frappe.dartwing.opensoft.one',
        isDefaultRelease: true,
      ),
      GatewayConfig(
        name: 'QA',
        keycloakUrl: dartwingQaKeycloakIssuer,
        dartWingUrl: 'https://qa.gateway.dartwing.opensoft.one',
        healthcareUrl: dartwingQaHealthcareUrl,
        isDefaultDebug: true,
      ),
    ];
  }

  static String? _endpoint(String? value) {
    final uri = Uri.tryParse(value ?? '');
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      return null;
    }
    return uri.toString().replaceFirst(RegExp(r'/+$'), '');
  }

  Future<GatewayConfig> _probe(http.Client client) async {
    final statuses = await Future.wait([
      _isReachable(client, dartWingUrl),
      _isReachable(client, '$keycloakUrl/.well-known/openid-configuration'),
      _isReachable(client, healthcareUrl),
    ]);
    return GatewayConfig(
      name: name,
      keycloakUrl: keycloakUrl,
      dartWingUrl: dartWingUrl,
      healthcareUrl: healthcareUrl,
      isDefaultRelease: isDefaultRelease,
      isDefaultDebug: isDefaultDebug,
      isLocalContainer: isLocalContainer,
      isDartWingAvailable: statuses[0],
      isKeycloakAvailable: statuses[1],
      isHealthcareAvailable: statuses[2],
    );
  }

  static Future<bool> _isReachable(http.Client client, String endpoint) async {
    try {
      final response = await client
          .head(Uri.parse(endpoint))
          .timeout(const Duration(seconds: 5));
      return response.statusCode < 500;
    } on Exception {
      return false;
    }
  }
}
