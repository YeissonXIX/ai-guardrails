// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_ui_in_viewmodel.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidUiInViewModelTest);
}

@reflectiveTest
class AvoidUiInViewModelTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidUiInViewModel();
    super.setUp();

    final flutterPkg = newPackage('flutter');
    flutterPkg.addFile('lib/foundation.dart', '''
class ChangeNotifier {
  void notifyListeners() {}
}
''');
    flutterPkg.addFile('lib/material.dart', '''
class Color {
  const Color(int value);
}
class IconData {
  const IconData(int codePoint);
}
class TextEditingController {}
class BuildContext {}
''');
    writeTestPackageConfig2();

    newFile('$testPackageLibPath/theme/app_colors.dart', '''
abstract final class AppColors {}
''');
  }

  Future<void> test_foundationAndTimerInViewModel_areValid() async {
    final file = newFile(
      '$testPackageLibPath/pages/otp/otp_view_model.dart',
      '''
import 'dart:async';

import 'package:flutter/foundation.dart';

class OtpViewModel extends ChangeNotifier {
  Timer? _countdown;

  void start() {
    _countdown = Timer(Duration.zero, notifyListeners);
    assert(_countdown != null);
  }
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_materialImportThemeImportAndUiTypes_reportLint() async {
    final content = '''
import 'package:flutter/material.dart';
import 'package:test/theme/app_colors.dart';

class ProfileViewModel {
  final TextEditingController nameController = TextEditingController();
  final Color badgeColor = const Color(0xFF000000);

  IconData get icon => const IconData(0);

  void open(BuildContext context) {
    assert(AppColors == AppColors && context == context);
  }
}
''';
    final file = newFile(
      '$testPackageLibPath/pages/profile/profile_view_model.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf("'package:flutter/material.dart'"),
        "'package:flutter/material.dart'".length,
      ),
      lint(
        content.indexOf("'package:test/theme/app_colors.dart'"),
        "'package:test/theme/app_colors.dart'".length,
      ),
      lint(
        content.indexOf('final TextEditingController nameController = TextEditingController()'),
        'final TextEditingController nameController = TextEditingController()'.length,
      ),
      lint(
        content.indexOf('final Color badgeColor = const Color(0xFF000000)'),
        'final Color badgeColor = const Color(0xFF000000)'.length,
      ),
      lint(
        content.indexOf('IconData get'),
        'IconData'.length,
      ),
      lint(
        content.indexOf('BuildContext context'),
        'BuildContext context'.length,
      ),
    ]);
  }

  Future<void> test_uiHelpersImportInViewModel_reportsLint() async {
    newFile('$testPackageLibPath/ui/helpers/order_display.dart', '''
extension OrderDisplay on String {
  String get label => this;
}
''');

    final content = '''
import 'package:test/ui/helpers/order_display.dart';

class OrdersViewModel {
  String title(String raw) => raw.label;
}
''';
    final file = newFile(
      '$testPackageLibPath/ui/pages/orders/orders_view_model.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf("'package:test/ui/helpers/order_display.dart'"),
        "'package:test/ui/helpers/order_display.dart'".length,
      ),
    ]);
  }
}
