// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_data_layer_in_ui.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidDataLayerInUiTest);
}

@reflectiveTest
class AvoidDataLayerInUiTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidDataLayerInUi();
    super.setUp();

    newPackage('http').addFile('lib/src/data/client.dart', '''
class Client {}
''');
    writeTestPackageConfig2();

    newFile('$testPackageLibPath/domain/models/order.dart', '''
class Order {
  const Order();
}
''');

    newFile('$testPackageLibPath/domain/repositories/order_repository.dart', '''
abstract interface class OrderRepository {}
''');

    newFile('$testPackageLibPath/data/services/order_service.dart', '''
class OrderService {}
''');

    newFile(
      '$testPackageLibPath/data/repositories/order_repository_remote.dart',
      '''
class OrderRepositoryRemote {}
''',
    );

    newFile('$testPackageLibPath/mappers/order_mapper.dart', '''
class OrderMapper {}
''');
  }

  Future<void> test_domainAndThirdPartyImports_areValid() async {
    final file = newFile(
      '$testPackageLibPath/pages/orders/orders_view_model.dart',
      '''
import 'package:http/src/data/client.dart';
import 'package:test/domain/models/order.dart';
import 'package:test/domain/repositories/order_repository.dart';

class OrdersViewModel {
  final OrderRepository repository;
  final Order? order;
  final Client? client;

  const OrdersViewModel(this.repository, {this.order, this.client});
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_dataServicesMappersAndConcreteRepoInUi_reportLint() async {
    final content = '''
import 'package:test/data/services/order_service.dart';
import 'package:test/data/repositories/order_repository_remote.dart';
import '../../mappers/order_mapper.dart';

class OrdersPage {
  final OrderService? service;
  final OrderRepositoryRemote? repo;
  final OrderMapper? mapper;

  const OrdersPage(this.service, this.repo, this.mapper);
}
''';
    final file = newFile(
      '$testPackageLibPath/pages/orders/orders_page.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf("'package:test/data/services/order_service.dart'"),
        "'package:test/data/services/order_service.dart'".length,
      ),
      lint(
        content.indexOf(
          "'package:test/data/repositories/order_repository_remote.dart'",
        ),
        "'package:test/data/repositories/order_repository_remote.dart'".length,
      ),
      lint(
        content.indexOf("'../../mappers/order_mapper.dart'"),
        "'../../mappers/order_mapper.dart'".length,
      ),
    ]);
  }

  Future<void> test_configFile_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/config/app_dependencies.dart',
      '''
import 'package:test/data/services/order_service.dart';

class AppDependencies {
  final OrderService service;
  const AppDependencies(this.service);
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_dataImportInUiHelpers_reportsLint() async {
    final content = '''
import 'package:test/data/services/order_service.dart';

abstract final class OrderDisplayHelper {
  static Object ref() => OrderService;
}
''';
    final file = newFile(
      '$testPackageLibPath/ui/helpers/order_display_helper.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf("'package:test/data/services/order_service.dart'"),
        "'package:test/data/services/order_service.dart'".length,
      ),
    ]);
  }

  Future<void> test_dataHelpersSubfolder_isNotTreatedAsUi() async {
    final dataHelper = newFile(
      '$testPackageLibPath/data/helpers/order_payload_helper.dart',
      '''
import 'package:test/data/services/order_service.dart';

abstract final class OrderPayloadHelper {
  static Object ref() => OrderService;
}
''',
    );
    await assertNoDiagnosticsInFile(dataHelper.path);

    final serviceHelper = newFile(
      '$testPackageLibPath/services/helpers/http_helper.dart',
      '''
import 'package:test/data/services/order_service.dart';

abstract final class HttpHelper {
  static Object ref() => OrderService;
}
''',
    );
    await assertNoDiagnosticsInFile(serviceHelper.path);
  }
}
