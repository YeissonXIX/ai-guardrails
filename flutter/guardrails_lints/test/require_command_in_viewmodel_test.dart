// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/require_command_in_viewmodel.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(RequireCommandInViewModelTest);
}

@reflectiveTest
class RequireCommandInViewModelTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RequireCommandInViewModel();
    super.setUp();

    newFile('$testPackageLibPath/utils/result.dart', '''
sealed class Result<T> {
  const Result();
}

final class SuccessResult<T> extends Result<T> {
  final T value;
  const SuccessResult(this.value);
}
''');

    newFile('$testPackageLibPath/utils/command.dart', '''
import 'package:test/utils/result.dart';

abstract class Command<T> {
  void dispose() {}
}

class Command0<T> extends Command<T> {
  Command0(Future<Result<T>> Function() action);
  Future<void> execute() async {}
}

class Command1<T, A> extends Command<T> {
  Command1(Future<Result<T>> Function(A) action);
  Future<void> execute(A argument) async {}
}
''');

    newFile('$testPackageLibPath/domain/repositories/orders_repository.dart', '''
import 'package:test/utils/result.dart';

abstract interface class OrdersRepository {
  Stream<int> get stream;
  Future<Result<void>> fetchAll();
  Future<Result<void>> deleteById(String id);
}
''');
  }

  Future<void> test_commandsAndSyncViewModels_areValid() async {
    final file = newFile('$testPackageLibPath/ui/pages/orders/orders_view_model.dart', '''
import 'dart:async';

import 'package:test/domain/repositories/orders_repository.dart';
import 'package:test/utils/command.dart';
import 'package:test/utils/result.dart';

class OrdersViewModel {
  final OrdersRepository _ordersRepository;
  late final Command0<void> loadCommand;
  late final Command1<void, String> deleteCommand;
  late final StreamSubscription<int> _subscription;
  int _selectedTab = 0;

  OrdersViewModel(this._ordersRepository) {
    loadCommand = Command0<void>(_loadOrders)..execute();
    deleteCommand = Command1<void, String>(_deleteOrder);
    _subscription = _ordersRepository.stream.listen((_) {
      loadCommand.execute();
    });
  }

  int get selectedTab => _selectedTab;

  void selectTab(int index) {
    _selectedTab = index;
  }

  void retryLoad() {
    loadCommand.execute();
  }

  Future<Result<void>> _loadOrders() => _ordersRepository.fetchAll();

  Future<Result<void>> _deleteOrder(String id) async {
    await _resolveBeforeDelete();
    return _ordersRepository.deleteById(id);
  }

  Future<void> _resolveBeforeDelete() async {}

  void dispose() {
    loadCommand.dispose();
    deleteCommand.dispose();
    _subscription.cancel();
  }
}

class FilterViewModel {
  String _query = '';

  String get query => _query;

  void updateQuery(String value) {
    _query = value;
  }
}
''');
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_publicAsyncMethodsAndCallbacks_reportLint() async {
    final content = '''
import 'package:test/domain/repositories/orders_repository.dart';

class OrdersViewModel {
  final OrdersRepository _ordersRepository;

  OrdersViewModel(this._ordersRepository);

  Future<void> loadOrders() async {
    await _ordersRepository.fetchAll();
  }

  Future<bool> deleteOrder(String id) async {
    await _ordersRepository.deleteById(id);
    return true;
  }

  Future<void> Function() get refreshAction => () async {};
}
''';
    final file = newFile('$testPackageLibPath/ui/pages/orders/bad_orders_view_model.dart', content);

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('loadOrders()'), 'loadOrders'.length),
      lint(content.indexOf('deleteOrder('), 'deleteOrder'.length),
      lint(content.indexOf('refreshAction'), 'refreshAction'.length),
    ]);
  }

  Future<void> test_fireAndForgetFromPublicMethodOrConstructor_reportsLint() async {
    final content = '''
import 'dart:async';

import 'package:test/domain/repositories/orders_repository.dart';

class OrdersViewModel {
  final OrdersRepository _ordersRepository;

  OrdersViewModel(this._ordersRepository) {
    _loadOrders();
  }

  void refresh() {
    unawaited(_ordersRepository.fetchAll());
  }

  Future<void> _loadOrders() async {
    await _ordersRepository.fetchAll();
  }
}
''';
    final file = newFile(
      '$testPackageLibPath/ui/pages/orders/fire_and_forget_view_model.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('_loadOrders();'), '_loadOrders()'.length),
      lint(content.indexOf('_ordersRepository.fetchAll()'), '_ordersRepository.fetchAll()'.length),
    ]);
  }

  Future<void> test_privateAsyncWithoutAnyCommandField_reportsLint() async {
    final content = '''
import 'package:test/domain/repositories/orders_repository.dart';

class OrdersViewModel {
  final OrdersRepository _ordersRepository;

  OrdersViewModel(this._ordersRepository);

  Future<void> _loadOrders() async {
    await _ordersRepository.fetchAll();
  }
}
''';
    final file = newFile(
      '$testPackageLibPath/ui/pages/orders/orphan_async_view_model.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('_loadOrders()'), '_loadOrders'.length),
    ]);
  }

  Future<void> test_nonViewModelClassesWithAsyncMethods_areIgnored() async {
    final file = newFile('$testPackageLibPath/data/repositories/orders_repository_impl.dart', '''
class OrdersRepositoryImpl {
  Future<void> fetchAll() async {}
}
''');
    await assertNoDiagnosticsInFile(file.path);
  }
}
