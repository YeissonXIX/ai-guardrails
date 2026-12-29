// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_layer_imports_in_utils.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidLayerImportsInUtilsTest);
}

@reflectiveTest
class AvoidLayerImportsInUtilsTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidLayerImportsInUtils();
    super.setUp();

    newPackage('intl').addFile('lib/src/data/dates.dart', '''
const String defaultDateLocale = 'en_US';
''');
    writeTestPackageConfig2();

    newFile('$testPackageLibPath/core/utils/string_utils.dart', '''
abstract final class StringUtils {
  static bool isBlank(String? value) => value == null || value.trim().isEmpty;
}
''');

    newFile('$testPackageLibPath/domain/models/product.dart', '''
class Product {
  final String id;

  const Product({required this.id});
}
''');

    newFile('$testPackageLibPath/data/services/auth_service.dart', '''
class AuthService {}
''');

    newFile('$testPackageLibPath/data/repositories/product_repository.dart', '''
class ProductRepository {}
''');

    newFile('$testPackageLibPath/pages/home_page.dart', '''
class HomePage {}
''');

    newFile('$testPackageLibPath/helpers/order_display_helper.dart', '''
abstract final class OrderDisplayHelper {}
''');
  }

  Future<void> test_pureDartSiblingUtilsAndThirdPartyImports_areValid() async {
    final file = newFile(
      '$testPackageLibPath/core/utils/format_utils.dart',
      '''
import 'dart:math';

import 'package:intl/src/data/dates.dart';
import 'package:test/core/utils/string_utils.dart';

abstract final class FormatUtils {
  static String formatLabel(String? value) {
    if (StringUtils.isBlank(value)) return defaultDateLocale;
    return value!.substring(0, min(value.length, 10));
  }
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_appLayerImportsInUtils_reportLint() async {
    final content = '''
import 'package:test/domain/models/product.dart';
import 'package:test/data/services/auth_service.dart';
import 'package:test/data/repositories/product_repository.dart';
import '../../pages/home_page.dart';

class BadUtil {
  final Product? product;
  final AuthService? authService;
  final ProductRepository? productRepository;
  final HomePage? homePage;

  const BadUtil(
    this.product,
    this.authService,
    this.productRepository,
    this.homePage,
  );
}
''';
    final file = newFile(
      '$testPackageLibPath/core/utils/bad_util.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf("'package:test/domain/models/product.dart'"),
        "'package:test/domain/models/product.dart'".length,
      ),
      lint(
        content.indexOf("'package:test/data/services/auth_service.dart'"),
        "'package:test/data/services/auth_service.dart'".length,
      ),
      lint(
        content.indexOf(
          "'package:test/data/repositories/product_repository.dart'",
        ),
        "'package:test/data/repositories/product_repository.dart'".length,
      ),
      lint(
        content.indexOf("'../../pages/home_page.dart'"),
        "'../../pages/home_page.dart'".length,
      ),
    ]);
  }

  Future<void> test_helpersImportInUtils_reportsLint() async {
    final content = '''
import 'package:test/helpers/order_display_helper.dart';

abstract final class BadHelperUtil {
  static Object ref() => OrderDisplayHelper;
}
''';
    final file = newFile(
      '$testPackageLibPath/utils/bad_helper_util.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf("'package:test/helpers/order_display_helper.dart'"),
        "'package:test/helpers/order_display_helper.dart'".length,
      ),
    ]);
  }

  Future<void> test_nestedUtilsHelpersImport_isValid() async {
    newFile('$testPackageLibPath/utils/helpers/string_helper.dart', '''
abstract final class StringHelper {}
''');
    final file = newFile(
      '$testPackageLibPath/utils/date_utils.dart',
      '''
import 'package:test/utils/helpers/string_helper.dart';
import 'helpers/string_helper.dart' as rel;

abstract final class DateUtils {
  static Object refs() => [StringHelper, rel.StringHelper];
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_outsideUtils_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/data/repositories/order_repository.dart',
      '''
import 'package:test/data/services/auth_service.dart';
import 'package:test/domain/models/product.dart';

class OrderRepository {
  final AuthService _authService;

  const OrderRepository(this._authService);

  Product makeProduct() => Product(id: _authService.hashCode.toString());
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }
}
