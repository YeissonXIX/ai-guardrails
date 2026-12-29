import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that asynchronous actions on `*ViewModel` / `*Coordinator` classes
/// are exposed via `Command0` / `Command1` (from `utils/command.dart`) rather
/// than public `Future`-returning methods or fire-and-forget `Future` calls.
class RequireCommandInViewModel extends AnalysisRule {
  static const LintCode code = LintCode(
    'require_command_in_viewmodel',
    '{0}',
    correctionMessage:
        "Expose this async action as a 'Command0<T>' or 'Command1<T, A>' field "
        "(from 'utils/command.dart') backed by a private 'Future<Result<T>>' "
        "method (use a Dart record for 2+ parameters), and call 'dispose()' on "
        "the command in 'dispose()'.",
    severity: DiagnosticSeverity.WARNING,
  );

  static const Set<String> _commandTypeNames = {'Command', 'Command0', 'Command1'};

  static const Set<String> _cleanupMethodNames = {'cancel', 'close'};

  RequireCommandInViewModel()
    : super(
        name: code.lowerCaseName,
        description:
            "Enforces exposing asynchronous '*ViewModel' actions via "
            "'Command0' / 'Command1' instead of public 'Future' methods or "
            "fire-and-forget async calls.",
      );

  @override
  DiagnosticCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    if (!context.isInLibDir || context.isInTestDirectory) return;

    final visitor = _Visitor(this, context);
    registry.addClassDeclaration(this, visitor);
  }

  static bool _isFutureLikeType(DartType? type) {
    if (type == null) return false;
    return type.isDartAsyncFuture || type.isDartAsyncFutureOr;
  }

  static bool _isCommandType(DartType? type) {
    if (type is! InterfaceType) return false;
    final name = type.element.name;
    if (name != null && _commandTypeNames.contains(name)) return true;
    for (final supertype in type.element.allSupertypes) {
      if (_commandTypeNames.contains(supertype.element.name)) {
        return true;
      }
    }
    return false;
  }

  static bool _hasOverrideAnnotation(AnnotatedNode node) {
    return node.metadata.any((annotation) => annotation.name.name == 'override');
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final RequireCommandInViewModel rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final unitPath = context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath)) return;
    if (node.abstractKeyword != null) return;

    final className = node.namePart.typeName.lexeme;
    if (!isViewModelClassName(className)) return;

    final members = switch (node.body) {
      BlockClassBody(:final members) => members,
      _ => const <ClassMember>[],
    };

    var hasCommandMember = false;
    for (final member in members) {
      if (member is FieldDeclaration && !member.isStatic) {
        for (final variable in member.fields.variables) {
          final type = variable.declaredFragment?.element.type;
          if (RequireCommandInViewModel._isCommandType(type)) {
            hasCommandMember = true;
          } else if (!variable.name.lexeme.startsWith('_') &&
              type is FunctionType &&
              RequireCommandInViewModel._isFutureLikeType(type.returnType)) {
            rule.reportAtToken(
              variable.name,
              arguments: [
                "Public async callback field '${variable.name.lexeme}' in '$className' must be exposed via a 'Command0' or 'Command1' instead.",
              ],
            );
          }
        }
      } else if (member is MethodDeclaration && !member.isStatic && member.isGetter) {
        final returnType = member.declaredFragment?.element.returnType;
        if (RequireCommandInViewModel._isCommandType(returnType)) {
          hasCommandMember = true;
        }
      }
    }

    final privateAsyncMethods = <MethodDeclaration>[];
    var reportedIssue = false;

    for (final member in members) {
      if (member is ConstructorDeclaration) {
        final constructorName = member.name?.lexeme;
        final label = constructorName == null ? className : '$className.$constructorName';
        final fireAndForgetVisitor = _FireAndForgetFutureVisitor(rule, className, label);
        member.body.accept(fireAndForgetVisitor);
        if (fireAndForgetVisitor.reportedCount > 0) {
          reportedIssue = true;
        }
        continue;
      }

      if (member is! MethodDeclaration || member.isStatic) continue;

      final methodName = member.name.lexeme;
      if (methodName == 'dispose' || RequireCommandInViewModel._hasOverrideAnnotation(member)) {
        continue;
      }

      final returnType = member.declaredFragment?.element.returnType;
      final isAsyncMethod =
          member.body.isAsynchronous || RequireCommandInViewModel._isFutureLikeType(returnType);

      if (methodName.startsWith('_')) {
        if (isAsyncMethod) {
          privateAsyncMethods.add(member);
        }
        continue;
      }

      if (member.isGetter) {
        final returnsAsyncCallback =
            returnType is FunctionType &&
            RequireCommandInViewModel._isFutureLikeType(returnType.returnType);
        if (isAsyncMethod || returnsAsyncCallback) {
          rule.reportAtToken(
            member.name,
            arguments: [
              "Public async getter '$methodName' in '$className' must be exposed via a 'Command0' or 'Command1' instead.",
            ],
          );
          reportedIssue = true;
        }
        continue;
      }

      if (member.isSetter) continue;

      if (isAsyncMethod) {
        rule.reportAtToken(
          member.name,
          arguments: [
            "Public async method '$methodName' in '$className' must be exposed via a 'Command0' or 'Command1' instead.",
          ],
        );
        reportedIssue = true;
        continue;
      }

      // Catch fire-and-forget async calls hidden inside public synchronous methods.
      final fireAndForgetVisitor = _FireAndForgetFutureVisitor(rule, className, '$methodName()');
      member.body.accept(fireAndForgetVisitor);
      if (fireAndForgetVisitor.reportedCount > 0) {
        reportedIssue = true;
      }
    }

    if (!hasCommandMember && !reportedIssue && privateAsyncMethods.isNotEmpty) {
      for (final method in privateAsyncMethods) {
        rule.reportAtToken(
          method.name,
          arguments: [
            "Private async method '${method.name.lexeme}' in '$className' is not exposed through a 'Command0' or 'Command1' field.",
          ],
        );
      }
    }
  }
}

