// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/require_pure_domain_models.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(RequirePureDomainModelsTest);
}

@reflectiveTest
class RequirePureDomainModelsTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RequirePureDomainModels();
    super.setUp();
  }

  Future<void> test_immutablePureDomainModel_isValid() async {
    final file = newFile(
      '$testPackageLibPath/domain/models/product.dart',
      '''
class Product {
  final String id;
  final double price;

  const Product({required this.id, required this.price});

  bool get isExpensive => price > 100;
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_mutableNonConstAndJsonMethods_reportLint() async {
    final content = '''
class Product {
  String id;

  Product({required this.id});

  factory Product.fromJson(Map<String, dynamic> json) =>
      Product(id: json['id'] as String);

  Map<String, dynamic> toJson() => {'id': id};
}
''';
    final file = newFile(
      '$testPackageLibPath/domain/models/product.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('id;'),
        'id'.length,
        messageContainsAll: ["must be 'final' or 'const'"],
      ),
      lint(
        content.indexOf('Product({'),
        'Product'.length,
        messageContainsAll: ["must be 'const'"],
      ),
      lint(
        content.indexOf('Product.fromJson'),
        'Product.fromJson'.length,
        messageContainsAll: ["must not declare 'fromJson'"],
      ),
      lint(
        content.indexOf('toJson'),
        'toJson'.length,
        messageContainsAll: ["must not declare 'toJson'"],
      ),
    ]);
  }

  Future<void> test_serviceModelsFolder_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/data/services/models/product_response.dart',
      '''
class ProductResponse {
  final String id;

  const ProductResponse({required this.id});

  factory ProductResponse.fromJson(Map<String, dynamic> json) =>
      ProductResponse(id: json['id'] as String);
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }
}
