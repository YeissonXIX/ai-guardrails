// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_service_in_service.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidServiceInServiceTest);
}

@reflectiveTest
class AvoidServiceInServiceTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidServiceInService();
    super.setUp();

    newFile('$testPackageLibPath/data/services/api_client.dart', '''
class ApiClient {}
''');

    newFile('$testPackageLibPath/data/services/auth_service.dart', '''
class AuthService {
  String getToken() => '';
}
''');

    newFile('$testPackageLibPath/data/services/inventory_service.dart', '''
class InventoryService {}
''');
  }

  Future<void> test_serviceDependingOnlyOnSharedClient_isValid() async {
    final file = newFile(
      '$testPackageLibPath/data/services/product_service.dart',
      '''
import 'package:test/data/services/api_client.dart';

class ProductService {
  final ApiClient _apiClient;

  const ProductService(this._apiClient);

  Object get debug => _apiClient;
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_serviceDependingOnAnotherService_reportsLint() async {
    final content = '''
import 'package:test/data/services/auth_service.dart';
import 'package:test/data/services/inventory_service.dart';

class ProductService {
  final AuthService _authService;

  const ProductService(this._authService, InventoryService inventoryService);

  void fetch(AuthService fallbackAuthService) {
    final localInventory = InventoryService();
    _authService.getToken();
    fallbackAuthService.getToken();
    assert(localInventory.hashCode >= 0);
  }
}
''';
    final file = newFile(
      '$testPackageLibPath/data/services/product_service.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('final AuthService _authService'),
        'final AuthService _authService'.length,
        messageContainsAll: ["'AuthService'"],
      ),
      lint(
        content.indexOf('InventoryService inventoryService'),
        'InventoryService inventoryService'.length,
        messageContainsAll: ["'InventoryService'"],
      ),
      lint(
        content.indexOf('AuthService fallbackAuthService'),
        'AuthService fallbackAuthService'.length,
        messageContainsAll: ["'AuthService'"],
      ),
      lint(
        content.indexOf('InventoryService();'),
        'InventoryService'.length,
        messageContainsAll: ["'InventoryService'"],
      ),
    ]);
  }

  Future<void> test_repositoryDependingOnServices_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/data/repositories/product_repository_remote.dart',
      '''
import 'package:test/data/services/auth_service.dart';
import 'package:test/data/services/inventory_service.dart';

class ProductRepositoryRemote {
  final AuthService _authService;
  final InventoryService _inventoryService;

  const ProductRepositoryRemote(this._authService, this._inventoryService);

  Object get debug => (_authService, _inventoryService);
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }
}
