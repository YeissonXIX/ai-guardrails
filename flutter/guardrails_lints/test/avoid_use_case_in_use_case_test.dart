// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_use_case_in_use_case.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidUseCaseInUseCaseTest);
}

@reflectiveTest
class AvoidUseCaseInUseCaseTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidUseCaseInUseCase();
    super.setUp();

    newFile('$testPackageLibPath/domain/repositories/order_repository.dart', '''
abstract interface class OrderRepository {}
''');

    newFile('$testPackageLibPath/domain/use_cases/charge_payment_use_case.dart', '''
class ChargePaymentUseCase {
  Future<void> run() async {}
}
''');

    newFile('$testPackageLibPath/domain/use_cases/reserve_stock_use_case.dart', '''
class ReserveStockUseCase {}
''');
  }

  Future<void> test_useCaseDependingOnlyOnRepositories_isValid() async {
    final file = newFile(
      '$testPackageLibPath/domain/use_cases/place_order_use_case.dart',
      '''
import 'package:test/domain/repositories/order_repository.dart';

class PlaceOrderUseCase {
  final OrderRepository _orderRepository;

  const PlaceOrderUseCase(this._orderRepository);

  Object get debug => _orderRepository;
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_useCaseDependingOnAnotherUseCase_reportsLint() async {
    final content = '''
import 'package:test/domain/use_cases/charge_payment_use_case.dart';
import 'package:test/domain/use_cases/reserve_stock_use_case.dart';

class PlaceOrderUseCase {
  final ChargePaymentUseCase _chargePaymentUseCase;

  const PlaceOrderUseCase(
    this._chargePaymentUseCase,
    ReserveStockUseCase reserveStockUseCase,
  );

  Future<void> run(ChargePaymentUseCase fallbackUseCase) async {
    final localReserve = ReserveStockUseCase();
    await _chargePaymentUseCase.run();
    await fallbackUseCase.run();
    assert(localReserve.hashCode >= 0);
  }
}
''';
    final file = newFile(
      '$testPackageLibPath/domain/use_cases/place_order_use_case.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('final ChargePaymentUseCase _chargePaymentUseCase'),
        'final ChargePaymentUseCase _chargePaymentUseCase'.length,
        messageContainsAll: ["'ChargePaymentUseCase'"],
      ),
      lint(
        content.indexOf('ReserveStockUseCase reserveStockUseCase'),
        'ReserveStockUseCase reserveStockUseCase'.length,
        messageContainsAll: ["'ReserveStockUseCase'"],
      ),
      lint(
        content.indexOf('ChargePaymentUseCase fallbackUseCase'),
        'ChargePaymentUseCase fallbackUseCase'.length,
        messageContainsAll: ["'ChargePaymentUseCase'"],
      ),
      lint(
        content.indexOf('ReserveStockUseCase();'),
        'ReserveStockUseCase'.length,
        messageContainsAll: ["'ReserveStockUseCase'"],
      ),
    ]);
  }

  Future<void> test_viewModelDependingOnUseCases_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/pages/checkout/checkout_view_model.dart',
      '''
import 'package:test/domain/use_cases/charge_payment_use_case.dart';
import 'package:test/domain/use_cases/reserve_stock_use_case.dart';

class CheckoutViewModel {
  final ChargePaymentUseCase _chargePaymentUseCase;
  final ReserveStockUseCase _reserveStockUseCase;

  CheckoutViewModel(this._chargePaymentUseCase, this._reserveStockUseCase);

  Object get debug => (_chargePaymentUseCase, _reserveStockUseCase);
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }
}
