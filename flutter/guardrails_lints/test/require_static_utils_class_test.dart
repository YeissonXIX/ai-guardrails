// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/require_static_utils_class.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(RequireStaticUtilsClassTest);
}

@reflectiveTest
class RequireStaticUtilsClassTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RequireStaticUtilsClass();
    super.setUp();
  }

  Future<void> test_abstractFinalStaticUtilsClass_isValid() async {
    final file = newFile(
      '$testPackageLibPath/core/utils/string_utils.dart',
      '''
abstract final class StringUtils {
  static const String ellipsis = '...';

  static String truncate(String value, int maxLength) {
    if (value.length <= maxLength) return value;
    return '\${value.substring(0, maxLength)}\$ellipsis';
  }
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_statefulHelperNotEndingInUtils_isAllowed() async {
    final file = newFile(
      '$testPackageLibPath/core/utils/debouncer.dart',
      '''
class Debouncer {
  final Duration duration;
  bool _isScheduled = false;

  Debouncer(this.duration);

  void run(void Function() action) {
    _isScheduled = true;
    action();
  }

  void cancel() {
    _isScheduled = false;
  }

  bool get isScheduled => _isScheduled;
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_nonAbstractFinalAndInstanceMembers_reportLint() async {
    final content = '''
class ColorUtils {
  final int defaultAlpha;

  ColorUtils(this.defaultAlpha);

  int toHex(String hexColor) => int.parse('0xff\$hexColor') + defaultAlpha;
}
''';
    final file = newFile(
      '$testPackageLibPath/core/utils/color_utils.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('ColorUtils'),
        'ColorUtils'.length,
        messageContainsAll: ["must be declared as 'abstract final class'"],
      ),
      lint(
        content.indexOf('defaultAlpha;'),
        'defaultAlpha'.length,
        messageContainsAll: ["must not declare instance field 'defaultAlpha'"],
      ),
      lint(
        content.indexOf('ColorUtils(this.defaultAlpha);'),
        'ColorUtils(this.defaultAlpha);'.length,
        messageContainsAll: ['must not declare public constructors'],
      ),
      lint(
        content.indexOf('toHex('),
        'toHex'.length,
        messageContainsAll: ["Method 'toHex'", "must be 'static'"],
      ),
    ]);
  }

  Future<void> test_outsideUtils_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/domain/rules/pricing_utils.dart',
      '''
class PricingUtils {
  final double rate;

  const PricingUtils(this.rate);

  double apply(double amount) => amount * rate;
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }
}
