import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that `context.watch` and `context.select` are never called inside
/// event callbacks (`on*`, `validator`, `onSaved`, `confirmDismiss`) or
/// lifecycle/handler methods (`initState`, `dispose`, non-Widget methods), and
/// that actions are never invoked through a `context.watch` reference inside
/// event callbacks (use `context.read` instead).
///
/// Builder callbacks (`builder`, `itemBuilder`, `*Builder`) are explicitly
/// excluded so `context.watch`/`select` remain valid inside widget builders.
class AvoidWatchInCallbacks extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_watch_in_callbacks',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  static const Set<String> _reactiveMethods = {'watch', 'select'};

  static const Set<String> _eventCallbackExactNames = {'validator', 'confirmDismiss'};

  static const Set<String> _disallowedLifecycleMethods = {
    'initState',
    'dispose',
    'didChangeDependencies',
    'didUpdateWidget',
  };

  AvoidWatchInCallbacks()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows calling 'context.watch'/'context.select' inside event "
            "callbacks or lifecycle methods, and disallows invoking actions "
            "through a 'context.watch' variable inside callbacks.",
      );

  @override
  DiagnosticCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    if (!context.isInLibDir || context.isInTestDirectory) return;

    final visitor = _Visitor(this, context);
    registry.addMethodDeclaration(this, visitor);
  }

  static bool _isEventCallbackArgName(String name) {
    if (name.endsWith('Builder') || name == 'builder') return false;
    if (_eventCallbackExactNames.contains(name)) return true;
    return name.startsWith('on') && name.length > 2 && name[2] == name[2].toUpperCase();
  }

  static bool _isWatchOrSelectCall(MethodInvocation node) {
    final name = node.methodName.name;
    if (!_reactiveMethods.contains(name)) return false;

    final target = node.realTarget;
    if (target == null) return false;
    final targetType = target.staticType;
    if (targetType is InterfaceType && targetType.element.name == 'BuildContext') {
      return true;
    }
    if (target is SimpleIdentifier && target.name == 'context') {
      return true;
    }
    return false;
  }

  static const Set<String> _commandTypeNames = {'Command', 'Command0', 'Command1'};

  static bool _isCommandType(DartType? type) {
    if (type is! InterfaceType) return false;
    final name = type.element.name;
    if (name != null && _commandTypeNames.contains(name)) return true;
    for (final supertype in type.element.allSupertypes) {
      if (_commandTypeNames.contains(supertype.element.name)) {
        return true;
      }
    }
    return false;
  }

  static SimpleIdentifier? _findRootWatchedIdentifier(
    Expression? expression,
    Set<Element> watchedVariables,
  ) {
    var current = expression;
    while (current != null) {
      if (current is SimpleIdentifier) {
        return watchedVariables.contains(current.element) ? current : null;
      }
      if (current is PrefixedIdentifier) {
        current = current.prefix;
      } else if (current is PropertyAccess) {
        current = current.realTarget;
      } else if (current is ParenthesizedExpression) {
        current = current.expression;
      } else {
        return null;
      }
    }
    return null;
  }

  static bool _isWidgetReturnType(DartType? type) {
    if (type is! InterfaceType) return false;
    if (type.element.name == 'Widget') return true;
    for (final supertype in type.element.allSupertypes) {
      if (supertype.element.name == 'Widget') return true;
    }
    return false;
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidWatchInCallbacks rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final unitPath = context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath) || !isUiLayerFile(unitPath)) return;

    final methodName = node.name.lexeme;
    final returnType = node.declaredFragment?.element.returnType;
    final isBuildLike =
        methodName == 'build' || AvoidWatchInCallbacks._isWidgetReturnType(returnType);

    if (!isBuildLike) {
      final isLifecycle = AvoidWatchInCallbacks._disallowedLifecycleMethods.contains(methodName);
      if (isLifecycle || !node.isGetter) {
        node.body.accept(_NonBuildWatchVisitor(rule, methodName));
      }
      return;
    }

    // Inside `build()` (or Widget-returning methods):
    // 1. Collect local variables initialized with `context.watch(...)`.
    // 2. Check event callbacks for direct `watch`/`select` calls AND action
    //    invocations/tear-offs on watched variables.
    final watchedVariables = <Element>{};
    node.body.accept(_BuildWatchAnalyzer(rule, watchedVariables));
  }
}

class _NonBuildWatchVisitor extends RecursiveAstVisitor<void> {
  final AvoidWatchInCallbacks rule;
  final String methodName;

  _NonBuildWatchVisitor(this.rule, this.methodName);

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (AvoidWatchInCallbacks._isWatchOrSelectCall(node)) {
      rule.reportAtNode(
        node,
        arguments: [
          "Do not call 'context.${node.methodName.name}' inside '$methodName()'.",
          "Use 'context.read<...>()' outside 'build()' and widget builders.",
        ],
      );
      return;
    }
    super.visitMethodInvocation(node);
  }
}

