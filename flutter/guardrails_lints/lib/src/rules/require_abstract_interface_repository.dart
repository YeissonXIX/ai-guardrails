import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that declarations inside `domain/repositories/` are pure
/// `abstract interface class *Repository` contracts with no concrete
/// implementations or instance fields.
class RequireAbstractInterfaceRepository extends AnalysisRule {
  static const LintCode code = LintCode(
    'require_abstract_interface_repository',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  RequireAbstractInterfaceRepository()
    : super(
        name: code.lowerCaseName,
        description:
            "Enforces that files inside 'domain/repositories/' declare only "
            "'abstract interface class *Repository' contracts.",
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
  final RequireAbstractInterfaceRepository rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (!isDomainRepositoryFile(unitPath)) return;

    final nameToken = node.namePart.typeName;
    final className = nameToken.lexeme;

    if (!className.endsWith('Repository')) {
      rule.reportAtToken(
        nameToken,
        arguments: [
          "Contract '$className' inside 'domain/repositories/' must end with 'Repository'.",
          "Rename '$className' to end with 'Repository' (e.g., '${className}Repository').",
        ],
      );
    }

    if (node.abstractKeyword == null || node.interfaceKeyword == null) {
      rule.reportAtToken(
        nameToken,
        arguments: [
          "Repository contract '$className' in 'domain/repositories/' must be declared as 'abstract interface class'.",
          "Change the declaration to 'abstract interface class $className'.",
        ],
      );
    }

    final members = switch (node.body) {
      BlockClassBody(:final members) => members,
      _ => const <ClassMember>[],
    };

    for (final member in members) {
      if (member is FieldDeclaration && !member.isStatic) {
        rule.reportAtNode(
          member.fields,
          arguments: [
            "Repository interface '$className' must not declare instance fields.",
            "Move concrete state or dependencies to the implementation in 'data/repositories/'.",
          ],
        );
      } else if (member is MethodDeclaration &&
          member.body is! EmptyFunctionBody) {
        rule.reportAtToken(
          member.name,
          arguments: [
            "Method '${member.name.lexeme}' in repository interface '$className' must be abstract.",
            "Remove the method body and implement it in 'data/repositories/'.",
          ],
        );
      }
    }
  }
}
