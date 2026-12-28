// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/require_try_catch_in_services.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(RequireTryCatchInServicesTest);
}

@reflectiveTest
class RequireTryCatchInServicesTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RequireTryCatchInServices();
    super.setUp();

    newFile('$testPackageLibPath/utils/result.dart', '''
sealed class Result<T> {
  const Result();
  const factory Result.ok(T value) = Ok._;
  const factory Result.error(Exception error) = Error._;
}

final class Ok<T> extends Result<T> {
  final T value;

  const Ok._(this.value);
}

final class Error<T> extends Result<T> {
  final Exception error;

  const Error._(this.error);
}
''');
  }

  Future<void> test_methodsWithTryCatchAndGuardClauses_areValid() async {
    final file = newFile(
      '$testPackageLibPath/data/services/order_service.dart',
      '''
import 'package:test/utils/result.dart';

class OrderService {
  Future<Result<String>> fetch(String id) async {
    if (id.isEmpty) {
      return Result.error(Exception('missing'));
    }
    try {
      final value = await Future.value(id);
      return Result.ok(value);
    } on Exception catch (e) {
      return Result.error(e);
    } catch (e) {
      return Result.error(Exception(e.toString()));
    }
  }

  bool get isReady => true;
  String _helper() => 'ok';

  @override
  String toString() => 'OrderService';
}
''',
    );

    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_repositoriesAndUseCasesDoNotRequireTryCatchButDisallowThrow() async {
    final validRepo = newFile(
      '$testPackageLibPath/data/repositories/order_repository.dart',
      '''
import 'package:test/utils/result.dart';

class OrderRepository {
  Future<Result<String>> getOrder() async {
    final value = await Future.value('order-1');
    return Result.ok(value);
  }
}
''',
    );
    await assertNoDiagnosticsInFile(validRepo.path);

    final throwingRepoContent = '''
import 'package:test/utils/result.dart';

class BadOrderRepository {
  Future<Result<String>> getOrder() async {
    throw Exception('boom');
  }
}
''';
    final throwingRepo = newFile(
      '$testPackageLibPath/data/repositories/bad_order_repository.dart',
      throwingRepoContent,
    );
    await assertDiagnosticsInFile(throwingRepo.path, [
      lint(
        throwingRepoContent.indexOf("throw Exception('boom')"),
        "throw Exception('boom')".length,
      ),
    ]);
  }

  Future<void> test_missingTryCatchAndExpressionBodyInService_reportsLint() async {
    final content = '''
import 'package:test/utils/result.dart';

class OrderService {
  Future<Result<String>> expressionBody() async => const Result.ok('ok');

  Future<Result<String>> noTryCatch() async {
    final value = await Future.value('ok');
    return Result.ok(value);
  }

  Future<Result<String>> tryFinallyOnly() async {
    try {
      return const Result.ok('ok');
    } finally {}
  }
}
''';
    final file = newFile(
      '$testPackageLibPath/data/services/order_service.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('expressionBody'), 'expressionBody'.length),
      lint(content.indexOf('noTryCatch'), 'noTryCatch'.length),
      lint(content.indexOf('tryFinallyOnly'), 'tryFinallyOnly'.length),
    ]);
  }

  Future<void> test_rethrowUncaughtThrowAndUnguardedAwaitInService_reportsLint() async {
    final content = '''
import 'package:test/utils/result.dart';

class OrderService {
  Future<Result<String>> handleRethrow() async {
    try {
      return const Result.ok('ok');
    } on Exception {
      rethrow;
    }
  }

  Future<Result<String>> throwsOutsideTry(bool fail) async {
    if (fail) {
      throw Exception('boom');
    }
    try {
      return const Result.ok('ok');
    } on Exception catch (e) {
      return Result.error(e);
    }
  }

  Future<Result<String>> unguardedAwait() async {
    final value = await Future.value('ok');
    try {
      return Result.ok(value);
    } on Exception catch (e) {
      return Result.error(e);
    }
  }
}
''';
    final file = newFile(
      '$testPackageLibPath/services/order_service.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('rethrow;'), 'rethrow'.length),
      lint(
        content.indexOf("throw Exception('boom')"),
        "throw Exception('boom')".length,
      ),
      lint(
        content.indexOf("await Future.value('ok')"),
        "await Future.value('ok')".length,
      ),
    ]);
  }

  Future<void> test_modelsMappersOutsideTargetAndTestDir_areIgnored() async {
    final modelFile = newFile(
      '$testPackageLibPath/data/services/models/order_request.dart',
      '''
class OrderRequest {
  Map<String, dynamic> toJson() => const {};
}
''',
    );
    await assertNoDiagnosticsInFile(modelFile.path);

    final mapperFile = newFile(
      '$testPackageLibPath/data/services/mappers/order_mapper.dart',
      '''
extension OrderMapper on String {
  String toModel() => this;
}
''',
    );
    await assertNoDiagnosticsInFile(mapperFile.path);

    final vmFile = newFile(
      '$testPackageLibPath/modules/app/viewmodels/order_vm.dart',
      '''
class OrderVm {
  Future<void> submit() async {}
}
''',
    );
    await assertNoDiagnosticsInFile(vmFile.path);

    final testFile = newFile(
      '$testPackageRootPath/test/services/fake_service_test.dart',
      '''
class FakeService {
  String fetch() => 'ok';
}
''',
    );
    await assertNoDiagnosticsInFile(testFile.path);
  }
}
