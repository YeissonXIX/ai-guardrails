import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces extracting UI sections into `StatelessWidget` classes instead of
/// `Widget _buildX(...)` helper methods or top-level functions inside `pages/`
/// and `widgets/`.
///
/// Methods annotated with `@override` (e.g. `build`, `buildTransitions`,
/// `SearchDelegate` overrides) and private methods referenced exclusively as
/// tear-offs to `*Builder` named arguments (`itemBuilder`, `separatorBuilder`,
/// `errorBuilder`, etc.) are allowed.
class AvoidReturningWidgets extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_returning_widgets',
    "Avoid returning a 'Widget' from helper '{0}'.",
    correctionMessage:
        "Extract '{0}' into a dedicated 'StatelessWidget' class so it gets its own Element, supports 'const', and enables scoped rebuilds.",
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidReturningWidgets()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows non-override methods and functions returning 'Widget' "
            "or 'List<Widget>' inside 'pages/' and 'widgets/'.",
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
    registry.addCompilationUnit(this, visitor);
  }

  static bool _hasOverrideAnnotation(NodeList<Annotation> metadata) {
    for (final annotation in metadata) {
      if (annotation.name.name == 'override') return true;
    }
    return false;
  }

  static bool _isWidgetOrWidgetListType(DartType? type) {
    if (type is! InterfaceType) return false;

    if (_isWidgetType(type)) return true;

    if (type.isDartCoreList || type.isDartCoreIterable) {
      if (type.typeArguments.isNotEmpty &&
          _isWidgetType(type.typeArguments.first)) {
        return true;
      }
    }

    return false;
  }

  static bool _isWidgetType(DartType? type) {
    if (type is! InterfaceType) return false;
    final name = type.element.name;
    if (name == 'Widget') return true;
    for (final supertype in type.element.allSupertypes) {
      if (supertype.element.name == 'Widget') return true;
    }
    return false;
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidReturningWidgets rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath) || !isUiLayerFile(unitPath)) return;

    // Collect every reference to private methods/functions in the unit so we can
    // allow private helpers used strictly as tear-offs for `*Builder` args.
    final usageCollector = _PrivateHelperUsageCollector();
    node.accept(usageCollector);

    for (final declaration in node.declarations) {
      if (declaration is FunctionDeclaration) {
        if (declaration.isSetter) continue;
        final returnType = declaration.declaredFragment?.element.returnType;
        if (!AvoidReturningWidgets._isWidgetOrWidgetListType(returnType)) {
          continue;
        }
        final name = declaration.name.lexeme;
        final element = declaration.declaredFragment?.element;
        if (name.startsWith('_') &&
            element != null &&
            usageCollector.isUsedOnlyAsBuilderTearOff(element)) {
          continue;
        }
        rule.reportAtToken(declaration.name, arguments: [name]);
      } else if (declaration is ClassDeclaration ||
          declaration is ExtensionDeclaration ||
          declaration is MixinDeclaration) {
        final members = switch (declaration) {
          ClassDeclaration(body: BlockClassBody(:final members)) => members,
          ExtensionDeclaration(body: BlockClassBody(:final members)) => members,
          MixinDeclaration(body: BlockClassBody(:final members)) => members,
          _ => const <ClassMember>[],
        };
        for (final member in members.whereType<MethodDeclaration>()) {
          if (member.isSetter || member.isOperator) continue;
          if (AvoidReturningWidgets._hasOverrideAnnotation(member.metadata)) {
            continue;
          }
          if (member.name.lexeme == 'build') continue;

          final returnType = member.declaredFragment?.element.returnType;
          if (!AvoidReturningWidgets._isWidgetOrWidgetListType(returnType)) {
            continue;
          }

          final name = member.name.lexeme;
          final element = member.declaredFragment?.element;
          if (name.startsWith('_') &&
              element != null &&
              usageCollector.isUsedOnlyAsBuilderTearOff(element)) {
            continue;
          }

          rule.reportAtToken(member.name, arguments: [name]);
        }
      }
    }
  }
}

class _PrivateHelperUsageCollector extends RecursiveAstVisitor<void> {
  final Set<Element> builderTearOffUsages = {};
  final Set<Element> nonBuilderUsages = {};

  bool isUsedOnlyAsBuilderTearOff(Element element) {
    return builderTearOffUsages.contains(element) &&
        !nonBuilderUsages.contains(element);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final element = node.element;
    if (element == null) return;
    if (element is! ExecutableElement) return;
    final name = element.name;
    if (name == null || !name.startsWith('_')) return;

    final parent = node.parent;
    if (parent is NamedArgument) {
      final argName = parent.name.lexeme;
      if (argName == 'builder' || argName.endsWith('Builder')) {
        builderTearOffUsages.add(element);
        return;
      }
    }
    if (parent is PropertyAccess && parent.propertyName == node) {
      final grandParent = parent.parent;
      if (grandParent is NamedArgument) {
        final argName = grandParent.name.lexeme;
        if (argName == 'builder' || argName.endsWith('Builder')) {
          builderTearOffUsages.add(element);
          return;
        }
      }
    }

    nonBuilderUsages.add(element);
  }
}
