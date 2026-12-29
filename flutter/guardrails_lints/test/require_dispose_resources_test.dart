// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/require_dispose_resources.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(RequireDisposeResourcesTest);
}

@reflectiveTest
class RequireDisposeResourcesTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RequireDisposeResources();
    super.setUp();

    newFile('$testPackageLibPath/fake_flutter.dart', '''
class ChangeNotifier {
  void dispose() {}
}

class State<T> {
  T get widget => throw UnimplementedError();
  void dispose() {}
}

class TextEditingController {
  void dispose() {}
}

class FocusNode {
  void dispose() {}
}

class Timer {
  Timer(Duration duration, void Function() callback);
  void cancel() {}
}

class ValueNotifier<T> extends ChangeNotifier {
  T value;
  ValueNotifier(this.value);
}

abstract class Command<T> extends ChangeNotifier {
  void addListener(void Function() listener) {}
  void removeListener(void Function() listener) {}
}

class Command0<T> extends Command<T> {
  Command0(Future<T> Function() action);
}

class Command1<T, A> extends Command<T> {
  Command1(Future<T> Function(A) action);
}
''');
  }

  Future<void> test_properlyDisposedAndInjectedResources_areValid() async {
    final file = newFile('$testPackageLibPath/pages/login/login_view_model.dart', '''
import 'dart:async' hide Timer;

import 'package:test/fake_flutter.dart';

class LoginViewModel extends ChangeNotifier {
  late final StreamSubscription<int> _subscription;
  Timer? _timer;

  LoginViewModel(Stream<int> stream) {
    _subscription = stream.listen((_) {});
  }

  void schedule() {
    _timer = Timer(Duration.zero, () {});
  }

  @override
  void dispose() {
    _subscription.cancel();
    _cleanTimer();
    super.dispose();
  }

  void _cleanTimer() {
    _timer?.cancel();
  }
}

class LoginWidget {
  final TextEditingController externalController;
  const LoginWidget(this.externalController);
}

class _LoginWidgetState extends State<LoginWidget> {
  final TextEditingController _owned = TextEditingController();
  late final TextEditingController _borrowed;

  void initState() {
    _borrowed = widget.externalController;
    assert(_borrowed == widget.externalController);
  }

  @override
  void dispose() {
    _owned.dispose();
    super.dispose();
  }
}
''');
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_undisposedSubscriptionAndController_reportLint() async {
    final content = '''
import 'dart:async' hide Timer;

import 'package:test/fake_flutter.dart';

class OrderViewModel extends ChangeNotifier {
  late final StreamSubscription<int> _cartSub;

  OrderViewModel(Stream<int> stream) {
    _cartSub = stream.listen((_) {});
    assert(_cartSub.hashCode >= 0);
  }
}

class _FormState extends State<Object> {
  final _nameController = TextEditingController();
  final _focusNode = FocusNode();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }
}
''';
    final file = newFile('$testPackageLibPath/pages/order/order_page.dart', content);

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('_cartSub;'), '_cartSub'.length),
      lint(content.indexOf('_focusNode ='), '_focusNode'.length),
    ]);
  }

  Future<void> test_disposedCommandsAndValueNotifier_areValid() async {
    final file = newFile('$testPackageLibPath/ui/pages/orders/orders_view_model.dart', '''
import 'package:test/fake_flutter.dart';

class OrdersViewModel extends ChangeNotifier {
  late final Command0<void> loadCommand = Command0(_load)
    ..addListener(_onChanged);
  late final Command1<void, String> submitCommand = Command1(_submit);
  final ValueNotifier<int> counter = ValueNotifier<int>(0);

  void _onChanged() {}
  Future<void> _load() async {}
  Future<void> _submit(String id) async {}

  @override
  void dispose() {
    loadCommand
      ..removeListener(_onChanged)
      ..dispose();
    submitCommand.dispose();
    counter.dispose();
    super.dispose();
  }
}
''');
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_undisposedCommandsAndValueNotifier_reportLint() async {
    final content = '''
import 'package:test/fake_flutter.dart';

class OrdersViewModel extends ChangeNotifier {
  late final Command0<void> loadCommand = Command0(_load);
  late final Command1<void, String> submitCommand = Command1(_submit);
  final ValueNotifier<int> counter = ValueNotifier<int>(0);

  Future<void> _load() async {}
  Future<void> _submit(String id) async {}
}
''';
    final file = newFile('$testPackageLibPath/ui/pages/orders/orders_view_model.dart', content);

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('loadCommand ='), 'loadCommand'.length),
      lint(content.indexOf('submitCommand ='), 'submitCommand'.length),
      lint(content.indexOf('counter ='), 'counter'.length),
    ]);
  }
}
