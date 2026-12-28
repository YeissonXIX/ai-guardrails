// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_viewmodel_in_viewmodel.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidViewModelInViewModelTest);
}

@reflectiveTest
class AvoidViewModelInViewModelTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidViewModelInViewModel();
    super.setUp();

    newFile('$testPackageLibPath/domain/repositories/cart_repository.dart', '''
abstract interface class CartRepository {}
''');

    newFile('$testPackageLibPath/pages/cart/cart_view_model.dart', '''
class CartViewModel {
  void refresh() {}
}
''');

    newFile('$testPackageLibPath/pages/checkout/checkout_coordinator.dart', '''
class CheckoutCoordinator {}
''');
  }

  Future<void> test_viewModelDependingOnlyOnRepository_isValid() async {
    final file = newFile(
      '$testPackageLibPath/pages/home/home_view_model.dart',
      '''
import 'package:test/domain/repositories/cart_repository.dart';

class HomeViewModel {
  final CartRepository _cartRepository;

  HomeViewModel(this._cartRepository);

  Object get debug => _cartRepository;
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_viewModelFieldMethodParamAndInstantiation_reportLint() async {
    final content = '''
import 'package:test/pages/cart/cart_view_model.dart';
import 'package:test/pages/checkout/checkout_coordinator.dart';

class HomeViewModel {
  final CartViewModel _cartViewModel;

  HomeViewModel(this._cartViewModel, CheckoutCoordinator coordinator) {
    assert(coordinator.hashCode >= 0);
  }

  void syncWith(CartViewModel otherViewModel) {
    final nested = CheckoutCoordinator();
    _cartViewModel.refresh();
    otherViewModel.refresh();
    assert(nested.hashCode >= 0);
  }
}
''';
    final file = newFile(
      '$testPackageLibPath/pages/home/home_view_model.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('final CartViewModel _cartViewModel'),
        'final CartViewModel _cartViewModel'.length,
        messageContainsAll: ["'CartViewModel'"],
      ),
      lint(
        content.indexOf('CheckoutCoordinator coordinator'),
        'CheckoutCoordinator coordinator'.length,
        messageContainsAll: ["'CheckoutCoordinator'"],
      ),
      lint(
        content.indexOf('CartViewModel otherViewModel'),
        'CartViewModel otherViewModel'.length,
        messageContainsAll: ["'CartViewModel'"],
      ),
      lint(
        content.indexOf('CheckoutCoordinator();'),
        'CheckoutCoordinator'.length,
        messageContainsAll: ["'CheckoutCoordinator'"],
      ),
    ]);
  }

  Future<void> test_nonViewModelWidgetDependingOnViewModel_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/pages/home/home_page.dart',
      '''
import 'package:test/pages/cart/cart_view_model.dart';

class HomePage {
  final CartViewModel cartViewModel;

  const HomePage(this.cartViewModel);
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }
}
