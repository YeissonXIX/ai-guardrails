// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_data_layer_in_router.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidDataLayerInRouterTest);
}

@reflectiveTest
class AvoidDataLayerInRouterTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidDataLayerInRouter();
    super.setUp();

    newPackage('go_router').addFile('lib/src/data/state.dart', '''
class GoRouterState {}
''');
    writeTestPackageConfig2();

    newFile('$testPackageLibPath/config/app_dependencies.dart', '''
class AppDependencies {
  const AppDependencies();
}
''');

    newFile('$testPackageLibPath/domain/repositories/product_repository.dart', '''
abstract interface class ProductRepository {}
''');

    newFile('$testPackageLibPath/data/services/product_service.dart', '''
class ProductService {}
''');

    newFile(
      '$testPackageLibPath/data/repositories/product_repository_remote.dart',
      '''
class ProductRepositoryRemote {}
''',
    );

    newFile('$testPackageLibPath/repositories/legacy_repository.dart', '''
class LegacyRepository {}
''');
  }

  Future<void> test_configDomainAndThirdPartyImports_areValid() async {
    final file = newFile(
      '$testPackageLibPath/router/app_router.dart',
      '''
import 'package:go_router/src/data/state.dart';
import 'package:test/config/app_dependencies.dart';
import 'package:test/domain/repositories/product_repository.dart';

class AppRouter {
  final AppDependencies dependencies;
  final ProductRepository? productRepository;
  final GoRouterState? state;

  const AppRouter(this.dependencies, this.productRepository, this.state);
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_dataServicesAndConcreteRepositories_reportLint() async {
    final content = '''
import 'package:test/data/services/product_service.dart';
import 'package:test/data/repositories/product_repository_remote.dart';
import '../repositories/legacy_repository.dart';

class AppRouter {
  final ProductService? productService;
  final ProductRepositoryRemote? productRepository;
  final LegacyRepository? legacyRepository;

  const AppRouter(
    this.productService,
    this.productRepository,
    this.legacyRepository,
  );
}
''';
    final file = newFile(
      '$testPackageLibPath/router/app_router.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf("'package:test/data/services/product_service.dart'"),
        "'package:test/data/services/product_service.dart'".length,
      ),
      lint(
        content.indexOf(
          "'package:test/data/repositories/product_repository_remote.dart'",
        ),
        "'package:test/data/repositories/product_repository_remote.dart'".length,
      ),
      lint(
        content.indexOf("'../repositories/legacy_repository.dart'"),
        "'../repositories/legacy_repository.dart'".length,
      ),
    ]);
  }

  Future<void> test_outsideRouter_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/config/app_dependencies.dart',
      '''
import 'package:test/data/services/product_service.dart';
import 'package:test/data/repositories/product_repository_remote.dart';

class AppDependencies {
  static Object build() => [ProductService(), ProductRepositoryRemote()];
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }
}
