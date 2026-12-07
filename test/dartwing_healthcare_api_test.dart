import 'package:dart_wing_mobile/dart_wing/network/frappe/healthcare_api.dart';
import 'package:dart_wing_mobile/dart_wing/network/rest_client.dart';
import 'package:dart_wing_mobile/dartwing_healthcare_api.dart';
import 'package:dart_wing_mobile/gateway_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Dartwing sends a bearer token to the dedicated QA Frappe host', () {
    final restClient = RestClient()..token = 'qa-access-token';
    final api = DartwingHealthcareApi(
      HealthcareApi(
        restClient,
        dartwingQaHealthcareUrl,
        'qa-site',
        'qa-company',
      ),
    );

    expect(
      api.createTokenAuthNetworkHeaders()['Authorization'],
      'Bearer qa-access-token',
    );
    expect(api.site, 'qa-site');
    expect(api.company, 'qa-company');

    api.init('https://frappe.dartwing.opensoft.one', 'production-site');
    expect(
      api.createTokenAuthNetworkHeaders()['Authorization'],
      'token qa-access-token',
    );
  });
}
