// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_response_or_request_in_domain_api.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidResponseOrRequestInDomainApiTest);
}

@reflectiveTest
class AvoidResponseOrRequestInDomainApiTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidResponseOrRequestInDomainApi();
    super.setUp();

    newFile('$testPackageLibPath/utils/result.dart', '''
sealed class Result<T> {
  const Result();
  const factory Result.ok(T value) = Ok._;
}

final class Ok<T> extends Result<T> {
  const Ok._(this.value);
  final T value;
}
''');

    newFile('$testPackageLibPath/domain/models/order.dart', '''
class Order {
  final String id;

  const Order({required this.id});
}
''');

    newFile('$testPackageLibPath/data/services/models/order_response.dart', '''
class OrderResponse {
  final String id;

  const OrderResponse({required this.id});

  factory OrderResponse.fromJson(Map<String, dynamic> json) =>
      OrderResponse(id: json['id'] as String);
}
''');

    newFile(
      '$testPackageLibPath/data/services/models/create_order_request.dart',
      '''
class CreateOrderRequest {
  final String id;

  const CreateOrderRequest({required this.id});

  Map<String, dynamic> toJson() => {'id': id};
}
''',
    );
  }

  Future<void> test_servicesMayUseResponseAndRequest_repositoriesUseDomainModels() async {
    final serviceFile = newFile(
      '$testPackageLibPath/data/services/order_service.dart',
      '''
import 'package:test/data/services/models/create_order_request.dart';
import 'package:test/data/services/models/order_response.dart';
import 'package:test/utils/result.dart';

class OrderService {
  Future<Result<OrderResponse>> createOrder(CreateOrderRequest request) async {
    return Result.ok(OrderResponse.fromJson(request.toJson()));
  }

  Future<Result<List<OrderResponse>>> getOrders() async => const Result.ok([]);
}
''',
    );
    await assertNoDiagnosticsInFile(serviceFile.path);

    final repoFile = newFile(
      '$testPackageLibPath/data/repositories/order_repository.dart',
      '''
import 'package:test/data/services/models/create_order_request.dart';
import 'package:test/data/services/models/order_response.dart';
import 'package:test/domain/models/order.dart';
import 'package:test/utils/result.dart';

class OrderRepository {
  Future<Result<Order>> createOrder(Order order) async {
    final request = _buildRequest(order);
    final response = _parseResponse(request.toJson());
    return Result.ok(Order(id: response.id));
  }

  CreateOrderRequest _buildRequest(Order order) =>
      CreateOrderRequest(id: order.id);

  OrderResponse _parseResponse(Map<String, dynamic> json) =>
      OrderResponse.fromJson(json);
}
''',
    );
    await assertNoDiagnosticsInFile(repoFile.path);
  }

  Future<void> test_responseOrRequestInRepositoryAndUseCaseApi_reportsLint() async {
    final repoContent = '''
import 'package:test/data/services/models/create_order_request.dart';
import 'package:test/data/services/models/order_response.dart';
import 'package:test/utils/result.dart';

class OrderRepository {
  Future<Result<OrderResponse>> fetchOrder() async =>
      Result.ok(OrderResponse.fromJson({'id': '1'}));

  Future<Result<List<OrderResponse>>> fetchAll() async => const Result.ok([]);

  Future<Result<void>> createOrder(CreateOrderRequest request) async =>
      const Result.ok(null);

  Future<Result<void>> saveResponse(OrderResponse response) async =>
      const Result.ok(null);

  OrderResponse? get latestResponse => null;
}
''';
    final repoFile = newFile(
      '$testPackageLibPath/data/repositories/order_repository.dart',
      repoContent,
    );

    await assertDiagnosticsInFile(repoFile.path, [
      lint(
        repoContent.indexOf('Future<Result<OrderResponse>>'),
        'Future<Result<OrderResponse>>'.length,
        messageContainsAll: ["must not expose Response 'OrderResponse'"],
      ),
      lint(
        repoContent.indexOf('Future<Result<List<OrderResponse>>>'),
        'Future<Result<List<OrderResponse>>>'.length,
        messageContainsAll: ["must not expose Response 'OrderResponse'"],
      ),
      lint(
        repoContent.indexOf('CreateOrderRequest request'),
        'CreateOrderRequest request'.length,
        messageContainsAll: ["must not accept Request 'CreateOrderRequest'"],
      ),
      lint(
        repoContent.indexOf('OrderResponse response'),
        'OrderResponse response'.length,
        messageContainsAll: ["must not accept Response 'OrderResponse'"],
      ),
      lint(
        repoContent.indexOf('OrderResponse?'),
        'OrderResponse?'.length,
        messageContainsAll: ["must not expose Response 'OrderResponse'"],
      ),
    ]);

    final useCaseContent = '''
import 'package:test/data/services/models/order_response.dart';
import 'package:test/utils/result.dart';

class GetOrderUseCase {
  Future<Result<OrderResponse>> call() async =>
      Result.ok(OrderResponse.fromJson({'id': '1'}));
}
''';
    final useCaseFile = newFile(
      '$testPackageLibPath/domain/use_cases/get_order_use_case.dart',
      useCaseContent,
    );

    await assertDiagnosticsInFile(useCaseFile.path, [
      lint(
        useCaseContent.indexOf('Future<Result<OrderResponse>>'),
        'Future<Result<OrderResponse>>'.length,
        messageContainsAll: ["must not expose Response 'OrderResponse'"],
      ),
    ]);
  }
}