class _BuildWatchAnalyzer extends RecursiveAstVisitor<void> {
  final AvoidWatchInCallbacks rule;
  final Set<Element> watchedVariables;

  _BuildWatchAnalyzer(this.rule, this.watchedVariables);

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    final init = node.initializer;
    if (init is MethodInvocation &&
        init.methodName.name == 'watch' &&
        AvoidWatchInCallbacks._isWatchOrSelectCall(init)) {
      final element = node.declaredFragment?.element;
      if (element != null) {
        watchedVariables.add(element);
      }
    }
    super.visitVariableDeclaration(node);
  }

  @override
  void visitNamedArgument(NamedArgument node) {
    final argName = node.name.lexeme;
    final expr = node.argumentExpression;

    if (AvoidWatchInCallbacks._isEventCallbackArgName(argName)) {
      _checkEventCallbackExpression(expr, argName);
      return;
    }

    super.visitNamedArgument(node);
  }

  void _checkEventCallbackExpression(Expression expr, String argName) {
    if (expr is ParenthesizedExpression) {
      _checkEventCallbackExpression(expr.expression, argName);
      return;
    }

    if (expr is ConditionalExpression) {
      _checkEventCallbackExpression(expr.thenExpression, argName);
      _checkEventCallbackExpression(expr.elseExpression, argName);
      return;
    }

    // Check tear-off passed directly: `onPressed: viewModel.submit`
    if (expr is PrefixedIdentifier &&
        watchedVariables.contains(expr.prefix.element) &&
        expr.identifier.element is MethodElement) {
      rule.reportAtNode(
        expr,
        arguments: [
          "Do not invoke action '${expr.identifier.name}' via a 'context.watch' reference inside '$argName'.",
          "Call 'context.read<...>().${expr.identifier.name}()' inside the callback instead.",
        ],
      );
      return;
    }

    // Check Command tear-off passed directly: `onPressed: viewModel.submitCommand.execute`
    if (expr is PropertyAccess &&
        expr.propertyName.element is MethodElement &&
        AvoidWatchInCallbacks._isCommandType(expr.realTarget.staticType) &&
        AvoidWatchInCallbacks._findRootWatchedIdentifier(expr.realTarget, watchedVariables) !=
            null) {
      rule.reportAtNode(
        expr,
        arguments: [
          "Do not invoke action '${expr.propertyName.name}' via a 'context.watch' reference inside '$argName'.",
          "Call 'context.read<...>()' inside the callback instead.",
        ],
      );
      return;
    }

    if (expr is FunctionExpression) {
      expr.body.accept(_EventCallbackVisitor(rule, argName, watchedVariables));
      return;
    }

    expr.accept(this);
  }
}

class _EventCallbackVisitor extends RecursiveAstVisitor<void> {
  final AvoidWatchInCallbacks rule;
  final String callbackArgName;
  final Set<Element> watchedVariables;

  _EventCallbackVisitor(this.rule, this.callbackArgName, this.watchedVariables);

  @override
  void visitNamedArgument(NamedArgument node) {
    // Allow widget builders nested inside a callback (e.g., showDialog(builder: ...)).
    final name = node.name.lexeme;
    if (name == 'builder' || name.endsWith('Builder')) {
      return;
    }
    super.visitNamedArgument(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (AvoidWatchInCallbacks._isWatchOrSelectCall(node)) {
      rule.reportAtNode(
        node,
        arguments: [
          "Do not call 'context.${node.methodName.name}' inside '$callbackArgName'.",
          "Use 'context.read<...>()' inside event callbacks.",
        ],
      );
      return;
    }

    final target = node.realTarget;
    if (target is SimpleIdentifier && watchedVariables.contains(target.element)) {
      rule.reportAtNode(
        node,
        arguments: [
          "Do not invoke '${node.methodName.name}()' through 'context.watch' variable '${target.name}' inside '$callbackArgName'.",
          "Use 'context.read<...>().${node.methodName.name}()' inside event callbacks.",
        ],
      );
      return;
    }

    if (target != null && AvoidWatchInCallbacks._isCommandType(target.staticType)) {
      final rootWatched = AvoidWatchInCallbacks._findRootWatchedIdentifier(
        target,
        watchedVariables,
      );
      if (rootWatched != null) {
        rule.reportAtNode(
          node,
          arguments: [
            "Do not invoke '${node.methodName.name}()' through 'context.watch' variable '${rootWatched.name}' inside '$callbackArgName'.",
            "Use 'context.read<...>()' inside event callbacks.",
          ],
        );
        return;
      }
    }

    super.visitMethodInvocation(node);
  }
}
