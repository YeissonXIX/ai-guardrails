import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that GoRouter navigation calls in `pages/` and `widgets/`
/// (`context.go`, `context.push`, `context.replace`, `context.pushReplacement`,
/// and `GoRouter.of(context).*`) use centralized route constants or path
/// builders from `AppRoutes` instead of hardcoded string literals or
/// interpolations.
class AvoidHardcodedRoutePathsInUi extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_hardcoded_route_paths_in_ui',
    "Do not pass hardcoded route path '{0}' to '{1}()'.",
    correctionMessage:
        "Use a route constant or typed path builder from 'AppRoutes' (in 'router/app_routes.dart') instead.",
    severity: DiagnosticSeverity.WARNING,
  );

  static const Set<String> _pathNavigationMethods = {
    'go',
    'push',
    'replace',
    'pushReplacement',
  };

  AvoidHardcodedRoutePathsInUi()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows hardcoded string literals or interpolations in "
            "'context.go'/'push'/'replace'/'pushReplacement' inside 'pages/' "
            "and 'widgets/'.",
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
    registry.addMethodInvocation(this, visitor);
  }

  static bool _isGoRouterTarget(Expression? target) {
    if (target == null) return false;

    final staticType = target.staticType;
    if (staticType is InterfaceType) {
      final typeName = staticType.element.name;
      if (typeName == 'BuildContext' || typeName == 'GoRouter') {
        return true;
      }
    }

    if (target is SimpleIdentifier && target.name == 'context') {
      return true;
    }

    if (target is MethodInvocation &&
        target.methodName.name == 'of' &&
        target.realTarget is SimpleIdentifier &&
        (target.realTarget as SimpleIdentifier).name == 'GoRouter') {
      return true;
    }

    return false;
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidHardcodedRoutePathsInUi rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath) || !isUiLayerFile(unitPath)) return;

    final methodName = node.methodName.name;
    if (!AvoidHardcodedRoutePathsInUi._pathNavigationMethods.contains(
      methodName,
    )) {
      return;
    }

    if (!AvoidHardcodedRoutePathsInUi._isGoRouterTarget(node.realTarget)) {
      return;
    }

    final args = node.argumentList.arguments;
    if (args.isEmpty) return;

    final firstArg = args.first;
    if (firstArg is NamedArgument) return;

    if (firstArg is StringLiteral) {
      rule.reportAtNode(
        firstArg,
        arguments: [firstArg.toSource(), methodName],
      );
    }
  }
}
