// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/require_positional_required_dependencies.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(RequirePositionalRequiredDependenciesTest);
}

@reflectiveTest
class RequirePositionalRequiredDependenciesTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RequirePositionalRequiredDependencies();
    super.setUp();

    newFile('$testPackageLibPath/deps.dart', '''
class Client {}
class Preferences {}
class Clock {
  const Clock();
}
''');
  }

  Future<void> test_positionalRequiredDependency_isValid() async {
    final file = newFile(
      '$testPackageLibPath/modules/app/services/cart_service.dart',
      '''
import 'package:test/deps.dart';

class CartService {
  CartService(this._preferences);
  final Preferences _preferences;
}
''',
    );

    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_positionalRequiredWithOptionalConfigDefaults_isValid() async {
    final file = newFile(
      '$testPackageLibPath/modules/app/services/cart_service.dart',
      '''
import 'package:test/deps.dart';

class CartService {
  CartService(
    this._preferences, {
    this.storageKey = defaultStorageKey,
    this.retries = 3,
    this.ratio = 1.5,
    this.enabled = true,
    this.timeout = const Duration(seconds: 5),
  });

  CartService.withPositionalDefault(
    this._preferences, [
    this.storageKey = defaultStorageKey,
  ]) : retries = 3,
       ratio = 1.5,
       enabled = true,
       timeout = const Duration(seconds: 5);

  static const String defaultStorageKey = 'cart_v1';

  final Preferences _preferences;
  final String storageKey;
  final int retries;
  final double ratio;
  final bool enabled;
  final Duration timeout;
}
''',
    );

    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_namedRequiredDependencyInAllTargetLayers_reportsLint() async {
    final serviceContent = '''
import 'package:test/deps.dart';

class OrderService {
  OrderService({required this.client});
  final Client client;
}
''';
    final serviceFile = newFile(
      '$testPackageLibPath/modules/app/services/order_service.dart',
      serviceContent,
    );
    await assertDiagnosticsInFile(serviceFile.path, [
      lint(
        serviceContent.indexOf('required this.client'),
        'required this.client'.length,
      ),
    ]);

    final repoContent = '''
import 'package:test/deps.dart';

class OrdersRepository {
  OrdersRepository({required this.client});
  final Client client;
}
''';
    final repoFile = newFile(
      '$testPackageLibPath/features/orders/repositories/orders_repository.dart',
      repoContent,
    );
    await assertDiagnosticsInFile(repoFile.path, [
      lint(
        repoContent.indexOf('required this.client'),
        'required this.client'.length,
      ),
    ]);

    final useCaseContent = '''
import 'package:test/deps.dart';

class CreateOrderUseCase {
  CreateOrderUseCase({required this.client});
  final Client client;
}
''';
    final useCaseFile = newFile(
      '$testPackageLibPath/domain/use_cases/create_order_use_case.dart',
      useCaseContent,
    );
    await assertDiagnosticsInFile(useCaseFile.path, [
      lint(
        useCaseContent.indexOf('required this.client'),
        'required this.client'.length,
      ),
    ]);
  }

  Future<void> test_optionalNamedAndPositionalDependencies_reportsLint() async {
    final content = '''
import 'package:test/deps.dart';

class CatalogService {
  CatalogService({this.client});
  CatalogService.positional([this.client]);
  final Client? client;
}
''';
    final file = newFile(
      '$testPackageLibPath/services/catalog_service.dart',
      content,
    );

    final firstIdx = content.indexOf('this.client');
    final secondIdx = content.indexOf('this.client', firstIdx + 1);

    await assertDiagnosticsInFile(file.path, [
      lint(firstIdx, 'this.client'.length),
      lint(secondIdx, 'this.client'.length),
    ]);
  }

  Future<void> test_nullablePositionalRequiredDependency_reportsLint() async {
    final content = '''
import 'package:test/deps.dart';

class AuthService {
  AuthService(this.client);
  final Client? client;
}
''';
    final file = newFile(
      '$testPackageLibPath/services/auth_service.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('this.client'), 'this.client'.length),
    ]);
  }

  Future<void> test_optionalPrimitiveWithoutDefaultOrNullable_reportsLint() async {
    final content = '''
import 'package:test/deps.dart';

class StorageService {
  StorageService(this._prefs, {this.storageKey});
  StorageService.nullableDefault(this._prefs, {this.storageKey = null});
  StorageService.nullableWithValue(this._prefs, {this.storageKey = 'k'});
  final Preferences _prefs;
  final String? storageKey;
}
''';
    final file = newFile(
      '$testPackageLibPath/services/storage_service.dart',
      content,
    );

    final first = content.indexOf('this.storageKey');
    final second = content.indexOf('this.storageKey = null');
    final third = content.indexOf("this.storageKey = 'k'");

    await assertDiagnosticsInFile(file.path, [
      lint(first, 'this.storageKey'.length),
      lint(second, 'this.storageKey = null'.length),
      lint(third, "this.storageKey = 'k'".length),
    ]);
  }

  Future<void> test_nonPrimitiveDependencyWithDefault_reportsLint() async {
    final content = '''
import 'package:test/deps.dart';

class ApiService {
  ApiService({this.clock = const Clock()});
  final Clock clock;
}
''';
    final file = newFile(
      '$testPackageLibPath/services/api_service.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('this.clock = const Clock()'),
        'this.clock = const Clock()'.length,
      ),
    ]);
  }

  Future<void> test_privateAndFactoryConstructors_areIgnored() async {
    final file = newFile(
      '$testPackageLibPath/services/internal_service.dart',
      '''
import 'package:test/deps.dart';

class InternalService {
  InternalService._({required this.client});

  factory InternalService.create({Client? client}) =>
      InternalService._(client: client ?? Client());

  final Client client;
}
''',
    );

    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_dtoOutsideTargetFoldersAndTestDir_areIgnored() async {
    final dtoFile = newFile(
      '$testPackageLibPath/modules/app/services/order/dto/rpc_order_dto.dart',
      '''
class RpcOrderDto {
  const RpcOrderDto({required this.id, this.notes});
  final String id;
  final String? notes;
}
''',
    );
    await assertNoDiagnosticsInFile(dtoFile.path);

    final vmFile = newFile(
      '$testPackageLibPath/modules/app/viewmodels/order_view_model.dart',
      '''
import 'package:test/deps.dart';

class OrderViewModel {
  OrderViewModel({required this.client, this.backup});
  final Client client;
  final Client? backup;
}
''',
    );
    await assertNoDiagnosticsInFile(vmFile.path);

    final testDirFile = newFile(
      '$testPackageRootPath/test/services/order_service_test.dart',
      '''
import 'package:test/deps.dart';

class FakeService {
  FakeService({this.client});
  final Client? client;
}
''',
    );
    await assertNoDiagnosticsInFile(testDirFile.path);
  }
}
