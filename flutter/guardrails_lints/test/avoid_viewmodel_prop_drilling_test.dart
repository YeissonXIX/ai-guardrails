// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_viewmodel_prop_drilling.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidViewModelPropDrillingTest);
}

@reflectiveTest
class AvoidViewModelPropDrillingTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidViewModelPropDrilling();
    super.setUp();

    newFile('$testPackageLibPath/ui/widgets/shared_table.dart', '''
class Widget {
  const Widget();
}

class StatelessWidget extends Widget {
  const StatelessWidget();
}

class BuildContext {
  T watch<T>() => throw UnimplementedError();
  T read<T>() => throw UnimplementedError();
  R select<T, R>(R Function(T) selector) => throw UnimplementedError();
}

class Provider {
  static T of<T>(BuildContext context, {bool listen = true}) =>
      throw UnimplementedError();
}

class SharedTable extends StatelessWidget {
  final String a;
  final String b;
  final String c;
  final void Function() onD;
  final void Function() onE;

  const SharedTable({
    required this.a,
    required this.b,
    required this.c,
    required this.onD,
    required this.onE,
  });
}
''');

    newFile('$testPackageLibPath/ui/pages/order_flow/order_flow_view_model.dart', '''
class OrderFlowViewModel {
  String get fullName => '';
  String get phone => '';
  String get confirmPhone => '';
  void updateFullName(String value) {}
  void updatePhone(String value) {}
  void updateConfirmPhone(String value) {}
  String? validateFullName(String? value) => null;
}
''');

    newFile('$testPackageLibPath/ui/pages/order_flow/steps/order_contact_step.dart', '''
import 'package:test/ui/widgets/shared_table.dart';

class OrderContactStep extends StatelessWidget {
  final Object formKey;
  final String initialFullName;
  final String initialPhone;
  final String initialConfirmPhone;
  final void Function(String) onFullNameChanged;
  final void Function(String) onPhoneChanged;

  const OrderContactStep({
    required this.formKey,
    required this.initialFullName,
    required this.initialPhone,
    required this.initialConfirmPhone,
    required this.onFullNameChanged,
    required this.onPhoneChanged,
  });
}

class OrderDeliveryStep extends StatelessWidget {
  final String fullName;
  final String phone;
  final void Function(String) onPhoneChanged;

  const OrderDeliveryStep({
    required this.fullName,
    required this.phone,
    required this.onPhoneChanged,
  });
}
''');
  }

  Future<void> test_fourOrMoreViewModelPropsToFeatureScopedWidget_reportsLint() async {
    final content = '''
import 'package:test/ui/pages/order_flow/order_flow_view_model.dart';
import 'package:test/ui/pages/order_flow/steps/order_contact_step.dart';
import 'package:test/ui/widgets/shared_table.dart';

class OrderFlowPage extends StatelessWidget {
  Widget build(BuildContext context) {
    final viewModel = context.watch<OrderFlowViewModel>();
    return OrderContactStep(
      formKey: Object(),
      initialFullName: viewModel.fullName,
      initialPhone: viewModel.phone,
      initialConfirmPhone: viewModel.confirmPhone,
      onFullNameChanged: (value) =>
          context.read<OrderFlowViewModel>().updateFullName(value),
      onPhoneChanged: (value) =>
          context.read<OrderFlowViewModel>().updatePhone(value),
    );
  }
}
''';
    final file = newFile('$testPackageLibPath/ui/pages/order_flow/order_flow_page.dart', content);

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('OrderContactStep('), 'OrderContactStep'.length),
    ]);
  }

  Future<void> test_threeOrFewerViewModelPropsToFeatureScopedWidget_isValid() async {
    final file = newFile('$testPackageLibPath/ui/pages/order_flow/order_flow_page.dart', '''
import 'package:test/ui/pages/order_flow/order_flow_view_model.dart';
import 'package:test/ui/pages/order_flow/steps/order_contact_step.dart';
import 'package:test/ui/widgets/shared_table.dart';

class OrderFlowPage extends StatelessWidget {
  Widget build(BuildContext context) {
    final viewModel = context.watch<OrderFlowViewModel>();
    return OrderDeliveryStep(
      fullName: viewModel.fullName,
      phone: viewModel.phone,
      onPhoneChanged: (value) =>
          context.read<OrderFlowViewModel>().updatePhone(value),
    );
  }
}
''');

    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_sharedWidgetInUiWidgetsReceivingManyViewModelProps_isValid() async {
    final file = newFile('$testPackageLibPath/ui/pages/order_flow/order_flow_page.dart', '''
import 'package:test/ui/pages/order_flow/order_flow_view_model.dart';
import 'package:test/ui/widgets/shared_table.dart';

class OrderFlowPage extends StatelessWidget {
  Widget build(BuildContext context) {
    final viewModel = context.watch<OrderFlowViewModel>();
    return SharedTable(
      a: viewModel.fullName,
      b: viewModel.phone,
      c: viewModel.confirmPhone,
      onD: () => context.read<OrderFlowViewModel>().updateFullName(''),
      onE: () => context.read<OrderFlowViewModel>().updatePhone(''),
    );
  }
}
''');

    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_privateSameFileSubWidgetPropDrilling_reportsLint() async {
    final content = '''
import 'package:test/ui/pages/order_flow/order_flow_view_model.dart';
import 'package:test/ui/widgets/shared_table.dart';

class OrderFlowPage extends StatelessWidget {
  Widget build(BuildContext context) {
    final viewModel = context.watch<OrderFlowViewModel>();
    return _ContactSection(
      fullName: viewModel.fullName,
      phone: viewModel.phone,
      confirmPhone: viewModel.confirmPhone,
      onUpdate: (value) =>
          context.read<OrderFlowViewModel>().updateFullName(value),
    );
  }
}

class _ContactSection extends StatelessWidget {
  final String fullName;
  final String phone;
  final String confirmPhone;
  final void Function(String) onUpdate;

  const _ContactSection({
    required this.fullName,
    required this.phone,
    required this.confirmPhone,
    required this.onUpdate,
  });
}
''';
    final file = newFile('$testPackageLibPath/ui/pages/order_flow/order_flow_page.dart', content);

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('_ContactSection('), '_ContactSection'.length),
    ]);
  }

  Future<void> test_widgetSlotCompositionInFeatureLayout_isValid() async {
    final file = newFile('$testPackageLibPath/ui/pages/order_flow/order_flow_page.dart', '''
import 'package:test/ui/pages/order_flow/order_flow_view_model.dart';
import 'package:test/ui/widgets/shared_table.dart';

class OrderFlowPage extends StatelessWidget {
  Widget build(BuildContext context) {
    final viewModel = context.watch<OrderFlowViewModel>();
    return _StepLayout(
      header: _SlotText(text: viewModel.fullName),
      body: _SlotText(text: viewModel.phone),
      footer: _SlotText(text: viewModel.confirmPhone),
      action: _SlotAction(
        onTap: () => context.read<OrderFlowViewModel>().updatePhone(''),
      ),
    );
  }
}

class _StepLayout extends StatelessWidget {
  final Widget header;
  final Widget body;
  final Widget footer;
  final Widget action;

  const _StepLayout({
    required this.header,
    required this.body,
    required this.footer,
    required this.action,
  });
}

class _SlotText extends StatelessWidget {
  final String text;
  const _SlotText({required this.text});
}

class _SlotAction extends StatelessWidget {
  final void Function() onTap;
  const _SlotAction({required this.onTap});
}
''');

    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_destructuredSelectLocalsAndProviderOfPropDrilling_reportsLint() async {
    final content = '''
import 'package:test/ui/pages/order_flow/order_flow_view_model.dart';
import 'package:test/ui/widgets/shared_table.dart';

class OrderFlowPage extends StatelessWidget {
  Widget buildSelect(BuildContext context) {
    final (fullName, phone, confirmPhone) =
        context.select<OrderFlowViewModel, (String, String, String)>(
          (vm) => (vm.fullName, vm.phone, vm.confirmPhone),
        );
    final updater = Provider.of<OrderFlowViewModel>(context, listen: false);
    return _ContactSection(
      fullName: fullName,
      phone: phone,
      confirmPhone: confirmPhone,
      onUpdate: (value) => updater.updateFullName(value),
    );
  }
}

class _ContactSection extends StatelessWidget {
  final String fullName;
  final String phone;
  final String confirmPhone;
  final void Function(String) onUpdate;

  const _ContactSection({
    required this.fullName,
    required this.phone,
    required this.confirmPhone,
    required this.onUpdate,
  });
}
''';
    final file = newFile('$testPackageLibPath/ui/pages/order_flow/order_flow_page.dart', content);

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('_ContactSection('), '_ContactSection'.length),
    ]);
  }
}
