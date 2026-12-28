import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that classes inside `services/` are completely stateless (all
/// fields must be `final` or `const`). Caching and mutable state belong in
/// `repositories/`.
class AvoidStateInServices extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_state_in_services',
    "Field '{0}' in a service must be 'final' or 'const'; services must be stateless.",
    correctionMessage:
        "Make '{0}' final/const or move caching/state management to a repository.",
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidStateInServices()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows mutable fields inside 'services/' so services remain "
            "stateless data-source wrappers.",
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
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidStateInServices rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (!isServiceFile(unitPath)) return;

    if (node.fields.isFinal || node.fields.isConst) return;

    for (final variable in node.fields.variables) {
      rule.reportAtToken(variable.name, arguments: [variable.name.lexeme]);
    }
  }
}
