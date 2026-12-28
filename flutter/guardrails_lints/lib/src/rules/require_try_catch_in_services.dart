import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces error-handling boundaries across data and domain layers:
///
/// - In `services/`: public methods must wrap execution in a `try/catch` block
///   and must not let exceptions escape via `throw`, `rethrow`, or unguarded
///   `await` expressions.
/// - In `repositories/` and `use_cases/`: public methods must not use `throw`
///   or `rethrow` for control flow (a `try/catch` wrapper is not required
///   because services already return `Result`).
class RequireTryCatchInServices extends AnalysisRule {
  static const LintCode code = LintCode(
    'require_try_catch_in_services',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  static const Set<String> _ignoredObjectMethods = {
    'toString',
    'noSuchMethod',
  };

  RequireTryCatchInServices()
    : super(
        name: code.lowerCaseName,
        description:
            "Enforces that public methods in 'services' wrap execution in "
            "'try/catch' and that 'services', 'repositories', and 'use_cases' "
            "do not use 'throw' or 'rethrow' for control flow.",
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
    registry.addMethodDeclaration(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final RequireTryCatchInServices rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    final inService = isServiceFile(unitPath);
    final inRepoOrUseCase = isRepositoryOrUseCaseFile(unitPath);
    if (!inService && !inRepoOrUseCase) return;

    if (node.isGetter || node.isSetter || node.isOperator) return;

    final methodName = node.name.lexeme;
    if (methodName.startsWith('_')) return;
    if (RequireTryCatchInServices._ignoredObjectMethods.contains(methodName)) {
      return;
    }

    final body = node.body;
    if (body is EmptyFunctionBody || body is NativeFunctionBody) return;

    if (inService) {
      if (body is! BlockFunctionBody) {
        rule.reportAtToken(
          node.name,
          arguments: [
            "Public method '$methodName' in a service must wrap its body in a 'try/catch' block so it always returns a 'Result'.",
            "Use a block body with 'try { ... } on Exception catch (e) { return Result.error(e); }'.",
          ],
        );
        return;
      }

      final hasTryCatch = body.block.statements.any(
        (statement) =>
            statement is TryStatement && statement.catchClauses.isNotEmpty,
      );

      if (!hasTryCatch) {
        rule.reportAtToken(
          node.name,
          arguments: [
            "Public method '$methodName' in a service must wrap its body in a 'try/catch' block so it always returns a 'Result'.",
            "Wrap the implementation in 'try { ... } on Exception catch (e) { return Result.error(e); }'.",
          ],
        );
        return;
      }

      final escapeChecker = _EscapingErrorVisitor(
        rule,
        methodName,
        checkUnguardedAwait: true,
      );
      body.block.accept(escapeChecker);
      return;
    }

    // In repositories and use_cases, only disallow throw/rethrow for control flow.
    final escapeChecker = _EscapingErrorVisitor(
      rule,
      methodName,
      checkUnguardedAwait: false,
    );
    body.accept(escapeChecker);
  }
}

class _EscapingErrorVisitor extends RecursiveAstVisitor<void> {
  final RequireTryCatchInServices rule;
  final String methodName;
  final bool checkUnguardedAwait;
  int _tryBodyDepth = 0;

  _EscapingErrorVisitor(
    this.rule,
    this.methodName, {
    required this.checkUnguardedAwait,
  });

  @override
  void visitFunctionExpression(FunctionExpression node) {
    // Do not inspect nested closures as part of the outer method's control flow.
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    // Do not inspect nested local functions.
  }

  @override
  void visitTryStatement(TryStatement node) {
    if (node.catchClauses.isNotEmpty) {
      _tryBodyDepth++;
      node.body.accept(this);
      _tryBodyDepth--;
    } else {
      node.body.accept(this);
    }

    for (final catchClause in node.catchClauses) {
      catchClause.accept(this);
    }
    node.finallyBlock?.accept(this);
  }

  @override
  void visitRethrowExpression(RethrowExpression node) {
    rule.reportAtNode(
      node,
      arguments: [
        "Do not use 'rethrow' in method '$methodName'; return 'Result.error(...)' instead.",
        "Return 'Result.error(...)' instead of rethrowing the exception.",
      ],
    );
  }

  @override
  void visitThrowExpression(ThrowExpression node) {
    if (_tryBodyDepth == 0) {
      rule.reportAtNode(
        node,
        arguments: [
          "Do not throw uncaught exceptions from method '$methodName'; return 'Result.error(...)' instead.",
          "Return 'Result.error(...)' instead of throwing outside a 'try/catch' block.",
        ],
      );
    }
    super.visitThrowExpression(node);
  }

  @override
  void visitAwaitExpression(AwaitExpression node) {
    if (checkUnguardedAwait && _tryBodyDepth == 0) {
      rule.reportAtNode(
        node,
        arguments: [
          "Unguarded 'await' outside 'try/catch' in service method '$methodName'.",
          "Move this 'await' expression inside a 'try/catch' block so errors are converted to 'Result.error(...)'.",
        ],
      );
    }
    super.visitAwaitExpression(node);
  }
}
