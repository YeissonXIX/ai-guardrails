import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that ViewModels (or Coordinators) are never instantiated directly
/// inside UI files (`pages/`, `widgets/`, etc.) outside a `create:` callback
/// (such as `ChangeNotifierProvider(create: (_) => ...)`).
class AvoidViewModelCreationInUi extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_viewmodel_creation_in_ui',
    "Do not instantiate '{0}' directly in UI code outside a 'create:' callback.",
    correctionMessage:
        "Provide '{0}' via 'ChangeNotifierProvider(create: (_) => {0}(...))' in 'router/' (or a scoped modal builder) so it survives rebuilds and is disposed automatically.",
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidViewModelCreationInUi()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows instantiating '*ViewModel' or '*Coordinator' classes "
            "directly inside UI files outside a 'create:' callback.",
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
    registry.addInstanceCreationExpression(this, visitor);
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
  final AvoidViewModelCreationInUi rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  bool get _isInUi {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    return !isGeneratedDartFile(unitPath) && isUiLayerFile(unitPath);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (!_isInUi) return;

    final enclosingClass = node.thisOrAncestorOfType<ClassDeclaration>();
    final enclosingElement = enclosingClass?.declaredFragment?.element;

    final staticType = node.staticType;
    final String? viewModelName;
    if (staticType is InterfaceType && staticType.element is ClassElement) {
      if (staticType.element == enclosingElement) return;
      final name = staticType.element.name;
      viewModelName = (name != null && isViewModelClassName(name))
          ? name
          : null;
    } else {
      final rawName = node.constructorName.type.name.lexeme;
      if (enclosingClass?.namePart.typeName.lexeme == rawName) return;
      viewModelName = isViewModelClassName(rawName) ? rawName : null;
    }

    if (viewModelName == null) return;
    if (AvoidViewModelCreationInUi._isInsideCreateCallback(node)) return;

    rule.reportAtNode(node.constructorName, arguments: [viewModelName]);
  }
}
