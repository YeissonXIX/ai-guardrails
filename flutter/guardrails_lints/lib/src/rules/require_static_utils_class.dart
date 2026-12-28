import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that `*Utils` classes inside `utils/` are non-instantiable
/// `abstract final class` namespaces containing only static members.
class RequireStaticUtilsClass extends AnalysisRule {
  static const LintCode code = LintCode(
    'require_static_utils_class',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  RequireStaticUtilsClass()
    : super(
        name: code.lowerCaseName,
        description:
            "Enforces that '*Utils' classes inside 'utils/' are "
            "'abstract final class' declarations with static members only.",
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
  final RequireStaticUtilsClass rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath) || !isUtilsFile(unitPath)) return;

    final nameToken = node.namePart.typeName;
    final className = nameToken.lexeme;
    if (!className.endsWith('Utils')) return;

    if (node.abstractKeyword == null || node.finalKeyword == null) {
      rule.reportAtToken(
        nameToken,
        arguments: [
          "Utility class '$className' must be declared as 'abstract final class'.",
          "Change the declaration to 'abstract final class $className' so it cannot be instantiated or subclassed.",
        ],
      );
    }

    final members = switch (node.body) {
      BlockClassBody(:final members) => members,
      _ => const <ClassMember>[],
    };

    for (final member in members) {
      if (member is FieldDeclaration && !member.isStatic) {
        for (final variable in member.fields.variables) {
          rule.reportAtToken(
            variable.name,
            arguments: [
              "Utility class '$className' must not declare instance field '${variable.name.lexeme}'.",
              "Make '${variable.name.lexeme}' static, or extract stateful logic into a dedicated helper class.",
            ],
          );
        }
      } else if (member is ConstructorDeclaration) {
        final ctorName = member.name?.lexeme;
        final isPrivate = ctorName != null && ctorName.startsWith('_');
        if (!isPrivate) {
          rule.reportAtNode(
            member,
            arguments: [
              "Utility class '$className' must not declare public constructors.",
              "Remove the constructor; 'abstract final class $className' cannot be instantiated.",
            ],
          );
        }
      } else if (member is MethodDeclaration && !member.isStatic) {
        rule.reportAtToken(
          member.name,
          arguments: [
            "Method '${member.name.lexeme}' in utility class '$className' must be 'static'.",
            "Mark '${member.name.lexeme}' as 'static', or extract stateful logic into a dedicated helper class.",
          ],
        );
      }
    }
  }
}
