// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/require_valid_response_class.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(RequireValidResponseClassTest);
}

@reflectiveTest
class RequireValidResponseClassTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RequireValidResponseClass();
    super.setUp();

    newFile('$testPackageLibPath/domain/models/person.dart', '''
class Person {
  final String name;
  final int age;

  const Person({required this.name, required this.age});
}
''');
  }

  Future<void> test_validIndependentResponseWithFactoryFromJson_hasNoDiagnostics() async {
    final modelsFile = newFile(
      '$testPackageLibPath/data/services/models/person_response.dart',
      '''
class PersonResponse {
  final String name;
  final int age;

  const PersonResponse({
    required this.name,
    required this.age,
  });

  factory PersonResponse.fromJson(Map<String, dynamic> json) {
    return PersonResponse(
      name: json['name'] as String,
      age: _parseAge(json['age']),
    );
  }

  static int _parseAge(Object? raw) => (raw as num).toInt();
}
''',
    );
    await assertNoDiagnosticsInFile(modelsFile.path);

    final responsesFile = newFile(
      '$testPackageLibPath/responses/order_response.dart',
      '''
class OrderResponse {
  final String id;

  const OrderResponse({required this.id});

  factory OrderResponse.fromJson(Map<String, dynamic> json) {
    return OrderResponse(id: json['id'] as String);
  }
}
''',
    );
    await assertNoDiagnosticsInFile(responsesFile.path);
  }

  Future<void> test_extendingDomainModelAndPublicMethods_reportsLint() async {
    final content = '''
import 'package:test/domain/models/person.dart';

class PersonResponse extends Person {
  PersonResponse.fromJson(Map<String, dynamic> json)
    : super(
        name: json['name'] as String,
        age: (json['age'] as num).toInt(),
      );

  Map<String, dynamic> toJson() => {'name': name, 'age': age};

  Person toModel() => Person(name: name, age: age);
}
''';
    final file = newFile(
      '$testPackageLibPath/data/services/models/person_response.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('extends Person'),
        'extends Person'.length,
        messageContainsAll: ['must not extend another class'],
      ),
      lint(
        content.indexOf('PersonResponse.fromJson'),
        'PersonResponse.fromJson'.length,
        messageContainsAll: ["factory PersonResponse.fromJson"],
      ),
      lint(
        content.indexOf('toJson'),
        'toJson'.length,
        messageContainsAll: ["must not declare public method 'toJson'"],
      ),
      lint(
        content.indexOf('toModel'),
        'toModel'.length,
        messageContainsAll: ["must not declare public method 'toModel'"],
      ),
    ]);
  }

  Future<void> test_missingFromJsonAndDisallowedConstructor_reportsLint() async {
    final content = '''
import 'package:test/domain/models/person.dart';

class PersonResponse {
  final String name;

  const PersonResponse({required this.name});

  factory PersonResponse.fromModel(Person person) {
    return PersonResponse(name: person.name);
  }
}
''';
    final file = newFile(
      '$testPackageLibPath/data/services/models/person_response.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('PersonResponse.fromModel'),
        'PersonResponse.fromModel'.length,
      ),
      lint(
        content.indexOf('PersonResponse {'),
        'PersonResponse'.length,
        messageContainsAll: ["must declare 'factory PersonResponse.fromJson"],
      ),
    ]);
  }

  Future<void> test_domainModelInDefaultConstructor_reportsLint() async {
    final content = '''
import 'package:test/domain/models/person.dart';

class WrapperResponse {
  final Person person;

  const WrapperResponse({required this.person});

  factory WrapperResponse.fromJson(Map<String, dynamic> json) {
    return WrapperResponse(person: Person(name: 'a', age: 1));
  }
}
''';
    final file = newFile(
      '$testPackageLibPath/data/services/models/wrapper_response.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('required this.person'),
        'required this.person'.length,
        messageContainsAll: ["must not accept domain model 'Person'"],
      ),
    ]);
  }

  Future<void> test_requestInSharedModelsFolderAndOutsideDir_areIgnored() async {
    final requestInModels = newFile(
      '$testPackageLibPath/data/services/models/create_person_request.dart',
      '''
class CreatePersonRequest {
  final String name;

  const CreatePersonRequest({required this.name});

  Map<String, dynamic> toJson() => {'name': name};
}
''',
    );
    await assertNoDiagnosticsInFile(requestInModels.path);

    final domainModel = newFile(
      '$testPackageLibPath/domain/models/person_response.dart',
      '''
class PersonResponse {
  final String name;
  const PersonResponse(this.name);
}
''',
    );
    await assertNoDiagnosticsInFile(domainModel.path);
  }
}
