// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_returning_widgets.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidReturningWidgetsTest);
}

@reflectiveTest
class AvoidReturningWidgetsTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidReturningWidgets();
    super.setUp();

    newFile('$testPackageLibPath/fake_flutter.dart', '''
class Widget {
  const Widget();
}

class Text extends Widget {
  final String data;
  const Text(this.data);
}

class ListView extends Widget {
  final Widget Function(Object, int) itemBuilder;
  const ListView.builder({required this.itemBuilder});
}

abstract class StatelessWidget extends Widget {
  const StatelessWidget();
  Widget build(Object context);
}
''');
  }

  Future<void> test_overrideBuildAndBuilderTearOff_areValid() async {
    final file = newFile(
      '$testPackageLibPath/pages/home/home_page.dart',
      '''
import 'package:test/fake_flutter.dart';

class HomePage extends StatelessWidget {
  const HomePage();

  @override
  Widget build(Object context) {
    return ListView.builder(itemBuilder: _buildItem);
  }

  Widget _buildItem(Object context, int index) => Text('\$index');
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_helperMethodsAndFunctionsReturningWidgets_reportLint() async {
    final content = '''
import 'package:test/fake_flutter.dart';

Widget buildBanner() => const Text('hi');

class HomePage extends StatelessWidget {
  const HomePage();

  @override
  Widget build(Object context) => _buildHeader();

  Widget _buildHeader() => const Text('header');

  List<Widget> _buildActions() => const [Text('a')];
}
''';
    final file = newFile(
      '$testPackageLibPath/pages/home/bad_home_page.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('buildBanner'), 'buildBanner'.length),
      lint(content.indexOf('_buildHeader() =>'), '_buildHeader'.length),
      lint(content.indexOf('_buildActions'), '_buildActions'.length),
    ]);
  }

  Future<void> test_extensionReturningWidgetInUiHelpers_reportsLint() async {
    final content = '''
import 'package:test/fake_flutter.dart';

extension LabelDisplay on String {
  String get formatted => this;
  Widget get badge => Text(this);
  Widget buildChip() => Text(this);
}
''';
    final file = newFile(
      '$testPackageLibPath/ui/helpers/label_display.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('badge'), 'badge'.length),
      lint(content.indexOf('buildChip'), 'buildChip'.length),
    ]);
  }
}
