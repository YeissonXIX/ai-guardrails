import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that UI code in `pages/` and `widgets/` consumes semantic theme
/// tokens (`context.colorScheme`, `context.semanticColors`) instead of
/// hardcoding `Color(...)`, `Color.from*`, `Colors.*`, or `CupertinoColors.*`
/// (with `Colors.transparent` and `CupertinoColors.transparent` explicitly
/// allowed).
class AvoidHardcodedColorsInUi extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_hardcoded_colors_in_ui',
    "Avoid hardcoded color '{0}' in UI code.",
    correctionMessage:
        "Use theme tokens such as 'context.colorScheme' or 'context.semanticColors' instead of raw Color/Colors literals.",
    severity: DiagnosticSeverity.WARNING,
  );

  static const Set<String> _paletteClassNames = {
    'Colors',
    'CupertinoColors',
  };

  AvoidHardcodedColorsInUi()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows hardcoded 'Color(...)', 'Colors.*', and "
            "'CupertinoColors.*' (except 'transparent') inside 'pages/' and 'widgets/'.",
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
    registry.addPrefixedIdentifier(this, visitor);
    registry.addPropertyAccess(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidHardcodedColorsInUi rule;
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

    final staticType = node.staticType;
    final isColor =
        (staticType is InterfaceType && staticType.element.name == 'Color') ||
        node.constructorName.type.name.lexeme == 'Color';
    if (!isColor) return;

    rule.reportAtNode(node, arguments: [node.toSource()]);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    if (!_isInUi) return;

    final prefixName = node.prefix.name;
    final memberName = node.identifier.name;
    if (!AvoidHardcodedColorsInUi._paletteClassNames.contains(prefixName)) {
      return;
    }
    if (memberName == 'transparent') return;

    rule.reportAtNode(node, arguments: [node.toSource()]);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    if (!_isInUi) return;

    final target = node.target;
    if (target is PrefixedIdentifier &&
        AvoidHardcodedColorsInUi._paletteClassNames.contains(
          target.identifier.name,
        )) {
      if (node.propertyName.name == 'transparent') return;
      rule.reportAtNode(node, arguments: [node.toSource()]);
    }
  }
}
