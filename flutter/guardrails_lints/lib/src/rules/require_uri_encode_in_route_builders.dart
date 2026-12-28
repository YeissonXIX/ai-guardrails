import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that public `static String` path builder methods inside `*Routes`
/// classes in `router/` encode interpolated `String` / `String?` parameters
/// with `Uri.encodeComponent(...)` so characters like `/`, `?`, `#`, or `%`
/// cannot break route matching.
class RequireUriEncodeInRouteBuilders extends AnalysisRule {
  static const LintCode code = LintCode(
    'require_uri_encode_in_route_builders',
    "Route parameter '{0}' interpolated into a path must be encoded with 'Uri.encodeComponent({0})'.",
    correctionMessage:
        "Wrap '{0}' with 'Uri.encodeComponent({0})' (or build the path with 'Uri(...)').",
    severity: DiagnosticSeverity.WARNING,
  );

  RequireUriEncodeInRouteBuilders()
    : super(
        name: code.lowerCaseName,
        description:
            "Requires 'Uri.encodeComponent(...)' for interpolated String "
            "parameters in public static path builders inside '*Routes' classes.",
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

  static bool _isStringType(DartType? type) {
    return type is InterfaceType && type.isDartCoreString;
  }

  static bool _isUriEncodeComponentCall(Expression expr) {
    if (expr is! MethodInvocation) return false;
    if (expr.methodName.name != 'encodeComponent') return false;
    final target = expr.realTarget;
    return target is SimpleIdentifier && target.name == 'Uri';
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final RequireUriEncodeInRouteBuilders rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath) || !isRouterFile(unitPath)) return;

    if (!node.isStatic || node.isGetter || node.isSetter) return;
    if (node.name.lexeme.startsWith('_')) return;

    final enclosingClass = node.thisOrAncestorOfType<ClassDeclaration>();
    if (enclosingClass == null ||
        !enclosingClass.namePart.typeName.lexeme.endsWith('Routes')) {
      return;
    }

    final returnType = node.declaredFragment?.element.returnType;
    if (!RequireUriEncodeInRouteBuilders._isStringType(returnType)) return;

    final stringParams = <Element>{};
    final params = node.parameters?.parameters ?? const <FormalParameter>[];
    for (final param in params) {
      final element = param.declaredFragment?.element;
      if (element != null &&
          RequireUriEncodeInRouteBuilders._isStringType(element.type)) {
        stringParams.add(element);
      }
    }
    if (stringParams.isEmpty) return;

    final encodedLocals = <Element>{};
    node.body.accept(_EncodedLocalCollector(encodedLocals));
    node.body.accept(
      _InterpolationChecker(rule, stringParams, encodedLocals),
    );
  }
}

class _EncodedLocalCollector extends RecursiveAstVisitor<void> {
  final Set<Element> encodedLocals;

  _EncodedLocalCollector(this.encodedLocals);

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    final init = node.initializer;
    if (init != null &&
        RequireUriEncodeInRouteBuilders._isUriEncodeComponentCall(init)) {
      final element = node.declaredFragment?.element;
      if (element != null) {
        encodedLocals.add(element);
      }
    }
    super.visitVariableDeclaration(node);
  }
}

class _InterpolationChecker extends RecursiveAstVisitor<void> {
  final RequireUriEncodeInRouteBuilders rule;
  final Set<Element> stringParams;
  final Set<Element> encodedLocals;

  _InterpolationChecker(this.rule, this.stringParams, this.encodedLocals);

  @override
  void visitInterpolationExpression(InterpolationExpression node) {
    final expr = node.expression;

    if (RequireUriEncodeInRouteBuilders._isUriEncodeComponentCall(expr)) {
      return;
    }

    if (expr is SimpleIdentifier) {
      final element = expr.element;
      if (element != null &&
          stringParams.contains(element) &&
          !encodedLocals.contains(element)) {
        rule.reportAtNode(node, arguments: [expr.name]);
      }
      return;
    }

    // Also catch unencoded parameter inside expressions like `${id.trim()}`
    // unless wrapped in `Uri.encodeComponent(...)`.
    final unencodedParam = _findUnencodedParamIdentifier(expr);
    if (unencodedParam != null) {
      rule.reportAtNode(node, arguments: [unencodedParam.name]);
    }
  }

  SimpleIdentifier? _findUnencodedParamIdentifier(Expression expr) {
    if (RequireUriEncodeInRouteBuilders._isUriEncodeComponentCall(expr)) {
      return null;
    }
    final finder = _ParamFinder(stringParams, encodedLocals);
    expr.accept(finder);
    return finder.found;
  }
}

class _ParamFinder extends RecursiveAstVisitor<void> {
  final Set<Element> stringParams;
  final Set<Element> encodedLocals;
  SimpleIdentifier? found;

  _ParamFinder(this.stringParams, this.encodedLocals);

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (RequireUriEncodeInRouteBuilders._isUriEncodeComponentCall(node)) {
      return;
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (found != null) return;
    final element = node.element;
    if (element != null &&
        stringParams.contains(element) &&
        !encodedLocals.contains(element)) {
      found = node;
    }
  }
}
