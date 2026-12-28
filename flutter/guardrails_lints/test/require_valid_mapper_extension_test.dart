// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/require_valid_mapper_extension.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(RequireValidMapperExtensionTest);
}

@reflectiveTest
class RequireValidMapperExtensionTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RequireValidMapperExtension();
    super.setUp();
  }

  Future<void> test_namedExtensions_areValid() async {
    final file = newFile(
      '$testPackageLibPath/data/services/mappers/person_mapper.dart',
      '''
extension PersonResponseMapper on String {
  String toModel() => this;
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_mapperClassAndUnnamedExtension_reportLint() async {
    final content = '''
class PersonMapper {
  const PersonMapper();
}

extension on String {
  String toModel() => this;
}
''';
    final file = newFile(
      '$testPackageLibPath/data/services/mappers/person_mapper.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('PersonMapper'),
        'PersonMapper'.length,
        messageContainsAll: ["Do not declare class 'PersonMapper'"],
      ),
      lint(
        content.indexOf('extension on'),
        'extension'.length,
        messageContainsAll: ['must be named'],
      ),
    ]);
  }

  Future<void> test_outsideMappers_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/utils/string_extensions.dart',
      '''
extension on String {
  String shout() => toUpperCase();
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }
}
