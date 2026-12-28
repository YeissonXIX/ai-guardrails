// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_data_layer_in_domain.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidDataLayerInDomainTest);
}

@reflectiveTest
class AvoidDataLayerInDomainTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidDataLayerInDomain();
    super.setUp();

    newFile('$testPackageLibPath/domain/models/product.dart', '''
class Product {
  final String id;

  const Product({required this.id});
}
''');

    newFile('$testPackageLibPath/data/services/product_service.dart', '''
class ProductService {}
''');

    newFile('$testPackageLibPath/data/services/models/product_response.dart', '''
class ProductResponse {}
''');

    newFile('$testPackageLibPath/data/repositories/product_repository_remote.dart', '''
class ProductRepositoryRemote {}
''');
  }

  Future<void> test_pureDomainImports_areValid() async {
    final file = newFile(
      '$testPackageLibPath/domain/rules/product_rules.dart',
      '''
import 'dart:math';
import 'package:test/domain/models/product.dart';

class ProductRules {
  final Product _product;

  const ProductRules(this._product);

  int score() => max(_product.id.length, 1);
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_dataAndFlutterImportsInDomain_reportLint() async {
    final content = '''
import 'package:test/data/repositories/product_repository_remote.dart';
import 'package:test/data/services/models/product_response.dart';
import 'package:test/data/services/product_service.dart';

class BadDomainFile {
  final ProductService? service;
  final ProductResponse? response;
  final ProductRepositoryRemote? repo;

  const BadDomainFile(this.service, this.response, this.repo);
}
''';
    final file = newFile(
      '$testPackageLibPath/domain/use_cases/bad_use_case.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf(
          "'package:test/data/repositories/product_repository_remote.dart'",
        ),
        "'package:test/data/repositories/product_repository_remote.dart'".length,
      ),
      lint(
        content.indexOf(
          "'package:test/data/services/models/product_response.dart'",
        ),
        "'package:test/data/services/models/product_response.dart'".length,
      ),
      lint(
        content.indexOf("'package:test/data/services/product_service.dart'"),
        "'package:test/data/services/product_service.dart'".length,
      ),
    ]);
  }

  Future<void> test_outsideDomain_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/data/repositories/product_repository_impl.dart',
      '''
import 'package:test/data/services/product_service.dart';

class ProductRepositoryImpl {
  final ProductService _service;

  const ProductRepositoryImpl(this._service);

  ProductService get debug => _service;
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }
}
