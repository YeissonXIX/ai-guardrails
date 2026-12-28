// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_exposed_services_in_config.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidExposedServicesInConfigTest);
}

@reflectiveTest
class AvoidExposedServicesInConfigTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidExposedServicesInConfig();
    super.setUp();

    newPackage('sqflite').addFile('lib/sqflite.dart', '''
class Database {
  Future<void> close() async {}
}
''');
    newPackage('dio').addFile('lib/dio.dart', '''
class Dio {}
''');
    writeTestPackageConfig2();

    newFile('$testPackageLibPath/domain/repositories/trip_repository.dart', '''
abstract interface class TripRepository {}
''');

    newFile('$testPackageLibPath/domain/use_cases/end_trip_use_case.dart', '''
class EndTripUseCase {}
''');

    newFile('$testPackageLibPath/data/services/trip_service.dart', '''
class TripService {}
''');

    newFile('$testPackageLibPath/core/network/api_client.dart', '''
class ApiClient {}
''');

    newFile(
      '$testPackageLibPath/data/repositories/trip_repository_remote.dart',
      '''
import 'package:test/domain/repositories/trip_repository.dart';

class TripRepositoryRemote implements TripRepository {}
''',
    );
  }

  Future<void> test_exposingDomainInterfacesAndPrivateInfra_isValid() async {
    final file = newFile(
      '$testPackageLibPath/config/app_dependencies.dart',
      '''
import 'package:sqflite/sqflite.dart';
import 'package:test/data/repositories/trip_repository_remote.dart';
import 'package:test/core/network/api_client.dart';
import 'package:test/data/services/trip_service.dart';
import 'package:test/domain/repositories/trip_repository.dart';
import 'package:test/domain/use_cases/end_trip_use_case.dart';

class AppDependencies {
  final TripRepository tripRepository;
  final EndTripUseCase endTripUseCase;
  final Database _database;

  const AppDependencies._({
    required this.tripRepository,
    required this.endTripUseCase,
    required Database database,
  }) : _database = database;

  static Future<AppDependencies> create() async {
    final apiClient = ApiClient();
    final tripService = TripService();
    final database = Database();
    assert(apiClient.hashCode != tripService.hashCode);
    return AppDependencies._(
      tripRepository: TripRepositoryRemote(),
      endTripUseCase: EndTripUseCase(),
      database: database,
    );
  }

  Future<void> dispose() async {
    await _database.close();
  }
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void>
      test_publicServiceConcreteRepositoryAndInfra_reportLint() async {
    final content = '''
import 'package:dio/dio.dart';
import 'package:sqflite/sqflite.dart';
import 'package:test/data/repositories/trip_repository_remote.dart';
import 'package:test/core/network/api_client.dart';
import 'package:test/data/services/trip_service.dart';

class AppDependencies {
  final TripService tripService;
  final TripRepositoryRemote tripRepository;
  final Database database;
  final Dio dio;
  final ApiClient _apiClient;

  const AppDependencies(
    this.tripService,
    this.tripRepository,
    this.database,
    this.dio,
    this._apiClient,
  );

  ApiClient get apiClient => _apiClient;
}
''';
    final file = newFile(
      '$testPackageLibPath/config/app_dependencies.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('tripService;'),
        'tripService'.length,
        messageContainsAll: ["expose service 'TripService'"],
      ),
      lint(
        content.indexOf('tripRepository;'),
        'tripRepository'.length,
        messageContainsAll: ["concrete repository 'TripRepositoryRemote'"],
      ),
      lint(
        content.indexOf('database;'),
        'database'.length,
        messageContainsAll: ["infrastructure type 'Database'"],
      ),
      lint(
        content.indexOf('dio;'),
        'dio'.length,
        messageContainsAll: ["infrastructure type 'Dio'"],
      ),
      lint(
        content.indexOf('apiClient =>'),
        'apiClient'.length,
        messageContainsAll: ["infrastructure type 'ApiClient'"],
      ),
    ]);
  }

  Future<void> test_outsideConfig_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/data/repositories/custom_holder.dart',
      '''
import 'package:test/data/services/trip_service.dart';

class CustomHolder {
  final TripService tripService;

  const CustomHolder(this.tripService);
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }
}
