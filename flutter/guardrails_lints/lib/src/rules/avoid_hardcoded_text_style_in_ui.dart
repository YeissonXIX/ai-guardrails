import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that UI code in `pages/` and `widgets/` consumes `context.textTheme`
/// (with `.copyWith(...)` when needed) rather than instantiating `TextStyle(...)`
/// directly.
///
/// Delta `TextStyle(...)` objects passed directly as `style:` to
/// `DefaultTextStyle.merge(...)` or `TextSpan(...)` are allowed provided they
/// do not define `fontSize`, `fontFamily`, `fontFamilyFallback`, `height`,
/// `letterSpacing`, or `color`.
class AvoidHardcodedTextStyleInUi extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_hardcoded_text_style_in_ui',
    "Avoid direct 'TextStyle(...)' instantiation in UI code.",
    correctionMessage:
        "Use a typography token from 'context.textTheme' (e.g. 'context.textTheme.bodyMedium?.copyWith(...)') instead.",
    severity: DiagnosticSeverity.WARNING,
  );

  static const Set<String> _deltaAllowedParents = {
    'TextSpan',
    'DefaultTextStyle',
  };

  static const Set<String> _forbiddenDeltaParams = {
    'fontSize',
    'fontFamily',
    'fontFamilyFallback',
    'height',
    'letterSpacing',
    'color',
  };

  AvoidHardcodedTextStyleInUi()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows direct 'TextStyle(...)' instantiation in 'pages/' and "
            "'widgets/' except lightweight style deltas inside 'TextSpan' or "
            "'DefaultTextStyle.merge'.",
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

  static bool _isAllowedDeltaTextStyle(InstanceCreationExpression node) {
    final parent = node.parent;
    if (parent is! NamedArgument || parent.name.lexeme != 'style') {
      return false;
    }

    final argList = parent.parent;
    if (argList is! ArgumentList) return false;

    final owner = argList.parent;
    if (owner is! InstanceCreationExpression) return false;

    final ownerClass = owner.constructorName.type.name.lexeme;
    if (!_deltaAllowedParents.contains(ownerClass)) return false;

    if (ownerClass == 'DefaultTextStyle' &&
        owner.constructorName.name?.name != 'merge') {
      return false;
    }

    for (final arg in node.argumentList.arguments) {
      if (arg is NamedArgument &&
          _forbiddenDeltaParams.contains(arg.name.lexeme)) {
        return false;
      }
    }

    return true;
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidHardcodedTextStyleInUi rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath) || !isUiLayerFile(unitPath)) return;

    final staticType = node.staticType;
    final isTextStyle =
        (staticType is InterfaceType &&
            staticType.element.name == 'TextStyle') ||
        node.constructorName.type.name.lexeme == 'TextStyle';
    if (!isTextStyle) return;

    if (AvoidHardcodedTextStyleInUi._isAllowedDeltaTextStyle(node)) return;

    rule.reportAtNode(node);
  }
}
