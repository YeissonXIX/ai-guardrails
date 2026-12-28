import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that `build()` methods in `pages/` and `widgets/` remain pure:
/// no direct calls to `setState`, `notifyListeners`, dialogs/sheets/snackbars,
/// navigation methods, `State` field mutations, or `TextEditingController.text`
/// assignments (expressions inside nested callbacks/closures are allowed).
class AvoidSideEffectsInBuild extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_side_effects_in_build',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  static const Set<String> _forbiddenTopLevelOrInstanceCalls = {
    'setState',
    'notifyListeners',
    'showDialog',
    'showModalBottomSheet',
    'showGeneralDialog',
    'showBottomSheet',
    'showDatePicker',
    'showTimePicker',
    'showSnackBar',
  };

  static const Set<String> _forbiddenNavigationMethods = {
    'go',
    'push',
    'pop',
    'replace',
    'goNamed',
    'pushNamed',
    'pushReplacement',
    'pushReplacementNamed',
    'pushAndRemoveUntil',
    'popUntil',
  };

  AvoidSideEffectsInBuild()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows state mutations, controller text mutations, and "
            "navigation/dialog/toast side effects directly inside 'build()'.",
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
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidSideEffectsInBuild rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath) || !isUiLayerFile(unitPath)) return;

    if (node.name.lexeme != 'build' || node.isStatic) return;

    final enclosingClass = node.thisOrAncestorOfType<ClassDeclaration>();
    final enclosingClassElement = enclosingClass?.declaredFragment?.element;

    node.body.accept(_BuildBodyVisitor(rule, enclosingClassElement));
  }
}

class _BuildBodyVisitor extends RecursiveAstVisitor<void> {
  final AvoidSideEffectsInBuild rule;
  final ClassElement? enclosingClassElement;

  _BuildBodyVisitor(this.rule, this.enclosingClassElement);

  @override
  void visitFunctionExpression(FunctionExpression node) {
    // Stop traversal inside callbacks/closures (onPressed, addPostFrameCallback, etc.).
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    // Stop traversal inside nested local helper functions.
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final methodName = node.methodName.name;

    if (AvoidSideEffectsInBuild._forbiddenTopLevelOrInstanceCalls.contains(
      methodName,
    )) {
      rule.reportAtNode(
        node,
        arguments: [
          "Avoid calling '$methodName()' directly inside 'build()'.",
          "Trigger side effects from user callbacks, lifecycle methods, or a ViewModel instead of 'build()'.",
        ],
      );
      return;
    }

    if (AvoidSideEffectsInBuild._forbiddenNavigationMethods.contains(
          methodName,
        ) &&
        _isNavigationTarget(node.realTarget)) {
      rule.reportAtNode(
        node,
        arguments: [
          "Avoid triggering navigation ('$methodName()') directly inside 'build()'.",
          "Handle redirects in 'router/' or trigger navigation from event callbacks instead of 'build()'.",
        ],
      );
      return;
    }

    super.visitMethodInvocation(node);
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    final lhs = node.leftHandSide;

    if (_isEnclosingClassField(node)) {
      rule.reportAtNode(
        node,
        arguments: [
          "Avoid mutating widget/State field '${lhs.toSource()}' inside 'build()'.",
          "Keep 'build()' pure and mutate state only inside callbacks, 'initState()', or 'didUpdateWidget()'.",
        ],
      );
    } else if (_isTextEditingControllerTextProperty(lhs)) {
      rule.reportAtNode(
        node,
        arguments: [
          "Avoid assigning '${lhs.toSource()}' inside 'build()'.",
          "Update 'TextEditingController.text' in 'initState()', 'didUpdateWidget()', or an event handler instead of 'build()'.",
        ],
      );
    }

    super.visitAssignmentExpression(node);
  }

  bool _isNavigationTarget(Expression? target) {
    if (target == null) return false;

    final staticType = target.staticType;
    if (staticType is InterfaceType) {
      final typeName = staticType.element.name;
      if (typeName == 'BuildContext' ||
          typeName == 'NavigatorState' ||
          typeName == 'GoRouter') {
        return true;
      }
    }

    if (target is SimpleIdentifier) {
      return target.name == 'context' || target.name == 'Navigator';
    }
    if (target is MethodInvocation) {
      final receiver = target.realTarget;
      if (receiver is SimpleIdentifier &&
          (receiver.name == 'Navigator' || receiver.name == 'GoRouter') &&
          target.methodName.name == 'of') {
        return true;
      }
    }

    return false;
  }

  bool _isEnclosingClassField(AssignmentExpression node) {
    if (enclosingClassElement == null) return false;

    final lhs = node.leftHandSide;
    final isLocalOrThisTarget =
        lhs is SimpleIdentifier ||
        (lhs is PropertyAccess && lhs.target is ThisExpression) ||
        (lhs is PrefixedIdentifier && lhs.prefix.name == 'this');
    if (!isLocalOrThisTarget) return false;

    final writeElement = node.writeElement;
    if (writeElement == null) return false;
    final enclosing = writeElement.enclosingElement;
    if (enclosing == enclosingClassElement) {
      return writeElement is FieldElement ||
          writeElement is PropertyAccessorElement;
    }
    return false;
  }

  bool _isTextEditingControllerTextProperty(Expression lhs) {
    String? propName;
    DartType? targetType;

    if (lhs is PrefixedIdentifier) {
      propName = lhs.identifier.name;
      targetType = lhs.prefix.staticType;
    } else if (lhs is PropertyAccess) {
      propName = lhs.propertyName.name;
      targetType = lhs.realTarget.staticType;
    }

    if (propName != 'text' && propName != 'value') return false;
    if (targetType is InterfaceType) {
      return targetType.element.name == 'TextEditingController';
    }
    return false;
  }
}
