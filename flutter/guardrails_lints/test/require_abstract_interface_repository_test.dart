// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/require_abstract_interface_repository.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(RequireAbstractInterfaceRepositoryTest);
}

@reflectiveTest
class RequireAbstractInterfaceRepositoryTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RequireAbstractInterfaceRepository();
    super.setUp();
  }

  Future<void> test_abstractInterfaceRepository_isValid() async {
    final file = newFile(
      '$testPackageLibPath/domain/repositories/product_repository.dart',
      '''
abstract interface class ProductRepository {
  Future<void> getProducts();
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_concreteClassMissingSuffixFieldAndBody_reportLint() async {
    final content = '''
class ProductStore {
  final int version = 1;

  Future<void> getProducts() async {}
}
''';
    final file = newFile(
      '$testPackageLibPath/domain/repositories/product_store.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('ProductStore'),
        'ProductStore'.length,
        messageContainsAll: ["must end with 'Repository'"],
      ),
      lint(
        content.indexOf('ProductStore'),
        'ProductStore'.length,
        messageContainsAll: ["'abstract interface class'"],
      ),
      lint(
        content.indexOf('final int version = 1'),
        'final int version = 1'.length,
        messageContainsAll: ['must not declare instance fields'],
      ),
      lint(
        content.indexOf('getProducts'),
        'getProducts'.length,
        messageContainsAll: ['must be abstract'],
      ),
    ]);
  }

  Future<void> test_dataRepositoryImplementation_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/data/repositories/product_repository_remote.dart',
      '''
class ProductRepositoryRemote {
  final int version = 1;

  Future<void> getProducts() async {}
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }
}
