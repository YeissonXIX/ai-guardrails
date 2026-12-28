import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that every `IconButton` (including `.filled`, `.filledTonal`, and
/// `.outlined`) in `pages/` and `widgets/` provides a non-null `tooltip:`
/// argument for accessibility (unless wrapped directly inside a `Tooltip`).
class RequireIconButtonTooltip extends AnalysisRule {
  static const LintCode code = LintCode(
    'require_icon_button_tooltip',
    "'IconButton' must provide a non-null 'tooltip' for accessibility.",
    correctionMessage:
        "Add a descriptive 'tooltip:' argument to this 'IconButton' (updating dynamically for toggle actions).",
    severity: DiagnosticSeverity.WARNING,
  );

  RequireIconButtonTooltip()
    : super(
        name: code.lowerCaseName,
        description:
            "Requires a non-null 'tooltip:' argument on every 'IconButton' "
            "(including '.filled', '.filledTonal', and '.outlined') in 'pages/' "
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
    registry.addInstanceCreationExpression(this, visitor);
  }

  static bool _isDirectChildOfTooltip(InstanceCreationExpression node) {
    final parent = node.parent;
    if (parent is! NamedArgument || parent.name.lexeme != 'child') {
      return false;
    }
    final argList = parent.parent;
    if (argList is! ArgumentList) return false;
    final owner = argList.parent;
    if (owner is! InstanceCreationExpression) return false;

    final type = owner.staticType;
    return (type is InterfaceType && type.element.name == 'Tooltip') ||
        owner.constructorName.type.name.lexeme == 'Tooltip';
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final RequireIconButtonTooltip rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath) || !isUiLayerFile(unitPath)) return;

    final staticType = node.staticType;
    final isIconButton =
        (staticType is InterfaceType &&
            staticType.element.name == 'IconButton') ||
        node.constructorName.type.name.lexeme == 'IconButton';
    if (!isIconButton) return;

    if (RequireIconButtonTooltip._isDirectChildOfTooltip(node)) return;

    NamedArgument? tooltipArg;
    for (final arg in node.argumentList.arguments) {
      if (arg is NamedArgument && arg.name.lexeme == 'tooltip') {
        tooltipArg = arg;
        break;
      }
    }

    if (tooltipArg == null || tooltipArg.argumentExpression is NullLiteral) {
      rule.reportAtNode(node.constructorName);
    }
  }
}
