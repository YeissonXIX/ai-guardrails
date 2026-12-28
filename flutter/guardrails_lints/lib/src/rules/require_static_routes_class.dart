import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that `*Routes` classes inside `router/` are non-instantiable
/// `abstract final class` namespaces with static-only members (`static const`
/// fields and `static` methods) declared in their own dedicated file (separate
/// from `AppRouter` or other classes).
class RequireStaticRoutesClass extends AnalysisRule {
  static const LintCode code = LintCode(
    'require_static_routes_class',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  RequireStaticRoutesClass()
    : super(
        name: code.lowerCaseName,
        description:
            "Enforces that '*Routes' classes inside 'router/' are 'abstract "
            "final class' declarations with static members only, in their own "
            "dedicated file.",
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
  final RequireStaticRoutesClass rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath) || !isRouterFile(unitPath)) return;

    final nameToken = node.namePart.typeName;
    final className = nameToken.lexeme;
    if (!className.endsWith('Routes')) return;

    final parentUnit = node.parent;
    if (parentUnit is CompilationUnit) {
      final classCount = parentUnit.declarations
          .whereType<ClassDeclaration>()
          .length;
      if (classCount > 1) {
        rule.reportAtToken(
          nameToken,
          arguments: [
            "Route constants class '$className' must be declared in its own dedicated file.",
            "Move '$className' into a separate file (e.g. 'app_routes.dart') instead of sharing a file with other classes.",
          ],
        );
      }
    }

    if (node.abstractKeyword == null || node.finalKeyword == null) {
      rule.reportAtToken(
        nameToken,
        arguments: [
          "Route constants class '$className' must be declared as 'abstract final class'.",
          "Change the declaration to 'abstract final class $className' so it cannot be instantiated or subclassed.",
        ],
      );
    }

    final members = switch (node.body) {
      BlockClassBody(:final members) => members,
      _ => const <ClassMember>[],
    };

    for (final member in members) {
      if (member is FieldDeclaration) {
        if (!member.isStatic) {
          for (final variable in member.fields.variables) {
            rule.reportAtToken(
              variable.name,
              arguments: [
                "Route constants class '$className' must not declare instance field '${variable.name.lexeme}'.",
                "Declare '${variable.name.lexeme}' as 'static const'.",
              ],
            );
          }
        } else if (!member.fields.isConst) {
          for (final variable in member.fields.variables) {
            rule.reportAtToken(
              variable.name,
              arguments: [
                "Static field '${variable.name.lexeme}' in '$className' must be 'const'.",
                "Mark '${variable.name.lexeme}' as 'static const'.",
              ],
            );
          }
        }
      } else if (member is ConstructorDeclaration) {
        final constructorName = member.name?.lexeme;
        final isPrivate =
            constructorName != null && constructorName.startsWith('_');
        if (!isPrivate) {
          rule.reportAtNode(
            member,
            arguments: [
              "Route constants class '$className' must not declare public constructors.",
              "Remove the constructor; 'abstract final class $className' cannot be instantiated.",
            ],
          );
        }
      } else if (member is MethodDeclaration && !member.isStatic) {
        rule.reportAtToken(
          member.name,
          arguments: [
            "Method '${member.name.lexeme}' in route constants class '$className' must be 'static'.",
            "Mark '${member.name.lexeme}' as 'static'.",
          ],
        );
      }
    }
  }
}
