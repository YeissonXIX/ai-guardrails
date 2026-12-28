import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that router classes inside `router/` remain immutable and fully
/// initialized on construction (no `late` fields, no mutable fields, no
/// non-`const` static fields, and no mutable setup methods).
class RequireImmutableRouterClass extends AnalysisRule {
  static const LintCode code = LintCode(
    'require_immutable_router_class',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  static const Set<String> _forbiddenSetupMethodNames = {
    'setup',
    'init',
    'initialize',
    'configure',
  };

  RequireImmutableRouterClass()
    : super(
        name: code.lowerCaseName,
        description:
            "Enforces that router classes inside 'router/' have immutable "
            "non-'late' fields and no mutable setup methods.",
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
    registry.addClassDeclaration(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final RequireImmutableRouterClass rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath) || !isRouterFile(unitPath)) return;

    final className = node.namePart.typeName.lexeme;
    if (className.endsWith('Routes')) return;

    final members = switch (node.body) {
      BlockClassBody(:final members) => members,
      _ => const <ClassMember>[],
    };

    for (final member in members) {
      if (member is FieldDeclaration) {
        if (member.isStatic) {
          if (!member.fields.isConst) {
            for (final variable in member.fields.variables) {
              rule.reportAtToken(
                variable.name,
                arguments: [
                  "Static field '${variable.name.lexeme}' in router class '$className' must be 'const'.",
                  "Make '${variable.name.lexeme}' 'static const' or avoid storing mutable global state on '$className'.",
                ],
              );
            }
          }
          continue;
        }

        if (member.fields.isLate) {
          for (final variable in member.fields.variables) {
            rule.reportAtToken(
              variable.name,
              arguments: [
                "Field '${variable.name.lexeme}' in router class '$className' must not use 'late'.",
                "Initialize '${variable.name.lexeme}' directly via constructor or factory without 'late'.",
              ],
            );
          }
        } else if (!member.fields.isFinal) {
          for (final variable in member.fields.variables) {
            rule.reportAtToken(
              variable.name,
              arguments: [
                "Field '${variable.name.lexeme}' in router class '$className' must be 'final'.",
                "Mark '${variable.name.lexeme}' as 'final' to keep '$className' immutable.",
              ],
            );
          }
        }
      } else if (member is MethodDeclaration &&
          !member.isStatic &&
          !member.isGetter &&
          !member.isSetter &&
          !member.isOperator) {
        final methodName = member.name.lexeme;
        if (RequireImmutableRouterClass._forbiddenSetupMethodNames.contains(
          methodName,
        )) {
          rule.reportAtToken(
            member.name,
            arguments: [
              "Router class '$className' must not declare mutable setup method '$methodName'.",
              "Construct 'GoRouter' inside the '$className' constructor or factory instead.",
            ],
          );
        }
      }
    }
  }
}
