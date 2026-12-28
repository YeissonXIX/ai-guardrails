import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that domain models inside `domain/models/` (or `entities/` /
/// non-data `models/`) remain pure and immutable:
///
/// 1. All fields must be `final` or `const`.
/// 2. Generative constructors must be `const`.
/// 3. Must not declare `fromJson` constructors or `toJson` methods.
class RequirePureDomainModels extends AnalysisRule {
  static const LintCode code = LintCode(
    'require_pure_domain_models',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  RequirePureDomainModels()
    : super(
        name: code.lowerCaseName,
        description:
            "Enforces that domain models are immutable ('final' fields and "
            "'const' constructors) and free of 'fromJson'/'toJson' methods.",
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
  final RequirePureDomainModels rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (!isDomainModelFile(unitPath)) return;

    final className = node.namePart.typeName.lexeme;
    final members = switch (node.body) {
      BlockClassBody(:final members) => members,
      _ => const <ClassMember>[],
    };

    for (final member in members) {
      if (member is FieldDeclaration) {
        if (!member.fields.isFinal && !member.fields.isConst) {
          for (final variable in member.fields.variables) {
            rule.reportAtToken(
              variable.name,
              arguments: [
                "Field '${variable.name.lexeme}' in domain model '$className' must be 'final' or 'const'.",
                "Mark '${variable.name.lexeme}' as 'final' to keep domain models immutable.",
              ],
            );
          }
        }
      } else if (member is ConstructorDeclaration) {
        if (member.name?.lexeme == 'fromJson') {
          rule.reportAtSourceRange(
            member.errorRange,
            arguments: [
              "Domain model '$className' must not declare 'fromJson'.",
              "Move deserialization to a '*Response' class in 'data/services/models/' and map it in 'mappers/'.",
            ],
          );
          continue;
        }

        if (member.factoryKeyword == null && member.constKeyword == null) {
          rule.reportAtSourceRange(
            member.errorRange,
            arguments: [
              "Constructor of domain model '$className' must be 'const'.",
              "Add the 'const' keyword to keep '$className' immutable.",
            ],
          );
        }
      } else if (member is MethodDeclaration) {
        if (member.name.lexeme == 'toJson') {
          rule.reportAtToken(
            member.name,
            arguments: [
              "Domain model '$className' must not declare 'toJson'.",
              "Move outgoing serialization to a '*Request' class in 'data/services/models/' and map it in 'mappers/'.",
            ],
          );
        }
      }
    }
  }
}
