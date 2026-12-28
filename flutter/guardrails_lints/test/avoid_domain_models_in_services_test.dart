// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_domain_models_in_services.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidDomainModelsInServicesTest);
}

@reflectiveTest
class AvoidDomainModelsInServicesTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidDomainModelsInServices();
    super.setUp();

    newFile('$testPackageLibPath/utils/result.dart', '''
sealed class Result<T> {
  const Result();
  const factory Result.ok(T value) = Ok._;
}

final class Ok<T> extends Result<T> {
  final T value;

  const Ok._(this.value);
}
''');

    newFile('$testPackageLibPath/domain/models/product.dart', '''
enum ProductStatus { active, archived }

class Product {
  final String id;

  const Product({required this.id});
}
''');

    newFile('$testPackageLibPath/data/services/models/product_response.dart', '''
class ProductResponse {
  final String id;

  const ProductResponse({required this.id});
}
''');

    newFile(
      '$testPackageLibPath/data/services/models/create_product_request.dart',
      '''
class CreateProductRequest {
  final String id;

  const CreateProductRequest({required this.id});
}
''',
    );
  }

  Future<void> test_serviceUsingResponseRequestAndEnums_isValid() async {
    final file = newFile(
      '$testPackageLibPath/data/services/product_service.dart',
      '''
import 'package:test/data/services/models/create_product_request.dart';
import 'package:test/data/services/models/product_response.dart';
import 'package:test/domain/models/product.dart';
import 'package:test/utils/result.dart';

class ProductService {
  Future<Result<List<ProductResponse>>> getProducts(ProductStatus status) async =>
      const Result.ok([]);

  Future<Result<ProductResponse>> createProduct(
    CreateProductRequest request,
  ) async => const Result.ok(ProductResponse(id: '1'));
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_serviceReturningOrAcceptingDomainModel_reportsLint() async {
    final content = '''
import 'package:test/domain/models/product.dart';
import 'package:test/utils/result.dart';

class ProductService {
  Future<Result<List<Product>>> getProducts() async => const Result.ok([]);

  Future<Result<void>> createProduct(Product product) async =>
      const Result.ok(null);
}
''';
    final file = newFile(
      '$testPackageLibPath/data/services/product_service.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('Future<Result<List<Product>>>'),
        'Future<Result<List<Product>>>'.length,
        messageContainsAll: ["must not return domain model 'Product'"],
      ),
      lint(
        content.indexOf('Product product'),
        'Product product'.length,
        messageContainsAll: ["must not accept domain model 'Product'"],
      ),
    ]);
  }

  Future<void> test_repositoryUsingDomainModels_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/data/repositories/product_repository.dart',
      '''
import 'package:test/domain/models/product.dart';
import 'package:test/utils/result.dart';

class ProductRepositoryRemote {
  Future<Result<Product>> createProduct(Product product) async =>
      Result.ok(product);
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }
}
