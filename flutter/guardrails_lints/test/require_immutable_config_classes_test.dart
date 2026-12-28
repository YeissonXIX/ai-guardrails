// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/require_immutable_config_classes.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(RequireImmutableConfigClassesTest);
}

@reflectiveTest
class RequireImmutableConfigClassesTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RequireImmutableConfigClasses();
    super.setUp();
  }

  Future<void> test_immutableEnvironmentAndDependencies_areValid() async {
    final file = newFile(
      '$testPackageLibPath/config/app_dependencies.dart',
      '''
class AppEnvironment {
  final String backendBaseUrl;
  static const String defaultDatabaseName = 'app.db';

  const AppEnvironment({required this.backendBaseUrl});

  factory AppEnvironment.fromDartDefines() => const AppEnvironment(
    backendBaseUrl: String.fromEnvironment('BACKEND_BASE_URL'),
  );
}

class AppDependencies {
  final String repositoryName;

  const AppDependencies._({required this.repositoryName});

  static Future<AppDependencies> create(AppEnvironment environment) async {
    return AppDependencies._(repositoryName: environment.backendBaseUrl);
  }

  Future<void> dispose() async {}
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_lateFieldsMutableFieldsSetupAndSingletons_reportLint() async {
    final content = '''
class AppConfig {
  static AppConfig? instance;
  late final String apiUrl;
  String? sentryDsn;

  AppConfig();

  static AppConfig get shared => instance!;

  Future<void> setup() async {
    apiUrl = 'https://example.com';
    sentryDsn = 'dsn';
  }
}
''';
    final file = newFile(
      '$testPackageLibPath/config/app_config.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('instance;'),
        'instance'.length,
        messageContainsAll: ["Static field 'instance'", "must be 'const'"],
      ),
      lint(
        content.indexOf('apiUrl;'),
        'apiUrl'.length,
        messageContainsAll: ["Field 'apiUrl'", "must not use 'late'"],
      ),
      lint(
        content.indexOf('sentryDsn;'),
        'sentryDsn'.length,
        messageContainsAll: ["Field 'sentryDsn'", "must be 'final'"],
      ),
      lint(
        content.indexOf('AppConfig();'),
        'AppConfig'.length,
        messageContainsAll: ["Constructor of config class 'AppConfig'", "must be 'const'"],
      ),
      lint(
        content.indexOf('shared =>'),
        'shared'.length,
        messageContainsAll: ["static singleton getter 'shared'"],
      ),
      lint(
        content.indexOf('setup()'),
        'setup'.length,
        messageContainsAll: ["mutable setup method 'setup'"],
      ),
    ]);
  }

  Future<void> test_outsideConfig_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/pages/home_controller.dart',
      '''
class HomeController {
  late final String title;
  String? subtitle;

  HomeController();

  void init() {
    title = 'Home';
  }
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }
}
