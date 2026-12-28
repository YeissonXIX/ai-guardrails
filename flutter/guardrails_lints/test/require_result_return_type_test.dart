// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/require_result_return_type.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(RequireResultReturnTypeTest);
}

@reflectiveTest
class RequireResultReturnTypeTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RequireResultReturnType();
    super.setUp();

    newFile('$testPackageLibPath/utils/result.dart', '''
sealed class Result<T> {
  const Result();
  const factory Result.ok(T value) = Ok._;
  const factory Result.error(Exception error) = Error._;
}

final class Ok<T> extends Result<T> {
  const Ok._(this.value);
  final T value;
}

final class Error<T> extends Result<T> {
  const Error._(this.error);
  final Exception error;
}
''');
  }

  Future<void> test_serviceMethodReturningResultTypes_isValid() async {
    final file = newFile('$testPackageLibPath/modules/app/services/order_service.dart', '''
import 'dart:async';
import 'package:test/utils/result.dart';

typedef StringResult = Result<String>;

class OrderService {
  Result<int> syncMethod() => const Result.ok(1);
  Future<Result<void>> asyncMethod() async => const Result.ok(null);
  FutureOr<Result<String>> futureOrMethod() => const Result.ok('ok');
  Stream<Result<int>> streamMethod() async* {}
  StringResult typedefMethod() => const Result.ok('ok');
}
''');

    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_serviceMethodNotReturningResult_reportsLint() async {
    final content = '''
class OrderService {
  Future<String> fetchOrder() async => 'id';
  void clear() {}
  untypedMethod() => 42;
}
''';
    final file = newFile(
      '$testPackageLibPath/modules/app/services/order_service.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('Future<String>'), 'Future<String>'.length),
      lint(content.indexOf('void'), 'void'.length),
      lint(content.indexOf('untypedMethod'), 'untypedMethod'.length),
    ]);
  }

  Future<void> test_repositoryMethodNotReturningResult_reportsLint() async {
    final content = '''
class OrdersRepository {
  Future<int> count() async => 0;
}
''';
    final file = newFile(
      '$testPackageLibPath/features/orders/repositories/orders_repository.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('Future<int>'), 'Future<int>'.length),
    ]);
  }

  Future<void> test_useCaseMethodNotReturningResult_reportsLint() async {
    final content = '''
class CreateOrderUseCase {
  Future<bool> call() async => true;
}
''';
    final file = newFile(
      '$testPackageLibPath/domain/use_cases/create_order_use_case.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('Future<bool>'), 'Future<bool>'.length),
    ]);
  }

  Future<void> test_nullableResult_reportsLint() async {
    final content = '''
import 'package:test/utils/result.dart';

class OrderService {
  Result<String>? nullableResult() => null;
  Future<Result<String>?> nullableFutureResult() async => null;
}
''';
    final file = newFile(
      '$testPackageLibPath/services/order_service.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('Result<String>?'), 'Result<String>?'.length),
      lint(
        content.indexOf('Future<Result<String>?>'),
        'Future<Result<String>?>'.length,
      ),
    ]);
  }

  Future<void> test_unrelatedResultClass_reportsLint() async {
    newFile('$testPackageLibPath/other/fake_result.dart', '''
class Result<T> {
  const Result(this.value);
  final T value;
}
''');

    final content = '''
import 'package:test/other/fake_result.dart';

class OrderService {
  Result<String> fake() => const Result('x');
}
''';
    final file = newFile(
      '$testPackageLibPath/services/order_service.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('Result<String>'), 'Result<String>'.length),
    ]);
  }

  Future<void> test_gettersPrivateHelpersAndObjectOverrides_areIgnored() async {
    final file = newFile('$testPackageLibPath/services/auth_service.dart', '''
import 'package:test/utils/result.dart';

class AuthService {
  bool get isAuthenticated => true;
  set flag(bool value) {}
  Map<String, dynamic> _buildPayload() => const {};

  Future<Result<void>> signOut() async => const Result.ok(null);

  @override
  String toString() => 'AuthService';
}
''');

    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_dtoFolderInsideServices_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/modules/app/services/order/dto/rpc_order_dto.dart',
      '''
class RpcOrderDto {
  Map<String, dynamic> parse() => const {};
}
''',
    );

    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_fileOutsideTargetFolders_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/modules/app/viewmodels/order_view_model.dart',
      '''
class OrderViewModel {
  Future<bool> submit() async => true;
}
''',
    );

    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_testDirectoryServices_isIgnored() async {
    final file = newFile(
      '$testPackageRootPath/test/services/order_service_test.dart',
      '''
class FakeHelper {
  String buildName() => 'test';
}
''',
    );

    await assertNoDiagnosticsInFile(file.path);
  }
}
