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

/// Enforces structural rules for Request classes inside `services/.../models/`
/// (or dedicated `request/` / `requests/` directories) under `lib/`:
///
/// 1. Class name must end with `Request` (enforced for all classes in
///    `request/`/`requests/`, and for `*Request` classes in `services/.../models/`).
/// 2. Must not extend another class (`extends`).
/// 3. Must declare a public `Map<String, dynamic> toJson()` method.
/// 4. Must not declare other public methods besides `toJson()` (private helpers
///    starting with `_` are allowed).
/// 5. May only declare the default unnamed generative constructor (no
///    `fromModel(...)`, `fromJson(...)`, or other constructors; domain-to-request
///    mapping belongs in `mappers/`).
/// 6. The default constructor must not accept domain model classes.
class RequireValidRequestClass extends AnalysisRule {
  static const LintCode code = LintCode(
    'require_valid_request_class',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  RequireValidRequestClass()
    : super(
        name: code.lowerCaseName,
        description:
            "Enforces naming, constructor, inheritance, and serialization "
            "conventions for '*Request' classes inside 'services/.../models/' "
            "or 'request/'/'requests/'.",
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

  static bool _isValidToJsonMethod(MethodDeclaration method) {
    if (method.isStatic || method.isGetter || method.isSetter || method.isOperator) {
      return false;
    }

    final params = method.parameters?.parameters;
    if (params != null && params.isNotEmpty) {
      return false;
    }

    final returnType = method.declaredFragment?.element.returnType;
    if (returnType is! InterfaceType) return false;
    if (!returnType.isDartCoreMap) return false;
    if (returnType.nullabilitySuffix != NullabilitySuffix.none) return false;
    if (returnType.typeArguments.length != 2) return false;

    final keyType = returnType.typeArguments[0];
    final valueType = returnType.typeArguments[1];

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
  final RequireValidRequestClass rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    final inRequestOnlyDir = isRequestOnlyDirectoryFile(unitPath);
    final inServiceModelDir = isServiceModelFile(unitPath);
    if (!inRequestOnlyDir && !inServiceModelDir) return;

    final nameToken = node.namePart.typeName;
    final className = nameToken.lexeme;

    // In shared `services/.../models/`, only inspect `*Request` classes.
    if (!inRequestOnlyDir && !className.endsWith('Request')) return;

    // 1. Class name must end with 'Request'.
    if (!className.endsWith('Request')) {
      rule.reportAtToken(
        nameToken,
        arguments: [
          "Request class '$className' inside 'request/' or 'requests/' must end with 'Request'.",
          "Rename '$className' to end with 'Request' (e.g., '${className}Request').",
        ],
      );
    }

    // 2. Must not extend another class.
    final extendsClause = node.extendsClause;
    if (extendsClause != null) {
      rule.reportAtNode(
        extendsClause,
        arguments: [
          "Request class '$className' must not extend another class.",
          "Remove the 'extends' clause and declare the outgoing properties explicitly.",
        ],
      );
    }

    final members = switch (node.body) {
      BlockClassBody(:final members) => members,
      _ => const <ClassMember>[],
    };

    var hasToJsonDeclaration = false;

    for (final member in members) {
      if (member is ConstructorDeclaration) {
        _checkConstructor(member, className);
      } else if (member is MethodDeclaration) {
        final methodName = member.name.lexeme;
        if (methodName == 'toJson') {
          hasToJsonDeclaration = true;
          if (!RequireValidRequestClass._isValidToJsonMethod(member)) {
            rule.reportAtToken(
              member.name,
              arguments: [
                "Request class '$className' must declare 'toJson' with signature 'Map<String, dynamic> toJson()'.",
                "Change 'toJson' to an instance method returning 'Map<String, dynamic>' with no parameters.",
              ],
            );
          }
        } else if (!methodName.startsWith('_')) {
          // 4. Disallow other public methods besides toJson().
          rule.reportAtToken(
            member.name,
            arguments: [
              "Request class '$className' must not declare public method '$methodName'; only 'toJson()' is allowed.",
              "Remove '$methodName' or make it a private helper (e.g., '_$methodName').",
            ],
          );
        }
      }
    }

    // 3. Must declare Map<String, dynamic> toJson().
    if (!hasToJsonDeclaration) {
      rule.reportAtToken(
        nameToken,
        arguments: [
          "Request class '$className' must declare a 'Map<String, dynamic> toJson()' method.",
          "Add 'Map<String, dynamic> toJson()' to serialize the outgoing request payload.",
        ],
      );
    }
  }

  void _checkConstructor(ConstructorDeclaration ctor, String className) {
    final isDefaultGenerative = ctor.factoryKeyword == null && ctor.name == null;

    // 5. Only allow the default unnamed generative constructor.
    if (!isDefaultGenerative) {
      rule.reportAtSourceRange(
        ctor.errorRange,
        arguments: [
          "Request class '$className' may only declare the default unnamed constructor; move domain-to-request mapping to 'mappers/'.",
          "Remove this constructor and place mapping extensions in 'mappers/'.",
        ],
      );
      return;
    }

    // 6. Default constructor must not accept domain model types.
    for (final parameter in ctor.parameters.parameters) {
      final type = parameter.declaredFragment?.element.type;
      final domainModelName =
          RequireValidRequestClass._findDomainModelTypeName(type);
      if (domainModelName != null) {
        rule.reportAtNode(
          parameter,
          arguments: [
            "Default constructor of '$className' must not accept domain model '$domainModelName'.",
            "Accept explicit fields in the default constructor and map from '$domainModelName' in 'mappers/'.",
          ],
        );
      }
    }
  }
}
