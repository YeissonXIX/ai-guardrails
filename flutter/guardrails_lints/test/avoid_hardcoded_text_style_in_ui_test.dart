// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_hardcoded_text_style_in_ui.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidHardcodedTextStyleInUiTest);
}

@reflectiveTest
class AvoidHardcodedTextStyleInUiTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidHardcodedTextStyleInUi();
    super.setUp();

    newFile('$testPackageLibPath/fake_flutter.dart', '''
class FontWeight {
  static const bold = FontWeight();
  const FontWeight();
}

class TextStyle {
  final double? fontSize;
  final FontWeight? fontWeight;
  final Object? color;

  const TextStyle({this.fontSize, this.fontWeight, this.color});

  TextStyle copyWith({FontWeight? fontWeight}) => this;
}

class Text {
  final String data;
  final TextStyle? style;
  const Text(this.data, {this.style});
}

class TextSpan {
  final String text;
  final TextStyle? style;
  const TextSpan({required this.text, this.style});
}

class DefaultTextStyle {
  const DefaultTextStyle.merge({TextStyle? style, required Object child});
}
''');
  }

  Future<void> test_themeCopyWithAndAllowedDeltas_areValid() async {
    final file = newFile(
      '$testPackageLibPath/widgets/rich_label.dart',
      '''
import 'package:test/fake_flutter.dart';

Object buildLabel(TextStyle base) {
  final a = Text('hi', style: base.copyWith(fontWeight: FontWeight.bold));
  final b = const TextSpan(
    text: 'bold',
    style: TextStyle(fontWeight: FontWeight.bold),
  );
  final c = const DefaultTextStyle.merge(
    style: TextStyle(fontWeight: FontWeight.bold),
    child: Object(),
  );
  return [a, b, c];
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_directTextStyleAndHeavySpanStyle_reportLint() async {
    final content = '''
import 'package:test/fake_flutter.dart';

Object buildBad() {
  final a = const Text('hi', style: TextStyle(fontSize: 16));
  final b = const TextSpan(
    text: 'sized',
    style: TextStyle(fontSize: 18),
  );
  return [a, b];
}
''';
    final file = newFile(
      '$testPackageLibPath/pages/home/bad_label.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('TextStyle(fontSize: 16)'),
        'TextStyle(fontSize: 16)'.length,
      ),
      lint(
        content.indexOf('TextStyle(fontSize: 18)'),
        'TextStyle(fontSize: 18)'.length,
      ),
    ]);
  }
}
