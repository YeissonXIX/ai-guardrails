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

class Command0<T> {
  bool get running => false;
  Future<void> execute() async {}
}

class TextValue {
  String normalize() => '';
}

class OrderViewModel {
  bool get isLoading => false;
  final TextValue name = TextValue();
  final Command0<void> submitCommand = Command0<void>();
  void submit() {}
}
''');
  }

  Future<void> test_readInCallbackAndWatchInBuilder_areValid() async {
    final file = newFile('$testPackageLibPath/pages/order/order_page.dart', '''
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
''');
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
    final file = newFile('$testPackageLibPath/pages/order/bad_order_page.dart', content);

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('context.watch<OrderViewModel>()', content.indexOf('onPressed: ()')),
        'context.watch<OrderViewModel>()'.length,
      ),
      lint(content.indexOf('viewModel.submit()'), 'viewModel.submit()'.length),
      lint(content.indexOf('viewModel.submit)'), 'viewModel.submit'.length),
      lint(
        content.indexOf('context.select<OrderViewModel, bool>((vm) => vm.isLoading)'),
        'context.select<OrderViewModel, bool>((vm) => vm.isLoading)'.length,
      ),
    ]);
  }

  Future<void> test_commandExecuteViaWatchedViewModel_reportsLintAndReadIsValid() async {
    final content = '''
import 'package:test/fake_flutter.dart';

class CommandOrderPage {
  Widget buildValid(BuildContext context) {
    final viewModel = context.watch<OrderViewModel>();
    return Button(
      onPressed: viewModel.submitCommand.running
          ? null
          : () {
              final normalized = viewModel.name.normalize();
              assert(normalized.isEmpty);
              context.read<OrderViewModel>().submitCommand.execute();
            },
    );
  }

  Widget buildBadCallback(BuildContext context) {
    final viewModel = context.watch<OrderViewModel>();
    return Button(
      onPressed: () => viewModel.submitCommand.execute(),
    );
  }

  Widget buildBadTearOff(BuildContext context) {
    final viewModel = context.watch<OrderViewModel>();
    return Button(
      onPressed: viewModel.submitCommand.execute,
    );
  }
}
''';
    final file = newFile('$testPackageLibPath/ui/pages/order/command_order_page.dart', content);

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('viewModel.submitCommand.execute()'),
        'viewModel.submitCommand.execute()'.length,
      ),
      lint(
        content.indexOf('viewModel.submitCommand.execute,'),
        'viewModel.submitCommand.execute'.length,
      ),
    ]);
  }
}
