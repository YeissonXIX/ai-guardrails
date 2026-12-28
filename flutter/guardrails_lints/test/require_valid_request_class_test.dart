// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/require_valid_request_class.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(RequireValidRequestClassTest);
}

@reflectiveTest
class RequireValidRequestClassTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RequireValidRequestClass();
    super.setUp();

    newFile('$testPackageLibPath/domain/models/person.dart', '''
enum PersonRole { admin, customer }

class Person {
  final String name;
  final int age;
  final PersonRole role;

  const Person({required this.name, required this.age, required this.role});
}
''');

    newFile('$testPackageLibPath/entities/order_entity.dart', '''
class OrderEntity {
  final String id;

  const OrderEntity(this.id);
}
''');

    newFile('$testPackageLibPath/domain/account.dart', '''
class Account {
  final String id;

  const Account(this.id);
}
''');
  }

  Future<void> test_validRequestInServiceModelsAndRequestsFolders_hasNoDiagnostics() async {
    final serviceModelsFile = newFile(
      '$testPackageLibPath/data/services/models/create_person_request.dart',
      '''
import 'package:test/domain/models/person.dart';

class CreatePersonRequest {
  final String name;
  final int age;
  final PersonRole role;

  const CreatePersonRequest({
    required this.name,
    required this.age,
    required this.role,
  });

  Map<String, dynamic> toJson() => {
    'name': _normalize(name),
    'age': age,
    'role': role.name,
  };

  String _normalize(String value) => value;
}
''',
    );
    await assertNoDiagnosticsInFile(serviceModelsFile.path);

    final requestFile = newFile(
      '$testPackageLibPath/request/update_name_request.dart',
      '''
class UpdateNameRequest {
  final String name;

  const UpdateNameRequest({required this.name});

  Map<String, dynamic> toJson() => {'name': name};
}
''',
    );
    await assertNoDiagnosticsInFile(requestFile.path);
  }

  Future<void> test_missingRequestSuffixAndMissingToJson_reportsLint() async {
    final content = '''
class CreatePersonPayload {
  final String name;

  const CreatePersonPayload({required this.name});
}
''';
    final file = newFile(
      '$testPackageLibPath/requests/create_person_payload.dart',
      content,
    );

    final offset = content.indexOf('CreatePersonPayload');
    final length = 'CreatePersonPayload'.length;

    await assertDiagnosticsInFile(file.path, [
      lint(offset, length, messageContainsAll: ["must end with 'Request'"]),
      lint(
        offset,
        length,
        messageContainsAll: ["must declare a 'Map<String, dynamic> toJson()'"],
      ),
    ]);
  }

  Future<void> test_extendingAnotherClass_reportsLint() async {
    final content = '''
import 'package:test/domain/models/person.dart';

class CreatePersonRequest extends Person {
  const CreatePersonRequest({
    required super.name,
    required super.age,
    required super.role,
  });

  Map<String, dynamic> toJson() => {'name': name};
}
''';
    final file = newFile(
      '$testPackageLibPath/data/services/models/create_person_request.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('extends Person'),
        'extends Person'.length,
        messageContainsAll: ['must not extend another class'],
      ),
    ]);
  }

  Future<void> test_domainModelInDefaultConstructor_reportsLint() async {
    final content = '''
import 'package:test/domain/account.dart';
import 'package:test/domain/models/person.dart';
import 'package:test/entities/order_entity.dart';

class CreateOrderRequest {
  final Person person;
  final List<OrderEntity> orders;
  final Account? account;

  const CreateOrderRequest({
    required this.person,
    required this.orders,
    this.account,
  });

  Map<String, dynamic> toJson() => const {};
}
''';
    final file = newFile(
      '$testPackageLibPath/data/services/models/create_order_request.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('required this.person'),
        'required this.person'.length,
        messageContainsAll: ["must not accept domain model 'Person'"],
      ),
      lint(
        content.indexOf('required this.orders'),
        'required this.orders'.length,
        messageContainsAll: ["must not accept domain model 'OrderEntity'"],
      ),
      lint(
        content.indexOf('this.account'),
        'this.account'.length,
        messageContainsAll: ["must not accept domain model 'Account'"],
      ),
    ]);
  }

  Future<void> test_disallowedConstructorsIncludingFromModel_reportsLint() async {
    final content = '''
import 'package:test/domain/models/person.dart';

class CreatePersonRequest {
  final String name;

  const CreatePersonRequest({required this.name});

  factory CreatePersonRequest.fromModel(Person person) {
    return CreatePersonRequest(name: person.name);
  }

  factory CreatePersonRequest.fromJson(Map<String, dynamic> json) =>
      CreatePersonRequest(name: json['name'] as String);

  Map<String, dynamic> toJson() => {'name': name};
}
''';
    final file = newFile(
      '$testPackageLibPath/data/services/models/create_person_request.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('CreatePersonRequest.fromModel'),
        'CreatePersonRequest.fromModel'.length,
      ),
      lint(
        content.indexOf('CreatePersonRequest.fromJson'),
        'CreatePersonRequest.fromJson'.length,
      ),
    ]);
  }

  Future<void> test_invalidToJsonAndExtraPublicMethods_reportsLint() async {
    final content = '''
class CreatePersonRequest {
  final String name;

  const CreatePersonRequest({required this.name});

  Map<String, String> toJson() => {'name': name};

  String toModel() => name;
}
''';
    final file = newFile(
      '$testPackageLibPath/data/services/models/create_person_request.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('toJson'),
        'toJson'.length,
        messageContainsAll: ["signature 'Map<String, dynamic> toJson()'"],
      ),
      lint(
        content.indexOf('toModel'),
        'toModel'.length,
        messageContainsAll: ["must not declare public method 'toModel'"],
      ),
    ]);
  }

  Future<void> test_responseInSharedModelsFolderAndOutsideDir_areIgnored() async {
    final responseFile = newFile(
      '$testPackageLibPath/data/services/models/person_response.dart',
      '''
class PersonResponse {
  final String name;

  const PersonResponse({required this.name});

  factory PersonResponse.fromJson(Map<String, dynamic> json) =>
      PersonResponse(name: json['name'] as String);
}
''',
    );
    await assertNoDiagnosticsInFile(responseFile.path);

    final otherFile = newFile(
      '$testPackageLibPath/data/services/helper.dart',
      '''
import 'package:test/domain/models/person.dart';

class HelperRequest extends Person {
  const HelperRequest({
    required super.name,
    required super.age,
    required super.role,
  });
}
''',
    );
    await assertNoDiagnosticsInFile(otherFile.path);
  }
}
