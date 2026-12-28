// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_external_io_in_utils.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidExternalIoInUtilsTest);
}

@reflectiveTest
class AvoidExternalIoInUtilsTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidExternalIoInUtils();
    super.setUp();

    newPackage('dio').addFile('lib/dio.dart', '''
class Dio {}
''');

    newPackage('sqflite').addFile('lib/sqflite.dart', '''
class Database {}
''');

    newPackage('sentry_flutter').addFile('lib/sentry_flutter.dart', '''
class Sentry {}
''');

    newPackage('intl').addFile('lib/intl.dart', '''
class DateFormat {
  const DateFormat(String pattern);
  String format(String rawValue) => rawValue;
}
''');

    writeTestPackageConfig2();
  }

  Future<void> test_pureDartAndFormattingPackages_areValid() async {
    final file = newFile(
      '$testPackageLibPath/core/utils/format_utils.dart',
      '''
import 'dart:async';
import 'dart:math';

import 'package:intl/intl.dart';

abstract final class FormatUtils {
  static String formatValue(int value) {
    final clamped = max(value, 0);
    return const DateFormat('0').format('\$clamped');
  }

  static Future<int> delayed(int value) => Future.value(value);
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_externalIoAndSdkImportsInUtils_reportLint() async {
    final content = '''
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:sqflite/sqflite.dart';

class BadInfraUtil {
  final File? file;
  final Dio? dio;
  final Sentry? sentry;
  final Database? database;

  const BadInfraUtil(this.file, this.dio, this.sentry, this.database);
}
''';
    final file = newFile(
      '$testPackageLibPath/core/utils/api_client.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf("'dart:io'"), "'dart:io'".length),
      lint(
        content.indexOf("'package:dio/dio.dart'"),
        "'package:dio/dio.dart'".length,
      ),
      lint(
        content.indexOf("'package:sentry_flutter/sentry_flutter.dart'"),
        "'package:sentry_flutter/sentry_flutter.dart'".length,
      ),
      lint(
        content.indexOf("'package:sqflite/sqflite.dart'"),
        "'package:sqflite/sqflite.dart'".length,
      ),
    ]);
  }

  Future<void> test_outsideUtils_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/data/services/product_service.dart',
      '''
import 'dart:io';

import 'package:dio/dio.dart';

class ProductService {
  final Dio _dio;
  final File? _cacheFile;

  const ProductService(this._dio, this._cacheFile);

  String debug() => '\${_dio.hashCode}-\${_cacheFile.hashCode}';
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }
}