class _FireAndForgetFutureVisitor extends RecursiveAstVisitor<void> {
  final RequireCommandInViewModel rule;
  final String className;
  final String memberLabel;
  int reportedCount = 0;

  _FireAndForgetFutureVisitor(this.rule, this.className, this.memberLabel);

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final methodName = node.methodName.name;

    // Allow `command.execute()` and cleanup methods `.cancel()`/`.close()`.
    if (methodName == 'execute' &&
        RequireCommandInViewModel._isCommandType(node.realTarget?.staticType)) {
      return;
    }
    if (RequireCommandInViewModel._cleanupMethodNames.contains(methodName)) {
      return;
    }

    // Visit inside `unawaited(...)` so the inner async call is flagged.
    if (methodName == 'unawaited' && node.target == null) {
      super.visitMethodInvocation(node);
      return;
    }

    if (RequireCommandInViewModel._isFutureLikeType(node.staticType)) {
      reportedCount++;
      rule.reportAtNode(
        node,
        arguments: [
          "Do not invoke async operation '$methodName()' directly from '$memberLabel' in '$className'; expose it via a 'Command0' or 'Command1' instead.",
        ],
      );
      return;
    }

    super.visitMethodInvocation(node);
  }

  @override
  void visitFunctionExpressionInvocation(FunctionExpressionInvocation node) {
    if (RequireCommandInViewModel._isFutureLikeType(node.staticType)) {
      reportedCount++;
      rule.reportAtNode(
        node,
        arguments: [
          "Do not invoke an async function directly from '$memberLabel' in '$className'; expose it via a 'Command0' or 'Command1' instead.",
        ],
      );
      return;
    }

    super.visitFunctionExpressionInvocation(node);
  }
}
