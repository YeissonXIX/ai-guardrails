import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that `TextStyle(...)` definitions inside `TextTheme(...)` or
/// `*Typography` classes (`*_typography.dart`) in `theme/` do not hardcode
/// `color:` or `backgroundColor:`, allowing Material 3 to adapt text contrast
/// automatically across light/dark schemes and surfaces.
class AvoidColorInTextTheme extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_color_in_text_theme',
    "Do not hardcode '{0}:' on 'TextStyle' inside typography/TextTheme definitions.",
    correctionMessage:
        "Remove '{0}:' from the TextTheme style so Material 3 adapts text contrast automatically for light and dark themes.",
    severity: DiagnosticSeverity.WARNING,
  );

  static const Set<String> _forbiddenColorParams = {
    'color',
    'backgroundColor',
  };

  AvoidColorInTextTheme()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows hardcoding 'color:' or 'backgroundColor:' on "
            "'TextStyle' inside 'TextTheme' or '*Typography' definitions in 'theme/'.",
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

  static bool _isTextStyleCreation(InstanceCreationExpression node) {
    final type = node.staticType;
    if (type is InterfaceType && type.element.name == 'TextStyle') return true;
    return node.constructorName.type.name.lexeme == 'TextStyle';
  }

  static bool _isInsideTextThemeOrTypography(
    InstanceCreationExpression node,
    String unitPath,
  ) {
    if (unitPath.endsWith('_typography.dart')) return true;

    final enclosingClass = node.thisOrAncestorOfType<ClassDeclaration>();
    if (enclosingClass != null &&
        enclosingClass.namePart.typeName.lexeme.endsWith('Typography')) {
      return true;
    }

    AstNode? current = node.parent;
    while (current != null) {
      if (current is InstanceCreationExpression) {
        final type = current.staticType;
        if ((type is InterfaceType && type.element.name == 'TextTheme') ||
            current.constructorName.type.name.lexeme == 'TextTheme') {
          return true;
        }
      }
      current = current.parent;
    }

    return false;
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidColorInTextTheme rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath) || !isThemeFile(unitPath)) return;

    if (!AvoidColorInTextTheme._isTextStyleCreation(node)) return;
    if (!AvoidColorInTextTheme._isInsideTextThemeOrTypography(node, unitPath)) {
      return;
    }

    for (final arg in node.argumentList.arguments) {
      if (arg is NamedArgument &&
          AvoidColorInTextTheme._forbiddenColorParams.contains(
            arg.name.lexeme,
          )) {
        if (arg.argumentExpression is NullLiteral) continue;
        rule.reportAtNode(arg, arguments: [arg.name.lexeme]);
      }
    }
  }
}
