import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that ViewModels (or Coordinators) in `router/` are never stored as
/// fields on router classes, never read from `BuildContext` (`context.read`,
/// `context.watch`, `context.select`, `Provider.of`), never re-provided via
/// `.value(...)`, and are only instantiated inside a `create:` callback (e.g.
/// `ChangeNotifierProvider(create: (_) => *ViewModel(...))`) so their lifecycle
/// remains scoped to their route.
class AvoidViewModelInstanceInRouter extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_viewmodel_instance_in_router',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  static const Set<String> _contextLookupMethods = {
    'read',
    'watch',
    'select',
  };

  static const Set<String> _valueProviderClassNames = {
    'ChangeNotifierProvider',
    'Provider',
    'ListenableProvider',
  };

  AvoidViewModelInstanceInRouter()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows storing ViewModels as fields in 'router/', reading or "
            "re-providing them via '.value', or instantiating them outside a "
            "'ChangeNotifierProvider(create: ...)' callback.",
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
    registry.addInstanceCreationExpression(this, visitor);
    registry.addMethodInvocation(this, visitor);
  }

  static bool _isViewModelName(String name) {
    return name.endsWith('ViewModel') || name.endsWith('Coordinator');
  }

  static String? _findViewModelTypeName(DartType? type) {
    if (type == null || type is InvalidType) return null;

    if (type is InterfaceType) {
      final element = type.element;
      if (element is ClassElement && element is! EnumElement) {
        final name = element.name;
        if (name != null && _isViewModelName(name)) {
          return name;
        }
      }

      for (final typeArg in type.typeArguments) {
        final nested = _findViewModelTypeName(typeArg);
        if (nested != null) return nested;
      }
    }

    return null;
  }

  static bool _isInsideCreateCallback(AstNode node) {
    AstNode? current = node.parent;
    while (current != null) {
      if (current is FunctionExpression) {
        final fnParent = current.parent;
        if (fnParent is NamedArgument && fnParent.name.lexeme == 'create') {
          return true;
        }
      }
      if (current is ClassDeclaration || current is CompilationUnit) {
        return false;
      }
      current = current.parent;
    }
    return false;
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidViewModelInstanceInRouter rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  bool get _isInRouter {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    return !isGeneratedDartFile(unitPath) && isRouterFile(unitPath);
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    if (!_isInRouter) return;

    final enclosingClass = node.thisOrAncestorOfType<ClassDeclaration>();
    final className = enclosingClass?.namePart.typeName.lexeme ?? 'Router';

    for (final variable in node.fields.variables) {
      final fieldType = variable.declaredFragment?.element.type;
      final viewModelName =
          AvoidViewModelInstanceInRouter._findViewModelTypeName(fieldType);
      if (viewModelName != null) {
        rule.reportAtToken(
          variable.name,
          arguments: [
            "Router class '$className' must not store ViewModel field '${variable.name.lexeme}' ('$viewModelName').",
            "Scope '$viewModelName' to its route with 'ChangeNotifierProvider(create: (_) => ...)' instead of keeping it on '$className'.",
          ],
        );
      }
    }
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (!_isInRouter) return;

    // Check `ChangeNotifierProvider.value(value: existingVm, ...)`
    final constructorId = node.constructorName.name?.name;
    final createdClassName = node.constructorName.type.name.lexeme;
    if (constructorId == 'value' &&
        AvoidViewModelInstanceInRouter._valueProviderClassNames.contains(
          createdClassName,
        )) {
      for (final arg in node.argumentList.arguments) {
        if (arg is NamedArgument && arg.name.lexeme == 'value') {
          final valueExpr = arg.argumentExpression;
          if (valueExpr is InstanceCreationExpression) {
            // Direct instantiation inside `.value` is reported below.
            continue;
          }
          final vmName = AvoidViewModelInstanceInRouter._findViewModelTypeName(
            valueExpr.staticType,
          );
          if (vmName != null) {
            rule.reportAtNode(
              node.constructorName,
              arguments: [
                "Do not re-provide '$vmName' via '$createdClassName.value' in 'router/'.",
                "Scope each route's ViewModel with 'ChangeNotifierProvider(create: (_) => ...)' and share state through a Repository instead.",
              ],
            );
          }
        }
      }
      return;
    }

    final staticType = node.staticType;
    final String? viewModelName;
    if (staticType is InterfaceType && staticType.element is ClassElement) {
      final name = staticType.element.name;
      viewModelName =
          (name != null &&
              AvoidViewModelInstanceInRouter._isViewModelName(name))
          ? name
          : null;
    } else {
      final rawName = node.constructorName.type.name.lexeme;
      viewModelName = AvoidViewModelInstanceInRouter._isViewModelName(rawName)
          ? rawName
          : null;
    }

    if (viewModelName == null) return;
    if (AvoidViewModelInstanceInRouter._isInsideCreateCallback(node)) return;

    rule.reportAtNode(
      node.constructorName,
      arguments: [
        "Do not instantiate '$viewModelName' directly in 'router/' outside a 'create:' callback.",
        "Wrap the route page in 'ChangeNotifierProvider(create: (_) => $viewModelName(...), child: const ...Page())' so it survives rebuilds and is disposed automatically.",
      ],
    );
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (!_isInRouter) return;

    final methodName = node.methodName.name;
    final targetName = switch (node.realTarget) {
      SimpleIdentifier(:final name) => name,
      _ => null,
    };

    final isContextLookup =
        AvoidViewModelInstanceInRouter._contextLookupMethods.contains(
          methodName,
        );
    final isProviderOf = methodName == 'of' && targetName == 'Provider';
    if (!isContextLookup && !isProviderOf) return;

    String? viewModelName;
    final typeArgs = node.typeArguments?.arguments;
    if (typeArgs != null && typeArgs.isNotEmpty) {
      viewModelName = AvoidViewModelInstanceInRouter._findViewModelTypeName(
        typeArgs.first.type,
      );
    }
    viewModelName ??= AvoidViewModelInstanceInRouter._findViewModelTypeName(
      node.staticType,
    );

    if (viewModelName == null) return;

    rule.reportAtNode(
      node,
      arguments: [
        "Do not read '$viewModelName' from context in 'router/'.",
        "Keep routes decoupled from other ViewModels; read shared state from domain repositories via 'AppDependencies' instead.",
      ],
    );
  }
}
