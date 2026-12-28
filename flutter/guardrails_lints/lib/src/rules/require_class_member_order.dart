import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces strict class member ordering across `lib/`:
///
/// 1. Variables / Fields
/// 2. Constructors
/// 3. Methods (including getters, setters, operators)
class RequireClassMemberOrder extends AnalysisRule {
  static const LintCode code = LintCode(
    'require_class_member_order',
    '{0}',
    correctionMessage:
        'Declare class members in strict order: fields first, then constructors, then methods.',
    severity: DiagnosticSeverity.WARNING,
  );

  RequireClassMemberOrder()
    : super(
        name: code.lowerCaseName,
        description:
            'Enforces class member ordering: fields -> constructors -> methods.',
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
  final RequireClassMemberOrder rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath)) return;

    final members = switch (node.body) {
      BlockClassBody(:final members) => members,
      _ => const <ClassMember>[],
    };

    var maxCategory = 0;

    for (final member in members) {
      if (member is FieldDeclaration) {
        if (maxCategory > 0) {
          rule.reportAtNode(
            member.fields,
            arguments: [
              'Fields must be declared before constructors and methods.',
            ],
          );
        }
      } else if (member is ConstructorDeclaration) {
        if (maxCategory > 1) {
          rule.reportAtSourceRange(
            member.errorRange,
            arguments: [
              'Constructors must be declared after fields and before methods.',
            ],
          );
        } else {
          maxCategory = 1;
        }
      } else if (member is MethodDeclaration) {
        if (maxCategory < 2) {
          maxCategory = 2;
        }
      }
    }
  }
}
