// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_config_in_app_layers.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidConfigInAppLayersTest);
}

@reflectiveTest
class AvoidConfigInAppLayersTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidConfigInAppLayers();
    super.setUp();

    newPackage('third_party').addFile('lib/config/settings.dart', '''
const String externalSetting = 'ok';
''');
    writeTestPackageConfig2();

    newFile('$testPackageLibPath/config/app_environment.dart', '''
class AppEnvironment {
  const AppEnvironment();
}
''');

    newFile('$testPackageLibPath/config/app_dependencies.dart', '''
import 'package:test/config/app_environment.dart';

class AppDependencies {
  final AppEnvironment environment;

  const AppDependencies(this.environment);
}
''');
  }

  Future<void> test_mainRouterAndConfigSiblingImports_areValid() async {
    final mainFile = newFile(
      '$testPackageLibPath/main.dart',
      '''
import 'package:test/config/app_dependencies.dart';
import 'package:test/config/app_environment.dart';

AppDependencies createDeps() => const AppDependencies(AppEnvironment());
''',
    );

    final routerFile = newFile(
      '$testPackageLibPath/router/app_router.dart',
      '''
import 'package:test/config/app_dependencies.dart';

class AppRouter {
  final AppDependencies dependencies;

  const AppRouter(this.dependencies);
}
''',
    );

    final siblingConfigFile = newFile(
      '$testPackageLibPath/config/config_barrel.dart',
      '''
export 'package:test/config/app_dependencies.dart';
''',
    );

    await assertNoDiagnosticsInFile(mainFile.path);
    await assertNoDiagnosticsInFile(routerFile.path);
    await assertNoDiagnosticsInFile(siblingConfigFile.path);
  }

  Future<void> test_thirdPartyConfigPackageImportInPage_isValid() async {
    final file = newFile(
      '$testPackageLibPath/pages/home_page.dart',
      '''
import 'package:third_party/config/settings.dart';

class HomePage {
  String label() => externalSetting;
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_pageDomainAndDataImportingConfig_reportLint() async {
    final pageContent = '''
import 'package:test/config/app_dependencies.dart';

class HomePage {
  final AppDependencies dependencies;

  const HomePage(this.dependencies);
}
''';
    final pageFile = newFile(
      '$testPackageLibPath/pages/home_page.dart',
      pageContent,
    );

    final repositoryContent = '''
import '../../config/app_environment.dart';

class TripRepositoryRemote {
  final AppEnvironment environment;

  const TripRepositoryRemote(this.environment);
}
''';
    final repositoryFile = newFile(
      '$testPackageLibPath/data/repositories/trip_repository_remote.dart',
      repositoryContent,
    );

    await assertDiagnosticsInFile(pageFile.path, [
      lint(
        pageContent.indexOf("'package:test/config/app_dependencies.dart'"),
        "'package:test/config/app_dependencies.dart'".length,
      ),
    ]);

    await assertDiagnosticsInFile(repositoryFile.path, [
      lint(
        repositoryContent.indexOf("'../../config/app_environment.dart'"),
        "'../../config/app_environment.dart'".length,
      ),
    ]);
  }
}
