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
''');
  }

  Future<void> test_properlyDisposedAndInjectedResources_areValid() async {
    final file = newFile(
      '$testPackageLibPath/pages/login/login_view_model.dart',
      '''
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
''',
    );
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
    final file = newFile(
      '$testPackageLibPath/pages/order/order_page.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('_cartSub;'),
        '_cartSub'.length,
      ),
      lint(
        content.indexOf('_focusNode ='),
        '_focusNode'.length,
      ),
    ]);
  }
}
