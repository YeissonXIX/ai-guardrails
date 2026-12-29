// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/require_ui_layer_folder.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(RequireUiLayerFolderTest);
}

@reflectiveTest
class RequireUiLayerFolderTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RequireUiLayerFolder();
    super.setUp();
  }

  Future<void> test_filesNestedUnderRootUiFolders_areValid() async {
    final pageFile = newFile(
      '$testPackageLibPath/ui/pages/orders/orders_page.dart',
      'class OrdersPage {}',
    );
    final pageWidgetFile = newFile(
      '$testPackageLibPath/ui/pages/orders/widgets/order_tile.dart',
      'class OrderTile {}',
    );
    final sharedWidgetFile = newFile(
      '$testPackageLibPath/ui/widgets/primary_button.dart',
      'class PrimaryButton {}',
    );
    final helperFile = newFile(
      '$testPackageLibPath/ui/helpers/toast_helper.dart',
      'abstract final class ToastHelper {}',
    );

    await assertNoDiagnosticsInFile(pageFile.path);
    await assertNoDiagnosticsInFile(pageWidgetFile.path);
    await assertNoDiagnosticsInFile(sharedWidgetFile.path);
    await assertNoDiagnosticsInFile(helperFile.path);
  }

  Future<void> test_filesNestedUnderModuleUiFolders_areValid() async {
    final pageFile = newFile(
      '$testPackageLibPath/modules/admin/ui/pages/products/products_page.dart',
      'class ProductsPage {}',
    );
    final widgetFile = newFile(
      '$testPackageLibPath/modules/admin/ui/widgets/admin_scaffold.dart',
      'class AdminScaffold {}',
    );
    final helperFile = newFile(
      '$testPackageLibPath/modules/admin/ui/helpers/status_display.dart',
      'abstract final class StatusDisplay {}',
    );

    await assertNoDiagnosticsInFile(pageFile.path);
    await assertNoDiagnosticsInFile(widgetFile.path);
    await assertNoDiagnosticsInFile(helperFile.path);
  }

  Future<void> test_helpersInsideNonUiLayers_areValid() async {
    final utilsHelper = newFile(
      '$testPackageLibPath/utils/helpers/string_helper.dart',
      'abstract final class StringHelper {}',
    );
    final dataHelper = newFile(
      '$testPackageLibPath/data/services/helpers/json_helper.dart',
      'abstract final class JsonHelper {}',
    );
    final themeHelper = newFile(
      '$testPackageLibPath/theme/helpers/theme_helper.dart',
      'abstract final class ThemeHelper {}',
    );

    await assertNoDiagnosticsInFile(utilsHelper.path);
    await assertNoDiagnosticsInFile(dataHelper.path);
    await assertNoDiagnosticsInFile(themeHelper.path);
  }

  Future<void> test_rootPagesOutsideUi_reportsLint() async {
    final file = newFile('$testPackageLibPath/pages/home/home_page.dart', 'class HomePage {}');
    await assertDiagnosticsInFile(file.path, [lint(0, 5)]);
  }

  Future<void> test_rootWidgetsOutsideUi_reportsLint() async {
    final file = newFile(
      '$testPackageLibPath/widgets/primary_button.dart',
      'class PrimaryButton {}',
    );
    await assertDiagnosticsInFile(file.path, [lint(0, 5)]);
  }

  Future<void> test_rootHelpersOutsideUi_reportsLint() async {
    final file = newFile(
      '$testPackageLibPath/helpers/toast_helper.dart',
      'abstract final class ToastHelper {}',
    );
    await assertDiagnosticsInFile(file.path, [lint(0, 8)]);
  }

  Future<void> test_modulePagesWidgetsHelpersAndViewModelsOutsideUi_reportLint() async {
    final modulePage = newFile(
      '$testPackageLibPath/modules/admin/pages/complements/complements_page.dart',
      'class ComplementsPage {}',
    );
    final moduleWidget = newFile(
      '$testPackageLibPath/modules/admin/widgets/admin_scaffold.dart',
      'class AdminScaffold {}',
    );
    final moduleHelper = newFile(
      '$testPackageLibPath/modules/admin/helpers/admin_helper.dart',
      'abstract final class AdminHelper {}',
    );
    final moduleViewModel = newFile(
      '$testPackageLibPath/modules/admin/viewmodels/auth_view_model.dart',
      'class AuthViewModel {}',
    );

    await assertDiagnosticsInFile(modulePage.path, [lint(0, 5)]);
    await assertDiagnosticsInFile(moduleWidget.path, [lint(0, 5)]);
    await assertDiagnosticsInFile(moduleHelper.path, [lint(0, 8)]);
    await assertDiagnosticsInFile(moduleViewModel.path, [lint(0, 5)]);
  }

  Future<void> test_generatedFileOutsideUi_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/pages/home/home_page.g.dart',
      'class HomePageGenerated {}',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_misplacedPagesContainingNonUiFeatureNames_reportLint() async {
    final configPage = newFile(
      '$testPackageLibPath/pages/config/config_page.dart',
      'class ConfigPage {}',
    );
    final themePage = newFile(
      '$testPackageLibPath/pages/theme/theme_page.dart',
      'class ThemePage {}',
    );

    await assertDiagnosticsInFile(configPage.path, [lint(0, 5)]);
    await assertDiagnosticsInFile(themePage.path, [lint(0, 5)]);
  }
}
