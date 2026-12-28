import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that classes inside `domain/rules/` are pure, synchronous,
/// immutable business rules operating only on domain models:
///
/// 1. Class name must end with `Rules`.
/// 2. All fields must be `final` or `const` (no mutable state).
/// 3. Must not depend on `*Repository` or `*Service` types.
/// 4. Methods must be synchronous (no `async` / `Future` / `Stream`).
/// 5. Methods must not use `throw` or `rethrow`.
class RequirePureDomainRules extends AnalysisRule {
  static const LintCode code = LintCode(
    'require_pure_domain_rules',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  RequirePureDomainRules()
    : super(
        name: code.lowerCaseName,
        description:
            "Enforces that classes inside 'domain/rules/' are pure, "
            "synchronous, immutable rules operating only on domain models.",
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

  static String? _findForbiddenDependencyName(DartType? type) {
    if (type == null || type is InvalidType) return null;

    if (type is InterfaceType) {
      final element = type.element;
      if (element is ClassElement && element is! EnumElement) {
        final name = element.name;
        final uri = element.library.uri;
        if (name != null &&
            (isRepositoryLibraryUri(uri) ||
                isServiceLibraryUri(uri) ||
                name.endsWith('Repository') ||
                name.endsWith('Service'))) {
          return name;
        }
      }

      for (final typeArg in type.typeArguments) {
        final nested = _findForbiddenDependencyName(typeArg);
        if (nested != null) return nested;
      }
    }

    return null;
  }

  static bool _isAsyncReturnType(DartType? type) {
    if (type is! InterfaceType) return false;
    return type.isDartAsyncFuture ||
        type.isDartAsyncFutureOr ||
        type.isDartAsyncStream;
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final RequirePureDomainRules rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (!isDomainRuleFile(unitPath)) return;

    final nameToken = node.namePart.typeName;
    final className = nameToken.lexeme;

    // 1. Class name must end with 'Rules'.
    if (!className.endsWith('Rules')) {
      rule.reportAtToken(
        nameToken,
        arguments: [
          "Class '$className' inside 'domain/rules/' must end with 'Rules'.",
          "Rename '$className' to end with 'Rules' (e.g., '${className}Rules').",
        ],
      );
    }

    final members = switch (node.body) {
      BlockClassBody(:final members) => members,
      _ => const <ClassMember>[],
    };

    for (final member in members) {
      if (member is FieldDeclaration) {
        _checkField(member, className);
      } else if (member is ConstructorDeclaration) {
        _checkConstructor(member, className);
      } else if (member is MethodDeclaration) {
        _checkMethod(member, className);
      }
    }
  }

  void _checkField(FieldDeclaration field, String className) {
    // 2. All fields must be final or const.
    if (!field.fields.isFinal && !field.fields.isConst) {
      for (final variable in field.fields.variables) {
        rule.reportAtToken(
          variable.name,
          arguments: [
            "Field '${variable.name.lexeme}' in '$className' must be 'final' or 'const'; domain rules must be immutable.",
            "Mark '${variable.name.lexeme}' as 'final'.",
          ],
        );
      }
    }

    // 3. Must not hold repository or service dependencies.
    for (final variable in field.fields.variables) {
      final type = variable.declaredFragment?.element.type;
      final forbidden = RequirePureDomainRules._findForbiddenDependencyName(
        type,
      );
      if (forbidden != null) {
        rule.reportAtNode(
          field.fields,
          arguments: [
            "Domain rule '$className' must not depend on '$forbidden'.",
            "Pass domain models into '$className' and keep async/repository orchestration in 'domain/use_cases/' or a ViewModel.",
          ],
        );
        return;
      }
    }
  }

  void _checkConstructor(ConstructorDeclaration ctor, String className) {
    for (final parameter in ctor.parameters.parameters) {
      if (parameter is FieldFormalParameter) continue;

      final type = parameter.declaredFragment?.element.type;
      final forbidden = RequirePureDomainRules._findForbiddenDependencyName(
        type,
      );
      if (forbidden != null) {
        rule.reportAtNode(
          parameter,
          arguments: [
            "Domain rule '$className' must not depend on '$forbidden'.",
            "Inject only domain models into '$className'.",
          ],
        );
      }
    }
  }

  void _checkMethod(MethodDeclaration method, String className) {
    final methodName = method.name.lexeme;

    // 4. Must be synchronous (no async / Future / Stream).
    final returnType = method.declaredFragment?.element.returnType;
    if (method.body.isAsynchronous ||
        RequirePureDomainRules._isAsyncReturnType(returnType)) {
      rule.reportAtToken(
        method.name,
        arguments: [
          "Method '$methodName' in domain rule '$className' must be synchronous and pure.",
          "Remove async/Future/Stream; move asynchronous orchestration to 'domain/use_cases/' or a ViewModel.",
        ],
      );
    }

    // Also check parameters for repository/service dependencies.
    final parameters = method.parameters?.parameters;
    if (parameters != null) {
      for (final parameter in parameters) {
        final type = parameter.declaredFragment?.element.type;
        final forbidden = RequirePureDomainRules._findForbiddenDependencyName(
          type,
        );
        if (forbidden != null) {
          rule.reportAtNode(
            parameter,
            arguments: [
              "Method '$methodName' in domain rule '$className' must not accept '$forbidden'.",
              "Pass domain models instead of repositories or services.",
            ],
          );
        }
      }
    }

    // 5. Must not throw or rethrow.
    method.body.accept(_ThrowChecker(rule, className, methodName));
  }
}

class _ThrowChecker extends RecursiveAstVisitor<void> {
  final RequirePureDomainRules rule;
  final String className;
  final String methodName;

  _ThrowChecker(this.rule, this.className, this.methodName);

  @override
  void visitThrowExpression(ThrowExpression node) {
    rule.reportAtNode(
      node,
      arguments: [
        "Domain rule '$className.$methodName' must not throw exceptions.",
        "Return an explicit value (e.g., 'bool', calculated value, or 'Result') instead.",
      ],
    );
    super.visitThrowExpression(node);
  }

  @override
  void visitRethrowExpression(RethrowExpression node) {
    rule.reportAtNode(
      node,
      arguments: [
        "Domain rule '$className.$methodName' must not use 'rethrow'.",
        "Return an explicit value instead of rethrowing.",
      ],
    );
  }
}
