// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_side_effects_in_build.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidSideEffectsInBuildTest);
}

@reflectiveTest
class AvoidSideEffectsInBuildTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidSideEffectsInBuild();
    super.setUp();

    newFile('$testPackageLibPath/fake_flutter.dart', '''
class BuildContext {
  void go(String path) {}
}
class Widget {}
class TextEditingController {
  String text = '';
}
class State<T> {
  void setState(void Function() fn) {}
}
void showDialog({required BuildContext context}) {}
class Button extends Widget {
  final void Function() onPressed;
  Button({required this.onPressed});
}
''');
  }

  Future<void> test_sideEffectsInsideCallbacks_areValid() async {
    final file = newFile(
      '$testPackageLibPath/pages/home/home_page.dart',
      '''
import 'package:test/fake_flutter.dart';

class _HomeState extends State<Object> {
  final _controller = TextEditingController();
  int _count = 0;

  Widget build(BuildContext context) {
    final localLabel = 'Count: \$_count';
    assert(localLabel.isNotEmpty);
    return Button(
      onPressed: () {
        setState(() => _count++);
        _controller.text = '';
        showDialog(context: context);
        context.go('/next');
      },
    );
  }
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_directSideEffectsInBuild_reportLint() async {
    final content = '''
import 'package:test/fake_flutter.dart';

class _BadState extends State<Object> {
  final _controller = TextEditingController();
  int _count = 0;

  Widget build(BuildContext context) {
    _count = 1;
    _controller.text = 'abc';
    setState(() {});
    showDialog(context: context);
    context.go('/home');
    return Widget();
  }
}
''';
    final file = newFile(
      '$testPackageLibPath/pages/home/bad_page.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('_count = 1'), '_count = 1'.length),
      lint(
        content.indexOf("_controller.text = 'abc'"),
        "_controller.text = 'abc'".length,
      ),
      lint(content.indexOf('setState(() {})'), 'setState(() {})'.length),
      lint(
        content.indexOf('showDialog(context: context)'),
        'showDialog(context: context)'.length,
      ),
      lint(
        content.indexOf("context.go('/home')"),
        "context.go('/home')".length,
      ),
    ]);
  }
}
