import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces the ID-only route boundary:
/// 1. `*Page`, `*ViewModel`, and `*Coordinator` constructors must not accept
///    full domain model classes from `domain/models/` (or `entities/`).
///    Domain `enum`s remain allowed.
/// 2. `GoRouter` navigation calls (`go`, `push`, `replace`, `goNamed`,
///    `pushNamed`) must not pass domain model classes via `extra:`.
class AvoidDomainModelInPageOrViewModelConstructor extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_domain_model_in_page_or_viewmodel_constructor',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  static const Set<String> _goRouterNavMethods = {
    'go',
    'push',
    'replace',
    'goNamed',
    'pushNamed',
    'pushReplacement',
    'pushReplacementNamed',
  };

  AvoidDomainModelInPageOrViewModelConstructor()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows passing domain model classes (non-enum) into '*Page' or "
            "'*ViewModel' constructors or via GoRouter 'extra:'.",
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
    registry.addConstructorDeclaration(this, visitor);
    registry.addMethodInvocation(this, visitor);
  }

  static String? _findDomainModelClassName(DartType? type) {
    if (type == null || type is InvalidType) return null;

    if (type is InterfaceType) {
      final element = type.element;
      if (element is ClassElement && element is! EnumElement) {
        final uri = element.library.uri;
        if (isStrictDomainModelLibraryUri(uri)) {
          return element.name;
        }
      }

      for (final typeArg in type.typeArguments) {
        final nested = _findDomainModelClassName(typeArg);
        if (nested != null) return nested;
      }
    }

    return null;
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidDomainModelInPageOrViewModelConstructor rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  String get _unitPath =>
      context.currentUnit?.file.path ?? context.definingUnit.file.path;

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    if (isGeneratedDartFile(_unitPath) || !isUiLayerFile(_unitPath)) return;

    final enclosingClass = node.thisOrAncestorOfType<ClassDeclaration>();
    if (enclosingClass == null) return;

    final className = enclosingClass.namePart.typeName.lexeme;
    if (!isPageClassName(className) && !isViewModelClassName(className)) {
      return;
    }

    for (final parameter in node.parameters.parameters) {
      final type = parameter.declaredFragment?.element.type;
      final modelName =
          AvoidDomainModelInPageOrViewModelConstructor._findDomainModelClassName(
            type,
          );
      if (modelName != null) {
        rule.reportAtNode(
          parameter,
          arguments: [
            "Do not pass domain model '$modelName' into '$className' constructor.",
            "Pass only the entity 'id' via route path parameters and load '$modelName' through its Repository ('getById(id)') in the ViewModel.",
          ],
        );
      }
    }
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (isGeneratedDartFile(_unitPath)) return;
    if (!isUiLayerFile(_unitPath) && !isRouterFile(_unitPath)) return;

    if (!AvoidDomainModelInPageOrViewModelConstructor._goRouterNavMethods
        .contains(node.methodName.name)) {
      return;
    }

    for (final arg in node.argumentList.arguments) {
      if (arg is NamedArgument && arg.name.lexeme == 'extra') {
        final modelName = AvoidDomainModelInPageOrViewModelConstructor
            ._findDomainModelClassName(arg.argumentExpression.staticType);
        if (modelName != null) {
          rule.reportAtNode(
            arg,
            arguments: [
              "Do not pass domain model '$modelName' via GoRouter 'extra:'.",
              "Pass only the entity 'id' in the route path (via 'AppRoutes') so deep links and browser reloads stay valid.",
            ],
          );
        }
      }
    }
  }
}
