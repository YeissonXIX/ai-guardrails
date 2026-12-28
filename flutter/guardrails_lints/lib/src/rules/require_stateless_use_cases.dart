import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces structural rules for Use Case classes inside `use_cases/`:
///
/// 1. All fields must be `final` or `const` (use cases must be stateless).
/// 2. Must expose at most one public execution method (e.g., `run(...)` or
///    `execute(...)`).
/// 3. Must orchestrate more than 3 repository calls (4+); workflows with 3 or
///    fewer repository calls should be invoked directly from the ViewModel.
class RequireStatelessUseCases extends AnalysisRule {
  static const LintCode code = LintCode(
    'require_stateless_use_cases',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  static const int minRepositoryCallsExclusive = 3;

  static const Set<String> _ignoredObjectMethods = {
    'toString',
    'noSuchMethod',
  };

  RequireStatelessUseCases()
    : super(
        name: code.lowerCaseName,
        description:
            "Enforces that use cases inside 'use_cases/' are stateless, expose "
            "a single public execution method, and orchestrate more than 3 "
            "repository calls.",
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

  static bool _isRepositoryType(DartType? type) {
    if (type is! InterfaceType) return false;
    final element = type.element;
    if (element is! ClassElement || element is EnumElement) return false;

    final name = element.name;
    if (name == null) return false;
    return isRepositoryLibraryUri(element.library.uri) ||
        name.endsWith('Repository');
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final RequireStatelessUseCases rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (!isUseCaseFile(unitPath)) return;

    final className = node.namePart.typeName.lexeme;
    final members = switch (node.body) {
      BlockClassBody(:final members) => members,
      _ => const <ClassMember>[],
    };

    final publicMethods = <MethodDeclaration>[];
    final privateMethods = <MethodDeclaration>[];

    for (final member in members) {
      if (member is FieldDeclaration) {
        if (!member.fields.isFinal && !member.fields.isConst) {
          for (final variable in member.fields.variables) {
            rule.reportAtToken(
              variable.name,
              arguments: [
                "Field '${variable.name.lexeme}' in use case '$className' must be 'final'; use cases must be stateless.",
                "Remove mutable execution state or pass '${variable.name.lexeme}' as a method parameter.",
              ],
            );
          }
        }
      } else if (member is MethodDeclaration) {
        if (member.isGetter || member.isSetter || member.isOperator) continue;
        final methodName = member.name.lexeme;
        if (RequireStatelessUseCases._ignoredObjectMethods.contains(
          methodName,
        )) {
          continue;
        }
        if (methodName.startsWith('_')) {
          privateMethods.add(member);
        } else {
          publicMethods.add(member);
        }
      }
    }

    // 2. Expose at most one public execution method.
    if (publicMethods.length > 1) {
      for (final extraMethod in publicMethods.skip(1)) {
        rule.reportAtToken(
          extraMethod.name,
          arguments: [
            "Use case '$className' must expose only one public execution method (found extra '${extraMethod.name.lexeme}').",
            "Split '${extraMethod.name.lexeme}' into its own use case or make it a private helper.",
          ],
        );
      }
    }

    // 3. Require more than 3 repository calls across the execution flow.
    if (publicMethods.isNotEmpty) {
      final entryMethod = publicMethods.first;
      if (entryMethod.body is EmptyFunctionBody) return;

      final counter = _RepositoryCallCounter();
      entryMethod.body.accept(counter);
      for (final helper in privateMethods) {
        helper.body.accept(counter);
      }

      if (counter.count <= RequireStatelessUseCases.minRepositoryCallsExclusive) {
        rule.reportAtToken(
          entryMethod.name,
          arguments: [
            "Use case '$className' makes only ${counter.count} repository call(s); only create a use case when orchestrating more than 3 repository calls.",
            "Call the repository directly from the ViewModel instead of wrapping ${counter.count} call(s) in a use case.",
          ],
        );
      }
    }
  }
}

class _RepositoryCallCounter extends RecursiveAstVisitor<void> {
  int count = 0;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final targetType = node.realTarget?.staticType;
    if (RequireStatelessUseCases._isRepositoryType(targetType)) {
      count++;
    }
    super.visitMethodInvocation(node);
  }
}
