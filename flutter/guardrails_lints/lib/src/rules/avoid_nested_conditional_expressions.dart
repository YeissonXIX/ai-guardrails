import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces linear, readable UI expressions in `pages/` and `widgets/` by
/// disallowing nested ternary (`? :`) expressions and ternary expressions
/// inside string interpolations (`'${cond ? a : b}'`).
class AvoidNestedConditionalExpressions extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_nested_conditional_expressions',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidNestedConditionalExpressions()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows nested conditional (ternary) expressions and ternary "
            "expressions inside string interpolations in 'pages/' and 'widgets/'.",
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
    registry.addConditionalExpression(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidNestedConditionalExpressions rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitConditionalExpression(ConditionalExpression node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath) || !isUiLayerFile(unitPath)) return;

    AstNode? current = node.parent;
    while (current != null) {
      if (current is FunctionExpression || current is Statement) {
        return;
      }

      if (current is ConditionalExpression) {
        rule.reportAtNode(
          node,
          arguments: [
            'Avoid nesting ternary (? :) expressions.',
            'Extract a small StatelessWidget or helper using early returns or a switch expression.',
          ],
        );
        return;
      }

      if (current is InterpolationExpression) {
        rule.reportAtNode(
          node,
          arguments: [
            'Avoid placing ternary (? :) expressions inside string interpolations.',
            'Compute the string value in a local variable or helper before interpolating it.',
          ],
        );
        return;
      }

      current = current.parent;
    }
  }
}
