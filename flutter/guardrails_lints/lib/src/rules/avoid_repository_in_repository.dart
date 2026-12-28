import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that concrete repositories in `data/repositories/` (or any
/// non-domain `repositories/` folder) do not depend on or inject other
/// repositories. Multi-repository coordination belongs in a higher layer
/// (Use Case or ViewModel).
class AvoidRepositoryInRepository extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_repository_in_repository',
    "Repositories must not depend on another repository ('{0}').",
    correctionMessage:
        "Coordinate multiple repositories in a higher layer (Use Case or ViewModel) instead.",
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidRepositoryInRepository()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows injecting or storing another repository inside a "
            "repository implementation.",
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
    registry.addFieldDeclaration(this, visitor);
    registry.addConstructorDeclaration(this, visitor);
    registry.addMethodDeclaration(this, visitor);
    registry.addInstanceCreationExpression(this, visitor);
  }

  static String? _findRepositoryTypeName(
    DartType? type, {
    required ClassElement? enclosingClassElement,
  }) {
    if (type == null || type is InvalidType) return null;

    if (type is InterfaceType) {
      final element = type.element;
      if (element is ClassElement &&
          element is! EnumElement &&
          element != enclosingClassElement) {
        final name = element.name;
        if (name != null &&
            (isRepositoryLibraryUri(element.library.uri) ||
                name.endsWith('Repository'))) {
          return name;
        }
      }

      for (final typeArg in type.typeArguments) {
        final nested = _findRepositoryTypeName(
          typeArg,
          enclosingClassElement: enclosingClassElement,
        );
        if (nested != null) return nested;
      }
    } else if (type is FunctionType) {
      final fromReturn = _findRepositoryTypeName(
        type.returnType,
        enclosingClassElement: enclosingClassElement,
      );
      if (fromReturn != null) return fromReturn;

      for (final param in type.formalParameters) {
        final fromParam = _findRepositoryTypeName(
          param.type,
          enclosingClassElement: enclosingClassElement,
        );
        if (fromParam != null) return fromParam;
      }
    }

    return null;
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidRepositoryInRepository rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  bool get _isInDataRepository {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    return !isGeneratedDartFile(unitPath) && isDataRepositoryFile(unitPath);
  }

  ClassElement? _enclosingClassElement(AstNode node) {
    return node.thisOrAncestorOfType<ClassDeclaration>()?.declaredFragment?.element;
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    if (!_isInDataRepository) return;
    final enclosingElement = _enclosingClassElement(node);

    for (final variable in node.fields.variables) {
      final type = variable.declaredFragment?.element.type;
      final repoName = AvoidRepositoryInRepository._findRepositoryTypeName(
        type,
        enclosingClassElement: enclosingElement,
      );
      if (repoName != null) {
        rule.reportAtNode(node.fields, arguments: [repoName]);
        return;
      }
    }
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    if (!_isInDataRepository) return;
    final enclosingElement = _enclosingClassElement(node);

    for (final parameter in node.parameters.parameters) {
      // Field formal parameters (`this._otherRepo`) are already reported on the
      // corresponding field declaration.
      if (parameter is FieldFormalParameter) continue;

      final type = parameter.declaredFragment?.element.type;
      final repoName = AvoidRepositoryInRepository._findRepositoryTypeName(
        type,
        enclosingClassElement: enclosingElement,
      );
      if (repoName != null) {
        rule.reportAtNode(parameter, arguments: [repoName]);
      }
    }
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (!_isInDataRepository) return;
    final enclosingElement = _enclosingClassElement(node);

    final parameters = node.parameters?.parameters;
    if (parameters == null) return;

    for (final parameter in parameters) {
      final type = parameter.declaredFragment?.element.type;
      final repoName = AvoidRepositoryInRepository._findRepositoryTypeName(
        type,
        enclosingClassElement: enclosingElement,
      );
      if (repoName != null) {
        rule.reportAtNode(parameter, arguments: [repoName]);
      }
    }
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (!_isInDataRepository) return;
    final enclosingElement = _enclosingClassElement(node);

    final repoName = AvoidRepositoryInRepository._findRepositoryTypeName(
      node.staticType,
      enclosingClassElement: enclosingElement,
    );
    if (repoName != null) {
      rule.reportAtNode(node.constructorName, arguments: [repoName]);
    }
  }
}
