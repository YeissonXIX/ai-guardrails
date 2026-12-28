// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_state_in_services.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidStateInServicesTest);
}

@reflectiveTest
class AvoidStateInServicesTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidStateInServices();
    super.setUp();
  }

  Future<void> test_statelessServiceWithFinalFields_isValid() async {
    final file = newFile(
      '$testPackageLibPath/data/services/product_service.dart',
      '''
class ProductService {
  static const String endpoint = '/products';
  final String _baseUrl;

  const ProductService(this._baseUrl);

  String url() => '\$_baseUrl\$endpoint';
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_mutableFieldInService_reportsLint() async {
    final content = '''
class ProductService {
  List<String> _cachedIds = [];

  List<String> get cachedIds => _cachedIds;
}
''';
    final file = newFile(
      '$testPackageLibPath/data/services/product_service.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('_cachedIds ='),
        '_cachedIds'.length,
        messageContainsAll: ['services must be stateless'],
      ),
    ]);
  }

  Future<void> test_mutableCacheInRepository_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/data/repositories/product_repository_remote.dart',
      '''
class ProductRepositoryRemote {
  List<String> _cachedIds = [];

  List<String> get cachedIds => _cachedIds;
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }
}
