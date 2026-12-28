import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that public members in `services/` do not accept or return domain
/// models (`domain/models/`). Services must speak `*Request` / `*Response` (or
/// primitives) and leave domain mapping to repositories + `mappers/`.
class AvoidDomainModelsInServices extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_domain_models_in_services',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidDomainModelsInServices()
    : super(
        name: code.lowerCaseName,
        description:
            "Enforces that public methods in 'services/' use '*Response' and "
            "'*Request' models instead of domain models.",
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

  static String? _findDomainModelName(DartType? type) {
    if (type == null || type is InvalidType) return null;

    if (type is InterfaceType) {
      final element = type.element;
      if (element is ClassElement &&
          element is! EnumElement &&
          isDomainModelLibraryUri(element.library.uri)) {
        return element.name;
      }

      for (final typeArg in type.typeArguments) {
        final nested = _findDomainModelName(typeArg);
        if (nested != null) return nested;
      }
    }

    if (type is RecordType) {
      for (final field in type.positionalFields) {
        final nested = _findDomainModelName(field.type);
        if (nested != null) return nested;
      }
      for (final field in type.namedFields) {
        final nested = _findDomainModelName(field.type);
        if (nested != null) return nested;
      }
    }

    if (type is FunctionType) {
      final returnNested = _findDomainModelName(type.returnType);
      if (returnNested != null) return returnNested;
      for (final param in type.formalParameters) {
        final nested = _findDomainModelName(param.type);
        if (nested != null) return nested;
      }
    }

    return null;
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidDomainModelsInServices rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (!isServiceFile(unitPath)) return;

    if (node.isOperator) return;

    final memberName = node.name.lexeme;
    if (memberName.startsWith('_')) return;

    final element = node.declaredFragment?.element;

    if (!node.isSetter) {
      final domainModelName = AvoidDomainModelsInServices._findDomainModelName(
        element?.returnType,
      );
      if (domainModelName != null) {
        final targetNode = node.returnType;
        final args = [
          "Public service member '$memberName' must not return domain model '$domainModelName'.",
          "Return a '*Response' class instead and map it to '$domainModelName' in a repository using 'mappers/'.",
        ];
        if (targetNode != null) {
          rule.reportAtNode(targetNode, arguments: args);
        } else {
          rule.reportAtToken(node.name, arguments: args);
        }
      }
    }

    final parameters = node.parameters?.parameters;
    if (parameters != null) {
      for (final parameter in parameters) {
        final paramType = parameter.declaredFragment?.element.type;
        final domainModelName =
            AvoidDomainModelsInServices._findDomainModelName(paramType);
        if (domainModelName != null) {
          rule.reportAtNode(
            parameter,
            arguments: [
              "Public service member '$memberName' must not accept domain model '$domainModelName' as a parameter.",
              "Accept a '*Request' class (or primitives) instead and map '$domainModelName' in a repository using 'mappers/'.",
            ],
          );
        }
      }
    }
  }
}
