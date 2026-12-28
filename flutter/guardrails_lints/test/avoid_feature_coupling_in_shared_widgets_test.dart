// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_feature_coupling_in_shared_widgets.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidFeatureCouplingInSharedWidgetsTest);
}

@reflectiveTest
class AvoidFeatureCouplingInSharedWidgetsTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidFeatureCouplingInSharedWidgets();
    super.setUp();

    newFile('$testPackageLibPath/domain/models/order.dart', '''
class Order {
  const Order();
}
''');

    newFile('$testPackageLibPath/domain/repositories/order_repository.dart', '''
abstract interface class OrderRepository {}
''');

    newFile('$testPackageLibPath/domain/use_cases/submit_order_use_case.dart', '''
class SubmitOrderUseCase {}
''');

    newFile('$testPackageLibPath/pages/orders/orders_view_model.dart', '''
class OrdersViewModel {}
''');

    newFile('$testPackageLibPath/theme/app_spacing.dart', '''
abstract final class AppSpacing {
  static const double md = 16;
}
''');
  }

  Future<void> test_sharedWidgetUsingDomainModelsAndTheme_isValid() async {
    final file = newFile(
      '$testPackageLibPath/widgets/order_card.dart',
      '''
import 'package:test/domain/models/order.dart';
import 'package:test/theme/app_spacing.dart';

class OrderCard {
  final Order order;
  final double padding = AppSpacing.md;

  const OrderCard({required this.order});
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_featureScopedWidgetCanImportOwnViewModel() async {
    final file = newFile(
      '$testPackageLibPath/pages/orders/widgets/order_summary.dart',
      '''
import 'package:test/pages/orders/orders_view_model.dart';

class OrderSummary {
  final OrdersViewModel? vm;
  const OrderSummary({this.vm});
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_sharedWidgetImportingPagesVmRepoOrUseCase_reportsLint() async {
    final content = '''
import 'package:test/pages/orders/orders_view_model.dart';
import 'package:test/domain/repositories/order_repository.dart';
import 'package:test/domain/use_cases/submit_order_use_case.dart';

class BadSharedCard {
  final OrdersViewModel? vm;
  final OrderRepository? repo;
  final SubmitOrderUseCase? useCase;

  const BadSharedCard(this.vm, this.repo, this.useCase);
}
''';
    final file = newFile(
      '$testPackageLibPath/widgets/bad_shared_card.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf("'package:test/pages/orders/orders_view_model.dart'"),
        "'package:test/pages/orders/orders_view_model.dart'".length,
      ),
      lint(
        content.indexOf(
          "'package:test/domain/repositories/order_repository.dart'",
        ),
        "'package:test/domain/repositories/order_repository.dart'".length,
      ),
      lint(
        content.indexOf(
          "'package:test/domain/use_cases/submit_order_use_case.dart'",
        ),
        "'package:test/domain/use_cases/submit_order_use_case.dart'".length,
      ),
    ]);
  }

  Future<void> test_pageInjectingRepositoryDirectly_reportsLint() async {
    final content = '''
import 'package:test/domain/repositories/order_repository.dart';
import 'package:test/domain/use_cases/submit_order_use_case.dart';

class StatelessWidget {
  const StatelessWidget();
}

class OrdersPage extends StatelessWidget {
  final OrderRepository repository;

  const OrdersPage(this.repository, SubmitOrderUseCase useCase);
}
''';
    final file = newFile(
      '$testPackageLibPath/pages/orders/orders_page.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('final OrderRepository repository'),
        'final OrderRepository repository'.length,
      ),
      lint(
        content.indexOf('SubmitOrderUseCase useCase'),
        'SubmitOrderUseCase useCase'.length,
      ),
    ]);
  }
}
