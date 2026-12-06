import 'package:dart_wing_mobile/gateway_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a public checkout has the default production and QA presets', () {
    final gateways = GatewayConfig.fromEnvironment({});

    expect(gateways, hasLength(2));
    expect(
      gateways.singleWhere((gateway) => gateway.isDefaultRelease).dartWingUrl,
      'https://gateway.dartwing.opensoft.one',
    );
    expect(
      gateways.singleWhere((gateway) => gateway.isDefaultDebug).healthcareUrl,
      'https://qa.frappe.dartwing.opensoft.one',
    );
    expect(
      gateways.singleWhere((gateway) => gateway.isDefaultRelease).keycloakUrl,
      'https://keycloak.dartwing.opensoft.one/realms/DartWing',
    );
    expect(
      gateways.singleWhere((gateway) => gateway.isDefaultDebug).keycloakUrl,
      'https://qa.keycloak.dartwing.opensoft.one/realms/DartWing',
    );
  });

  test('custom presets keep their endpoints and skip disabled entries', () {
    final gateways = GatewayConfig.fromEnvironment({
      'GATEWAY_COUNT': '2',
      'GATEWAY_1_ENABLED': 'true',
      'GATEWAY_1_NAME': 'QA partner',
      'GATEWAY_1_KEYCLOAK_URL': 'https://auth.example.test/realms/demo/',
      'GATEWAY_1_DARTWING_URL': 'https://gateway.example.test/',
      'GATEWAY_1_HEALTHCARE_URL': 'https://frappe.example.test',
      'GATEWAY_1_IS_DEFAULT_DEBUG': 'true',
      'GATEWAY_2_ENABLED': 'false',
    });

    final gateway = gateways.single;
    expect(gateway.name, 'QA partner');
    expect(gateway.keycloakUrl, 'https://auth.example.test/realms/demo');
    expect(gateway.dartWingUrl, 'https://gateway.example.test');
    expect(gateway.healthcareUrl, 'https://frappe.example.test');
    expect(gateway.isDefaultDebug, isTrue);
  });
}
