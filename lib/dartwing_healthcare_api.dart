import 'dart_wing/network/frappe/healthcare_api.dart';
import 'gateway_config.dart';

class DartwingHealthcareApi extends HealthcareApi {
  DartwingHealthcareApi(HealthcareApi previous)
    : super(
        previous.restClient,
        previous.host,
        previous.site,
        previous.company,
      );

  @override
  Map<String, String> createTokenAuthNetworkHeaders() {
    if (host == dartwingQaHealthcareUrl) {
      return createBearerAuthNetworkHeaders();
    }
    return super.createTokenAuthNetworkHeaders();
  }
}
