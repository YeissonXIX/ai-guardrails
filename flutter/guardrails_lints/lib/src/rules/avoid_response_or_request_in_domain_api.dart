import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

enum _ForbiddenTypeKind { response, request }

/// Enforces that public members in `repositories/` and `use_cases/` do not
/// expose `*Response` or `*Request` types from `services/.../models/` in their
/// return types or parameters.
///
/// Services are explicitly allowed to accept `*Request` and return `*Response`.
class AvoidResponseOrRequestInDomainApi extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_response_or_request_in_domain_api',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidResponseOrRequestInDomainApi()
    : super(
        name: code.lowerCaseName,
        description:
            "Enforces that public methods in 'repositories' and 'use_cases' "
            "only accept and return domain models, not '*Response' or "
            "'*Request' classes.",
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
    registry.addMethodDeclaration(this, visitor);
  }

  static ({String name, _ForbiddenTypeKind kind})? _findForbiddenType(
    DartType? type,
  ) {
    if (type == null || type is InvalidType) return null;

    if (type is InterfaceType) {
      final element = type.element;
      if (element is ClassElement && element is! EnumElement) {
        final uri = element.library.uri;
        final name = element.name;
        if (name != null && isServiceModelLibraryUri(uri)) {
          if (name.endsWith('Request')) {
            return (name: name, kind: _ForbiddenTypeKind.request);
          }
          if (name.endsWith('Response')) {
            return (name: name, kind: _ForbiddenTypeKind.response);
          }
        }
      }

      for (final typeArg in type.typeArguments) {
        final nested = _findForbiddenType(typeArg);
        if (nested != null) return nested;
      }
    }

    if (type is RecordType) {
      for (final field in type.positionalFields) {
        final nested = _findForbiddenType(field.type);
        if (nested != null) return nested;
      }
      for (final field in type.namedFields) {
        final nested = _findForbiddenType(field.type);
        if (nested != null) return nested;
      }
    }

    if (type is FunctionType) {
      final returnNested = _findForbiddenType(type.returnType);
      if (returnNested != null) return returnNested;
      for (final param in type.formalParameters) {
        final nested = _findForbiddenType(param.type);
        if (nested != null) return nested;
      }
    }

    return null;
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidResponseOrRequestInDomainApi rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (!isRepositoryOrUseCaseFile(unitPath)) return;

    if (node.isOperator) return;

    final memberName = node.name.lexeme;
    if (memberName.startsWith('_')) return;

    final element = node.declaredFragment?.element;

    // Check return type (methods and getters).
    if (!node.isSetter) {
      final forbiddenReturn =
          AvoidResponseOrRequestInDomainApi._findForbiddenType(
            element?.returnType,
          );
      if (forbiddenReturn != null) {
        final kindLabel = forbiddenReturn.kind == _ForbiddenTypeKind.response
            ? 'Response'
            : 'Request';
        final targetNode = node.returnType;
        final args = [
          "Public member '$memberName' must not expose $kindLabel '${forbiddenReturn.name}' in its return type.",
          "Map '${forbiddenReturn.name}' to a domain model using 'mappers/' before returning.",
        ];
        if (targetNode != null) {
          rule.reportAtNode(targetNode, arguments: args);
        } else {
          rule.reportAtToken(node.name, arguments: args);
        }
      }
    }

    // Check parameters (methods and setters).
    final parameters = node.parameters?.parameters;
    if (parameters != null) {
      for (final parameter in parameters) {
        final paramType = parameter.declaredFragment?.element.type;
        final forbiddenParam =
            AvoidResponseOrRequestInDomainApi._findForbiddenType(paramType);
        if (forbiddenParam != null) {
          final kindLabel = forbiddenParam.kind == _ForbiddenTypeKind.request
              ? 'Request'
              : 'Response';
          rule.reportAtNode(
            parameter,
            arguments: [
              "Public member '$memberName' must not accept $kindLabel '${forbiddenParam.name}' as a parameter.",
              "Accept the domain model or explicit fields instead, and map to '${forbiddenParam.name}' inside the repository.",
            ],
          );
        }
      }
    }
  }
}
