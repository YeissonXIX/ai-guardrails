import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that public token/theme namespace classes inside `theme/` (classes
/// without `extends`, `implements`, or `with` clauses, such as `AppColors`,
/// `AppSpacing`, `AppRadius`, `AppTypography`, `AppTheme`) are declared as
/// non-instantiable `abstract final class`es containing only static members.
///
/// Subclasses of Flutter types (e.g. `ThemeExtension`, `PageTransitionsBuilder`,
/// `ShapeBorder`) are excluded automatically.
class RequireStaticThemeClasses extends AnalysisRule {
  static const LintCode code = LintCode(
    'require_static_theme_classes',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  RequireStaticThemeClasses()
    : super(
        name: code.lowerCaseName,
        description:
            "Enforces that public standalone token/theme classes inside 'theme/' "
            "are 'abstract final class' declarations with static members only.",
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
  final RequireStaticThemeClasses rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath) || !isThemeFile(unitPath)) return;

    final nameToken = node.namePart.typeName;
    final className = nameToken.lexeme;
    if (className.startsWith('_')) return;

    // Exclude subclasses/implementations/mixins (e.g. ThemeExtension, ShapeBorder,
    // PageTransitionsBuilder, WidgetStateProperty).
    if (node.extendsClause != null ||
        node.implementsClause != null ||
        node.withClause != null) {
      return;
    }

    if (node.abstractKeyword == null || node.finalKeyword == null) {
      rule.reportAtToken(
        nameToken,
        arguments: [
          "Theme token namespace '$className' must be declared as 'abstract final class'.",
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
              "Theme namespace '$className' must not declare instance field '${variable.name.lexeme}'.",
              "Declare '${variable.name.lexeme}' as 'static const' or move instance tokens into a 'ThemeExtension'.",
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
              "Theme namespace '$className' must not declare public constructors.",
              "Remove the constructor; 'abstract final class $className' cannot be instantiated.",
            ],
          );
        }
      } else if (member is MethodDeclaration && !member.isStatic) {
        rule.reportAtToken(
          member.name,
          arguments: [
            "Method '${member.name.lexeme}' in theme namespace '$className' must be 'static'.",
            "Mark '${member.name.lexeme}' as 'static'.",
          ],
        );
      }
    }
  }
}
