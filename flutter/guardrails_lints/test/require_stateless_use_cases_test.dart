// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/require_stateless_use_cases.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(RequireStatelessUseCasesTest);
}

@reflectiveTest
class RequireStatelessUseCasesTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RequireStatelessUseCases();
    super.setUp();

    newFile('$testPackageLibPath/domain/repositories/trip_repository.dart', '''
abstract interface class TripRepository {
  Future<void> getTrip(String id);
  Future<void> syncTrip(String id);
  Future<void> clearPositions(String id);
  Future<void> markComplete(String id);
}
''');
  }

  Future<void> test_statelessUseCaseWithMoreThan3RepositoryCalls_isValid() async {
    final file = newFile(
      '$testPackageLibPath/domain/use_cases/end_pending_trip_use_case.dart',
      '''
import 'package:test/domain/repositories/trip_repository.dart';

class EndPendingTripUseCase {
  final TripRepository _tripRepository;

  const EndPendingTripUseCase(this._tripRepository);

  Future<void> run(String tripId) async {
    await _tripRepository.getTrip(tripId);
    await _tripRepository.syncTrip(tripId);
    await _tripRepository.clearPositions(tripId);
    await _tripRepository.markComplete(tripId);
  }
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_mutableFieldExtraPublicMethodAndTooFewRepoCalls_reportLint() async {
    final content = '''
import 'package:test/domain/repositories/trip_repository.dart';

class BadTripUseCase {
  String? tripId;
  final TripRepository _tripRepository;

  BadTripUseCase(this._tripRepository);

  Future<void> run(String id) async {
    tripId = id;
    await _tripRepository.getTrip(id);
    await _tripRepository.syncTrip(id);
  }

  Future<void> cancel(String id) async {
    await _tripRepository.clearPositions(id);
  }
}
''';
    final file = newFile(
      '$testPackageLibPath/domain/use_cases/bad_trip_use_case.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('tripId;'),
        'tripId'.length,
        messageContainsAll: ['must be stateless'],
      ),
      lint(
        content.indexOf('run(String'),
        'run'.length,
        messageContainsAll: ['more than 3 repository calls'],
      ),
      lint(
        content.indexOf('cancel(String'),
        'cancel'.length,
        messageContainsAll: ['only one public execution method'],
      ),
    ]);
  }
}
