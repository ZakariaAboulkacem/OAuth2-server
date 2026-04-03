import 'package:flutter_oauth2/helpers/constant.dart';
import 'package:flutter_oauth2/services/api_interceptor.dart';
import 'package:http/http.dart';
import 'package:http_interceptor/http/intercepted_client.dart';

class ApiService {
  Client client = InterceptedClient.build(interceptors: [
    ApiInterceptor(),
  ]);

  Future<Response> getSecretArea() async {
    var secretUrl = Uri.parse('${Constants.baseUrl}/secret');
    final res = await client.get(secretUrl);
    return res;
  }

  Future<Response> saveBMI(double weight, double height, double bmi, String category) async {
    var bmiUrl = Uri.parse('${Constants.baseUrl}/api/bmi');
    final res = await client.post(bmiUrl, body: {
      "weight": weight.toString(),
      "height": height.toString(),
      "bmi": bmi.toString(),
      "category": category
    });
    return res;
  }

  Future<Response> getBMIHistory() async {
    var bmiUrl = Uri.parse('${Constants.baseUrl}/api/bmi');
    final res = await client.get(bmiUrl);
    return res;
  }
}
