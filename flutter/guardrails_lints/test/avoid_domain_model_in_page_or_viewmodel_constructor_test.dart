// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_domain_model_in_page_or_viewmodel_constructor.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidDomainModelInPageOrViewModelConstructorTest);
}

@reflectiveTest
class AvoidDomainModelInPageOrViewModelConstructorTest
    extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidDomainModelInPageOrViewModelConstructor();
    super.setUp();

    newFile('$testPackageLibPath/domain/result.dart', '''
sealed class Result<T> {
  const Result();
}
''');

    newFile('$testPackageLibPath/domain/models/order.dart', '''
enum DeliveryMethod { homeDelivery, storePickup }

class Order {
  final String id;
  const Order(this.id);
}
''');

    newFile('$testPackageLibPath/fake_router.dart', '''
class BuildContext {
  void go(String path, {Object? extra}) {}
  void push(String path, {Object? extra}) {}
}
''');
  }

  Future<void> test_idEnumVisualChildAndNonModelDomainTypes_areValid() async {
    final file = newFile(
      '$testPackageLibPath/pages/order/order_details_page.dart',
      '''
import 'package:test/domain/models/order.dart';
import 'package:test/domain/result.dart';
import 'package:test/fake_router.dart';

class OrderDetailsViewModel {
  final String orderId;
  final DeliveryMethod initialMethod;
  final Result<String>? initialResult;

  const OrderDetailsViewModel({
    required this.orderId,
    required this.initialMethod,
    this.initialResult,
  });
}

class OrderCard {
  final Order order;
  const OrderCard({required this.order});
}

void navigate(BuildContext context) {
  context.push('/filter', extra: DeliveryMethod.homeDelivery);
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_domainModelInPageVmConstructorAndExtra_reportLint() async {
    final content = '''
import 'package:test/domain/models/order.dart';
import 'package:test/fake_router.dart';

class OrderDetailsPage {
  final Order order;
  const OrderDetailsPage({required this.order});
}

class OrderDetailsViewModel {
  final Order order;
  const OrderDetailsViewModel(this.order);
}

void openOrder(BuildContext context, Order order) {
  context.go('/orders/1', extra: order);
}
''';
    final file = newFile(
      '$testPackageLibPath/pages/order/bad_order_page.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('required this.order'),
        'required this.order'.length,
      ),
      lint(
        content.indexOf('this.order)'),
        'this.order'.length,
      ),
      lint(
        content.indexOf('extra: order'),
        'extra: order'.length,
      ),
    ]);
  }
}
