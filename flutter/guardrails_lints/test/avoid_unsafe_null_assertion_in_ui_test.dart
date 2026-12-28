// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_unsafe_null_assertion_in_ui.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidUnsafeNullAssertionInUiTest);
}

@reflectiveTest
class AvoidUnsafeNullAssertionInUiTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidUnsafeNullAssertionInUi();
    super.setUp();

    newFile('$testPackageLibPath/fake_flutter.dart', '''
class FormState {
  bool validate() => true;
}

class GlobalKey<T> {
  T? get currentState => null;
}

class OrderViewModel {
  String? get selectedId => null;
}
''');
  }

  Future<void> test_guardedAccessAndWidgetFieldBang_areValid() async {
    final file = newFile(
      '$testPackageLibPath/pages/order/order_page.dart',
      '''
import 'package:test/fake_flutter.dart';

class OrderPage {
  final String? subtitle;
  final _formKey = GlobalKey<FormState>();

  OrderPage({this.subtitle});

  String? render(OrderViewModel viewModel) {
    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) return null;
    if (viewModel.selectedId case final id?) return id;
    if (subtitle != null) return subtitle!;
    return null;
  }
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_currentStateAndViewModelBang_reportLint() async {
    final content = '''
import 'package:test/fake_flutter.dart';

class BadOrderPage {
  final _formKey = GlobalKey<FormState>();

  String submit(OrderViewModel viewModel) {
    _formKey.currentState!.validate();
    return viewModel.selectedId!;
  }
}
''';
    final file = newFile(
      '$testPackageLibPath/pages/order/bad_order_page.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('_formKey.currentState!'),
        '_formKey.currentState!'.length,
      ),
      lint(
        content.indexOf('viewModel.selectedId!'),
        'viewModel.selectedId!'.length,
      ),
    ]);
  }
}
