// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_service_locator_in_config.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidServiceLocatorInConfigTest);
}

@reflectiveTest
class AvoidServiceLocatorInConfigTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidServiceLocatorInConfig();
    super.setUp();

    newPackage('get_it').addFile('lib/get_it.dart', '''
class GetIt {
  static final GetIt instance = GetIt();
}
''');
    newPackage('injectable').addFile('lib/injectable.dart', '''
const injectable = Object();
''');
    writeTestPackageConfig2();
  }

  Future<void> test_manualWiringWithoutServiceLocator_isValid() async {
    final file = newFile(
      '$testPackageLibPath/config/app_dependencies.dart',
      '''
class AppDependencies {
  const AppDependencies();
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_serviceLocatorImportInConfig_reportsLint() async {
    final content = '''
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

class AppDependencies {
  final GetIt locator = GetIt.instance;
  final Object marker = injectable;
}
''';
    final file = newFile(
      '$testPackageLibPath/config/app_dependencies.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf("'package:get_it/get_it.dart'"),
        "'package:get_it/get_it.dart'".length,
      ),
      lint(
        content.indexOf("'package:injectable/injectable.dart'"),
        "'package:injectable/injectable.dart'".length,
      ),
    ]);
  }

  Future<void> test_outsideConfig_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/pages/legacy_page.dart',
      '''
import 'package:get_it/get_it.dart';

class LegacyPage {
  final GetIt locator = GetIt.instance;
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }
}
