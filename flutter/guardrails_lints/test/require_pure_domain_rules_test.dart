// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/require_pure_domain_rules.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(RequirePureDomainRulesTest);
}

@reflectiveTest
class RequirePureDomainRulesTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RequirePureDomainRules();
    super.setUp();

    newFile('$testPackageLibPath/domain/models/product.dart', '''
class Product {
  final double price;

  const Product({required this.price});
}
''');

    newFile('$testPackageLibPath/domain/repositories/product_repository.dart', '''
abstract interface class ProductRepository {}
''');
  }

  Future<void> test_pureSyncRuleClass_isValid() async {
    final file = newFile(
      '$testPackageLibPath/domain/rules/product_rules.dart',
      '''
import 'package:test/domain/models/product.dart';

class ProductRules {
  final Product _product;

  const ProductRules(this._product);

  bool isEligible(double minPrice) => _product.price >= minPrice;
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_badNamingMutableAsyncRepoAndThrow_reportLint() async {
    final content = '''
import 'package:test/domain/repositories/product_repository.dart';

class ProductPolicy {
  int counter = 0;
  final ProductRepository _productRepository;

  ProductPolicy(this._productRepository);

  Future<bool> check() async {
    if (counter < 0) {
      throw Exception('invalid');
    }
    return _productRepository.hashCode > 0;
  }
}
''';
    final file = newFile(
      '$testPackageLibPath/domain/rules/product_policy.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('ProductPolicy'),
        'ProductPolicy'.length,
        messageContainsAll: ["must end with 'Rules'"],
      ),
      lint(
        content.indexOf('counter = 0'),
        'counter'.length,
        messageContainsAll: ["must be 'final' or 'const'"],
      ),
      lint(
        content.indexOf('final ProductRepository _productRepository'),
        'final ProductRepository _productRepository'.length,
        messageContainsAll: ["must not depend on 'ProductRepository'"],
      ),
      lint(
        content.indexOf('check()'),
        'check'.length,
        messageContainsAll: ['must be synchronous and pure'],
      ),
      lint(
        content.indexOf("throw Exception('invalid')"),
        "throw Exception('invalid')".length,
        messageContainsAll: ['must not throw exceptions'],
      ),
    ]);
  }
}
