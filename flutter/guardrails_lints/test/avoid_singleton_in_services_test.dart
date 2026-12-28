// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_singleton_in_services.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidSingletonInServicesTest);
}

@reflectiveTest
class AvoidSingletonInServicesTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidSingletonInServices();
    super.setUp();

    newFile('$testPackageLibPath/external/clients.dart', '''
class Supabase {
  Supabase._();
  static final Supabase instance = Supabase._();
  final String client = 'client';
}

class SharedPreferences {
  SharedPreferences._();
  static Future<SharedPreferences> getInstance() async => SharedPreferences._();
}

class GetIt {
  GetIt._();
  static final GetIt I = GetIt._();
  static final GetIt instance = GetIt._();
}

class CustomSdk {
  CustomSdk._();
  static CustomSdk get current => CustomSdk._();
}
''');

    newFile('$testPackageLibPath/models/cart_model.dart', '''
class CartModel {
  const CartModel();
  static const CartModel empty = CartModel();
}
''');
  }

  Future<void> test_injectedDependenciesAndDomainConstants_areValid() async {
    final file = newFile(
      '$testPackageLibPath/modules/app/services/cart_service.dart',
      '''
import 'package:test/external/clients.dart';
import 'package:test/models/cart_model.dart';

class CartService {
  CartService(this._supabase, this._prefs);

  static const String defaultKey = 'cart_v1';

  final Supabase _supabase;
  final SharedPreferences _prefs;

  CartModel loadEmpty() {
    final _ = (_supabase, _prefs, DateTime.now());
    return CartModel.empty;
  }
}
''',
    );

    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_accessingExternalSingletons_reportsLint() async {
    final content = '''
import 'package:test/external/clients.dart';
import 'package:test/external/clients.dart' as ext;

class OrderService {
  final client = Supabase.instance.client;
  final prefixed = ext.Supabase.instance.client;

  Future<void> init() async {
    final _ = await SharedPreferences.getInstance();
    final __ = await ext.SharedPreferences.getInstance();
    final ___ = GetIt.I;
    final ____ = CustomSdk.current;
  }
}
''';
    final file = newFile(
      '$testPackageLibPath/modules/app/services/order_service.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('Supabase.instance'), 'Supabase.instance'.length),
      lint(
        content.indexOf('ext.Supabase.instance'),
        'ext.Supabase.instance'.length,
      ),
      lint(
        content.indexOf('SharedPreferences.getInstance()'),
        'SharedPreferences.getInstance()'.length,
      ),
      lint(
        content.indexOf('ext.SharedPreferences.getInstance()'),
        'ext.SharedPreferences.getInstance()'.length,
      ),
      lint(content.indexOf('GetIt.I'), 'GetIt.I'.length),
      lint(content.indexOf('CustomSdk.current'), 'CustomSdk.current'.length),
    ]);
  }

  Future<void> test_declaringSingletonInsideService_reportsLint() async {
    final content = '''
class AuthService {
  AuthService._();

  static final AuthService _instance = AuthService._();
  static AuthService get instance => _instance;
}
''';
    final file = newFile(
      '$testPackageLibPath/modules/admin/services/auth_service.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('_instance'), '_instance'.length),
      lint(content.indexOf('instance =>'), 'instance'.length),
    ]);
  }

  Future<void> test_compositionRootAndTestDir_areIgnored() async {
    final configFile = newFile(
      '$testPackageLibPath/config/app_config.dart',
      '''
import 'package:test/external/clients.dart';

class AppConfig {
  Future<void> init() async {
    final _ = Supabase.instance.client;
    final __ = await SharedPreferences.getInstance();
  }
}
''',
    );
    await assertNoDiagnosticsInFile(configFile.path);

    final testFile = newFile(
      '$testPackageRootPath/test/services/cart_service_test.dart',
      '''
import 'package:test/external/clients.dart';

Future<void> helper() async {
  final _ = await SharedPreferences.getInstance();
}
''',
    );
    await assertNoDiagnosticsInFile(testFile.path);
  }
}
