// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_watch_in_callbacks.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidWatchInCallbacksTest);
}

@reflectiveTest
class AvoidWatchInCallbacksTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidWatchInCallbacks();
    super.setUp();

    newFile('$testPackageLibPath/fake_flutter.dart', '''
class BuildContext {
  T read<T>() => throw UnimplementedError();
  T watch<T>() => throw UnimplementedError();
  R select<T, R>(R Function(T) selector) => throw UnimplementedError();
}

class Widget {}

class Button extends Widget {
  final void Function()? onPressed;
  final Widget Function(BuildContext)? builder;
  Button({this.onPressed, this.builder});
}

class OrderViewModel {
  bool get isLoading => false;
  void submit() {}
}
''');
  }

  Future<void> test_readInCallbackAndWatchInBuilder_areValid() async {
    final file = newFile(
      '$testPackageLibPath/pages/order/order_page.dart',
      '''
import 'package:test/fake_flutter.dart';

class OrderPage {
  Widget build(BuildContext context) {
    final isLoading = context.select<OrderViewModel, bool>((vm) => vm.isLoading);
    return Button(
      onPressed: isLoading ? null : () => context.read<OrderViewModel>().submit(),
      builder: (innerContext) {
        final vm = innerContext.watch<OrderViewModel>();
        assert(!vm.isLoading);
        return Widget();
      },
    );
  }
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_watchInCallbackTearOffAndHandler_reportLint() async {
    final content = '''
import 'package:test/fake_flutter.dart';

class BadOrderPage {
  Widget build(BuildContext context) {
    final viewModel = context.watch<OrderViewModel>();
    return Button(
      onPressed: () {
        context.watch<OrderViewModel>().submit();
        viewModel.submit();
      },
    );
  }

  Widget buildTearOff(BuildContext context) {
    final viewModel = context.watch<OrderViewModel>();
    return Button(onPressed: viewModel.submit);
  }

  void _handleTap(BuildContext context) {
    context.select<OrderViewModel, bool>((vm) => vm.isLoading);
  }
}
''';
    final file = newFile(
      '$testPackageLibPath/pages/order/bad_order_page.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('context.watch<OrderViewModel>()', content.indexOf('onPressed: ()')),
        'context.watch<OrderViewModel>()'.length,
      ),
      lint(
        content.indexOf('viewModel.submit()'),
        'viewModel.submit()'.length,
      ),
      lint(
        content.indexOf('viewModel.submit)'),
        'viewModel.submit'.length,
      ),
      lint(
        content.indexOf('context.select<OrderViewModel, bool>((vm) => vm.isLoading)'),
        'context.select<OrderViewModel, bool>((vm) => vm.isLoading)'.length,
      ),
    ]);
  }
}
