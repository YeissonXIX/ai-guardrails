// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_viewmodel_creation_in_ui.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidViewModelCreationInUiTest);
}

@reflectiveTest
class AvoidViewModelCreationInUiTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidViewModelCreationInUi();
    super.setUp();

    newFile('$testPackageLibPath/pages/home/home_view_model.dart', '''
class HomeViewModel {}

class ChangeNotifierProvider<T> {
  final T Function(Object context) create;
  final Object child;

  const ChangeNotifierProvider({required this.create, required this.child});
}
''');
  }

  Future<void> test_instantiationInsideCreateCallback_isValid() async {
    final file = newFile(
      '$testPackageLibPath/pages/home/home_modal.dart',
      '''
import 'package:test/pages/home/home_view_model.dart';

Object buildModal() {
  return ChangeNotifierProvider(
    create: (_) => HomeViewModel(),
    child: Object(),
  );
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_directInstantiationInUi_reportsLint() async {
    final content = '''
import 'package:test/pages/home/home_view_model.dart';

class HomePage {
  final HomeViewModel viewModel = HomeViewModel();
}
''';
    final file = newFile(
      '$testPackageLibPath/pages/home/home_page.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('HomeViewModel()'),
        'HomeViewModel'.length,
      ),
    ]);
  }
}
