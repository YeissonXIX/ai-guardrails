// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/require_uri_encode_in_route_builders.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(RequireUriEncodeInRouteBuildersTest);
}

@reflectiveTest
class RequireUriEncodeInRouteBuildersTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RequireUriEncodeInRouteBuilders();
    super.setUp();

    newFile('$testPackageLibPath/fake_uri.dart', '''
class Uri {
  final String? path;
  final Map<String, String>? queryParameters;
  const Uri({this.path, this.queryParameters});
  static String encodeComponent(String component) => component;
}
''');
  }

  Future<void> test_encodedInterpolationLocalEncodedAndIntParam_areValid() async {
    final file = newFile(
      '$testPackageLibPath/router/app_routes.dart',
      '''
import 'dart:core' hide Uri;
import 'package:test/fake_uri.dart';

abstract final class AppRoutes {
  static String productDetails(String productId) =>
      '/products/\${Uri.encodeComponent(productId)}';

  static String categoryPath(String slug) {
    final encoded = Uri.encodeComponent(slug);
    return '/categories/\$encoded';
  }

  static String pagePath(int pageNumber) => '/page/\$pageNumber';

  static String searchPath(String query) =>
      Uri(path: '/search', queryParameters: {'q': query}).toString();
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_unencodedStringParameter_reportsLint() async {
    final content = '''
abstract final class AppRoutes {
  static String productDetails(String productId) => '/products/\$productId';

  static String formattedPath(String slug) => '/items/\${slug.toString()}';
}
''';
    final file = newFile(
      '$testPackageLibPath/router/app_routes.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf(r'$productId'), r'$productId'.length),
      lint(content.indexOf(r'${slug.toString()}'), r'${slug.toString()}'.length),
    ]);
  }
}
