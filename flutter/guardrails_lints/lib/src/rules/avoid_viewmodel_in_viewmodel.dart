import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that ViewModels (and Coordinators) do not depend on, accept, or
/// instantiate other ViewModels directly. Cross-screen state and ViewModel
/// communication must go through a Repository broadcast `Stream` (SSOT) or
/// navigation results (`context.pop(result)`).
class AvoidViewModelInViewModel extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_viewmodel_in_viewmodel',
    "ViewModels must not depend on or instantiate another ViewModel ('{0}').",
    correctionMessage:
        "Share state or react to mutations via a broadcast Stream on a Repository, or return navigation results via 'context.pop(result)' instead.",
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidViewModelInViewModel()
    : super(
        name: code.lowerCaseName,
        description:
            'Disallows injecting, accepting, or instantiating another '
            'ViewModel inside a ViewModel.',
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

  static String? _findOtherViewModelTypeName(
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
        if (name != null && isViewModelClassName(name)) {
          return name;
        }
      }

      for (final typeArg in type.typeArguments) {
        final nested = _findOtherViewModelTypeName(
          typeArg,
          enclosingClassElement: enclosingClassElement,
        );
        if (nested != null) return nested;
      }
    } else if (type is FunctionType) {
      final fromReturn = _findOtherViewModelTypeName(
        type.returnType,
        enclosingClassElement: enclosingClassElement,
      );
      if (fromReturn != null) return fromReturn;

      for (final param in type.formalParameters) {
        final fromParam = _findOtherViewModelTypeName(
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
  final AvoidViewModelInViewModel rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  bool get _isGenerated {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    return isGeneratedDartFile(unitPath);
  }

  ClassDeclaration? _enclosingViewModelClass(AstNode node) {
    if (_isGenerated) return null;
    final enclosingClass = node.thisOrAncestorOfType<ClassDeclaration>();
    if (enclosingClass == null) return null;
    if (!isViewModelClassName(enclosingClass.namePart.typeName.lexeme)) {
      return null;
    }
    return enclosingClass;
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    final enclosingClass = _enclosingViewModelClass(node);
    if (enclosingClass == null) return;
    final enclosingElement = enclosingClass.declaredFragment?.element;

    for (final variable in node.fields.variables) {
      final type = variable.declaredFragment?.element.type;
      final viewModelName =
          AvoidViewModelInViewModel._findOtherViewModelTypeName(
            type,
            enclosingClassElement: enclosingElement,
          );
      if (viewModelName != null) {
        rule.reportAtNode(node.fields, arguments: [viewModelName]);
        return;
      }
    }
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    final enclosingClass = _enclosingViewModelClass(node);
    if (enclosingClass == null) return;
    final enclosingElement = enclosingClass.declaredFragment?.element;

    for (final parameter in node.parameters.parameters) {
      if (parameter is FieldFormalParameter) continue;

      final type = parameter.declaredFragment?.element.type;
      final viewModelName =
          AvoidViewModelInViewModel._findOtherViewModelTypeName(
            type,
            enclosingClassElement: enclosingElement,
          );
      if (viewModelName != null) {
        rule.reportAtNode(parameter, arguments: [viewModelName]);
      }
    }
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final enclosingClass = _enclosingViewModelClass(node);
    if (enclosingClass == null) return;
    final enclosingElement = enclosingClass.declaredFragment?.element;

    final parameters = node.parameters?.parameters;
    if (parameters == null) return;

    for (final parameter in parameters) {
      final type = parameter.declaredFragment?.element.type;
      final viewModelName =
          AvoidViewModelInViewModel._findOtherViewModelTypeName(
            type,
            enclosingClassElement: enclosingElement,
          );
      if (viewModelName != null) {
        rule.reportAtNode(parameter, arguments: [viewModelName]);
      }
    }
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final enclosingClass = _enclosingViewModelClass(node);
    if (enclosingClass == null) return;
    final enclosingElement = enclosingClass.declaredFragment?.element;

    final viewModelName = AvoidViewModelInViewModel._findOtherViewModelTypeName(
      node.staticType,
      enclosingClassElement: enclosingElement,
    );
    if (viewModelName != null) {
      rule.reportAtNode(node.constructorName, arguments: [viewModelName]);
    }
  }
}
