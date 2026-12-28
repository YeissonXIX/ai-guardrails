// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_repository_in_repository.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidRepositoryInRepositoryTest);
}

@reflectiveTest
class AvoidRepositoryInRepositoryTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidRepositoryInRepository();
    super.setUp();

    newFile('$testPackageLibPath/data/services/product_service.dart', '''
class ProductService {}
''');

    newFile('$testPackageLibPath/domain/repositories/product_repository.dart', '''
abstract interface class ProductRepository {}
''');

    newFile('$testPackageLibPath/domain/repositories/category_repository.dart', '''
abstract interface class CategoryRepository {}
''');
  }

  Future<void> test_repositoryDependingOnlyOnServices_isValid() async {
    final file = newFile(
      '$testPackageLibPath/data/repositories/product_repository_remote.dart',
      '''
import 'package:test/data/services/product_service.dart';
import 'package:test/domain/repositories/product_repository.dart';

class ProductRepositoryRemote implements ProductRepository {
  final ProductService _productService;

  const ProductRepositoryRemote(this._productService);

  ProductService get service => _productService;
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_repositoryDependingOnAnotherRepository_reportsLint() async {
    final content = '''
import 'package:test/data/services/product_service.dart';
import 'package:test/domain/repositories/category_repository.dart';
import 'package:test/domain/repositories/product_repository.dart';

class ProductRepositoryRemote implements ProductRepository {
  final ProductService _productService;
  final CategoryRepository _categoryRepository;

  const ProductRepositoryRemote(
    this._productService,
    this._categoryRepository,
  );

  Object get debug => (_productService, _categoryRepository);
}
''';
    final file = newFile(
      '$testPackageLibPath/data/repositories/product_repository_remote.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('final CategoryRepository _categoryRepository'),
        'final CategoryRepository _categoryRepository'.length,
        messageContainsAll: ["'CategoryRepository'"],
      ),
    ]);
  }

  Future<void> test_repositoryMethodParamAndInstantiation_reportLint() async {
    newFile(
      '$testPackageLibPath/data/repositories/category_repository_remote.dart',
      '''
import 'package:test/domain/repositories/category_repository.dart';

class CategoryRepositoryRemote implements CategoryRepository {}
''',
    );

    final content = '''
import 'package:test/data/repositories/category_repository_remote.dart';
import 'package:test/domain/repositories/category_repository.dart';
import 'package:test/domain/repositories/product_repository.dart';

class ProductRepositoryRemote implements ProductRepository {
  void syncWith(CategoryRepository categoryRepository) {
    final localRepository = CategoryRepositoryRemote();
    assert(categoryRepository.hashCode >= 0 && localRepository.hashCode >= 0);
  }
}
''';
    final file = newFile(
      '$testPackageLibPath/data/repositories/product_repository_remote.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('CategoryRepository categoryRepository'),
        'CategoryRepository categoryRepository'.length,
        messageContainsAll: ["'CategoryRepository'"],
      ),
      lint(
        content.indexOf('CategoryRepositoryRemote();'),
        'CategoryRepositoryRemote'.length,
        messageContainsAll: ["'CategoryRepositoryRemote'"],
      ),
    ]);
  }

  Future<void> test_useCaseDependingOnRepositories_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/domain/use_cases/sync_use_case.dart',
      '''
import 'package:test/domain/repositories/category_repository.dart';
import 'package:test/domain/repositories/product_repository.dart';

class SyncUseCase {
  final ProductRepository _productRepository;
  final CategoryRepository _categoryRepository;

  const SyncUseCase(this._productRepository, this._categoryRepository);

  Object get debug => (_productRepository, _categoryRepository);
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }
}
