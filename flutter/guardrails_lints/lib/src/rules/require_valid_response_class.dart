import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces structural rules for Response classes inside `services/.../models/`
/// (or dedicated `response/` / `responses/` directories) under `lib/`:
///
/// 1. Class name must end with `Response` (enforced for all classes in
///    `response/`/`responses/`, and for `*Response` classes in `services/.../models/`).
/// 2. Must not extend another class (`extends`) — response models are
///    independent from domain models.
/// 3. Must declare a `factory XResponse.fromJson(Map<String, dynamic> json)`
///    constructor.
/// 4. May only declare the default unnamed generative constructor and
///    `factory XResponse.fromJson(...)`.
/// 5. Must not declare public methods (such as `toJson()`, `toModel()`, or
///    `fromModel()`); private helpers starting with `_` are allowed.
/// 6. The default constructor must not accept domain model classes.
class RequireValidResponseClass extends AnalysisRule {
  static const LintCode code = LintCode(
    'require_valid_response_class',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  RequireValidResponseClass()
    : super(
        name: code.lowerCaseName,
        description:
            "Enforces independence, constructor, and deserialization "
            "conventions for '*Response' classes inside 'services/.../models/' "
            "or 'response/'/'responses/'.",
      );

  @override
  DiagnosticCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    if (!context.isInLibDir || context.isInTestDirectory) return;

    final visitor = _Visitor(this, context);
    registry.addClassDeclaration(this, visitor);
  }

  static bool _isValidFromJsonFactory(ConstructorDeclaration ctor) {
    if (ctor.factoryKeyword == null) return false;
    if (ctor.name?.lexeme != 'fromJson') return false;

    final params = ctor.parameters.parameters;
    if (params.length != 1) return false;

    final paramType = params.first.declaredFragment?.element.type;
    if (paramType is! InterfaceType) return false;
    if (!paramType.isDartCoreMap) return false;
    if (paramType.nullabilitySuffix != NullabilitySuffix.none) return false;
    if (paramType.typeArguments.length != 2) return false;

    final keyType = paramType.typeArguments[0];
    final valueType = paramType.typeArguments[1];

    final isNonNullString =
        keyType.isDartCoreString &&
        keyType.nullabilitySuffix == NullabilitySuffix.none;
    return isNonNullString && valueType is DynamicType;
  }

  static String? _findDomainModelTypeName(DartType? type) {
    if (type == null || type is InvalidType) return null;

    if (type is InterfaceType) {
      final element = type.element;
      if (element is ClassElement &&
          element is! EnumElement &&
          isDomainModelLibraryUri(element.library.uri)) {
        return element.name;
      }

      for (final typeArg in type.typeArguments) {
        final nested = _findDomainModelTypeName(typeArg);
        if (nested != null) return nested;
      }
    }

    if (type is RecordType) {
      for (final field in type.positionalFields) {
        final nested = _findDomainModelTypeName(field.type);
        if (nested != null) return nested;
      }
      for (final field in type.namedFields) {
        final nested = _findDomainModelTypeName(field.type);
        if (nested != null) return nested;
      }
    }

    return null;
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final RequireValidResponseClass rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    final inResponseOnlyDir = isResponseOnlyDirectoryFile(unitPath);
    final inServiceModelDir = isServiceModelFile(unitPath);
    if (!inResponseOnlyDir && !inServiceModelDir) return;

    final nameToken = node.namePart.typeName;
    final className = nameToken.lexeme;

    // In shared `services/.../models/`, only inspect `*Response` classes.
    if (!inResponseOnlyDir && !className.endsWith('Response')) return;

    // 1. Class name must end with 'Response'.
    if (!className.endsWith('Response')) {
      rule.reportAtToken(
        nameToken,
        arguments: [
          "Response class '$className' inside 'response/' or 'responses/' must end with 'Response'.",
          "Rename '$className' to end with 'Response' (e.g., '${className}Response').",
        ],
      );
    }

    // 2. Must not extend another class.
    final extendsClause = node.extendsClause;
    if (extendsClause != null) {
      rule.reportAtNode(
        extendsClause,
        arguments: [
          "Response class '$className' must not extend another class.",
          "Remove the 'extends' clause, declare the response fields directly, and map to the domain model in 'mappers/'.",
        ],
      );
    }

    final members = switch (node.body) {
      BlockClassBody(:final members) => members,
      _ => const <ClassMember>[],
    };

    var hasFromJsonFactory = false;

    for (final member in members) {
      if (member is ConstructorDeclaration) {
        final isFromJson = _checkConstructor(member, className);
        if (isFromJson) {
          hasFromJsonFactory = true;
        }
      } else if (member is MethodDeclaration) {
        final methodName = member.name.lexeme;
        if (!methodName.startsWith('_')) {
          rule.reportAtToken(
            member.name,
            arguments: [
              "Response class '$className' must not declare public method '$methodName'.",
              "Remove '$methodName'; place domain mapping in 'mappers/' and outgoing serialization in a '*Request' class.",
            ],
          );
        }
      }
    }

    // 3. Must declare factory XResponse.fromJson(Map<String, dynamic> json).
    if (!hasFromJsonFactory) {
      rule.reportAtToken(
        nameToken,
        arguments: [
          "Response class '$className' must declare 'factory $className.fromJson(Map<String, dynamic> json)'.",
          "Add 'factory $className.fromJson(Map<String, dynamic> json)' to deserialize external data.",
        ],
      );
    }
  }

  bool _checkConstructor(ConstructorDeclaration ctor, String className) {
    final isDefaultGenerative = ctor.factoryKeyword == null && ctor.name == null;
    final isFromJsonName = ctor.name?.lexeme == 'fromJson';

    if (isFromJsonName) {
      if (!RequireValidResponseClass._isValidFromJsonFactory(ctor)) {
        rule.reportAtSourceRange(
          ctor.errorRange,
          arguments: [
            "Response class '$className' must declare 'fromJson' as 'factory $className.fromJson(Map<String, dynamic> json)'.",
            "Change '$className.fromJson' to a factory constructor accepting a single 'Map<String, dynamic>' parameter.",
          ],
        );
      }
      return true;
    }

    if (!isDefaultGenerative) {
      rule.reportAtSourceRange(
        ctor.errorRange,
        arguments: [
          "Response class '$className' may only declare the default constructor and 'factory $className.fromJson(Map<String, dynamic> json)'.",
          "Remove this constructor; keep mapping logic in 'mappers/'.",
        ],
      );
      return false;
    }

    for (final parameter in ctor.parameters.parameters) {
      final type = parameter.declaredFragment?.element.type;
      final domainModelName =
          RequireValidResponseClass._findDomainModelTypeName(type);
      if (domainModelName != null) {
        rule.reportAtNode(
          parameter,
          arguments: [
            "Default constructor of '$className' must not accept domain model '$domainModelName'.",
            "Declare raw external fields on '$className' and map to '$domainModelName' in 'mappers/'.",
          ],
        );
      }
    }

    return false;
  }
}
