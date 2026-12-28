import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that use cases inside `domain/use_cases/` do not depend on, accept,
/// or instantiate other use cases. Compose repositories directly and extract
/// shared pure domain logic into `domain/rules/` instead.
class AvoidUseCaseInUseCase extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_use_case_in_use_case',
    "Use cases must not depend on or instantiate another use case ('{0}').",
    correctionMessage:
        "Compose repositories directly in this use case and move shared pure business logic into 'domain/rules/' instead.",
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidUseCaseInUseCase()
    : super(
        name: code.lowerCaseName,
        description:
            'Disallows injecting, accepting, or instantiating another use case '
            'inside a use case.',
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

  static String? _findOtherUseCaseTypeName(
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
            (isUseCaseLibraryUri(element.library.uri) ||
                name.endsWith('UseCase'))) {
          return name;
        }
      }

      for (final typeArg in type.typeArguments) {
        final nested = _findOtherUseCaseTypeName(
          typeArg,
          enclosingClassElement: enclosingClassElement,
        );
        if (nested != null) return nested;
      }
    } else if (type is FunctionType) {
      final fromReturn = _findOtherUseCaseTypeName(
        type.returnType,
        enclosingClassElement: enclosingClassElement,
      );
      if (fromReturn != null) return fromReturn;

      for (final param in type.formalParameters) {
        final fromParam = _findOtherUseCaseTypeName(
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
  final AvoidUseCaseInUseCase rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  bool get _isInUseCaseFile {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    return !isGeneratedDartFile(unitPath) && isUseCaseFile(unitPath);
  }

  ClassElement? _enclosingClassElement(AstNode node) {
    return node.thisOrAncestorOfType<ClassDeclaration>()?.declaredFragment?.element;
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    if (!_isInUseCaseFile) return;
    final enclosingElement = _enclosingClassElement(node);

    for (final variable in node.fields.variables) {
      final type = variable.declaredFragment?.element.type;
      final useCaseName = AvoidUseCaseInUseCase._findOtherUseCaseTypeName(
        type,
        enclosingClassElement: enclosingElement,
      );
      if (useCaseName != null) {
        rule.reportAtNode(node.fields, arguments: [useCaseName]);
        return;
      }
    }
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    if (!_isInUseCaseFile) return;
    final enclosingElement = _enclosingClassElement(node);

    for (final parameter in node.parameters.parameters) {
      if (parameter is FieldFormalParameter) continue;

      final type = parameter.declaredFragment?.element.type;
      final useCaseName = AvoidUseCaseInUseCase._findOtherUseCaseTypeName(
        type,
        enclosingClassElement: enclosingElement,
      );
      if (useCaseName != null) {
        rule.reportAtNode(parameter, arguments: [useCaseName]);
      }
    }
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (!_isInUseCaseFile) return;
    final enclosingElement = _enclosingClassElement(node);

    final parameters = node.parameters?.parameters;
    if (parameters == null) return;

    for (final parameter in parameters) {
      final type = parameter.declaredFragment?.element.type;
      final useCaseName = AvoidUseCaseInUseCase._findOtherUseCaseTypeName(
        type,
        enclosingClassElement: enclosingElement,
      );
      if (useCaseName != null) {
        rule.reportAtNode(parameter, arguments: [useCaseName]);
      }
    }
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (!_isInUseCaseFile) return;
    final enclosingElement = _enclosingClassElement(node);

    final useCaseName = AvoidUseCaseInUseCase._findOtherUseCaseTypeName(
      node.staticType,
      enclosingClassElement: enclosingElement,
    );
    if (useCaseName != null) {
      rule.reportAtNode(node.constructorName, arguments: [useCaseName]);
    }
  }
}
