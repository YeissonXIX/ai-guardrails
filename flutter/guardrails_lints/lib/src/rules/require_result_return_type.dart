import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that public methods inside `services`, `repositories`, and
/// `use_cases` folders return `Result<T>` (directly or wrapped in `Future`,
/// `FutureOr`, or `Stream`).
///
/// Zero-argument instance cleanup methods named `dispose` returning `void`,
/// `Future<void>`, or `FutureOr<void>` are exempted inside `repositories`
/// (both `domain/repositories/` and `data/repositories/`).
class RequireResultReturnType extends AnalysisRule {
  static const LintCode code = LintCode(
    'require_result_return_type',
    "Methods in 'services', 'repositories', and 'use_cases' must return a 'Result'.",
    correctionMessage:
        "Change the return type to 'Result<T>' (or 'Future<Result<T>>' / 'Stream<Result<T>>').",
    severity: DiagnosticSeverity.WARNING,
  );

  static const Set<String> _ignoredObjectMethods = {'toString', 'noSuchMethod'};

  RequireResultReturnType()
    : super(
        name: code.lowerCaseName,
        description:
            "Enforces that public methods in 'services', 'repositories', and "
            "'use_cases' return the 'Result' class.",
      );

  @override
  DiagnosticCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    if (!context.isInLibDir || context.isInTestDirectory) return;

    final visitor = _Visitor(this, context);
    registry.addMethodDeclaration(this, visitor);
  }

  static bool _isValidResultReturnType(DartType type) {
    if (type is! InterfaceType) return false;
    if (type.nullabilitySuffix != NullabilitySuffix.none) return false;

    if (_isResultType(type)) return true;

    final isAsyncWrapper =
        type.isDartAsyncFuture || type.isDartAsyncFutureOr || type.isDartAsyncStream;

    if (isAsyncWrapper && type.typeArguments.length == 1) {
      return _isResultType(type.typeArguments.first);
    }

    return false;
  }

  static bool _isResultType(DartType type) {
    if (type is! InterfaceType) return false;
    if (type.nullabilitySuffix != NullabilitySuffix.none) return false;
    if (type.element.name != 'Result') return false;

    final uriSegments = type.element.library.uri.pathSegments;
    return uriSegments.isNotEmpty && uriSegments.last == 'result.dart';
  }

  static bool _isVoidOrFutureVoid(DartType type) {
    if (type is VoidType) return true;
    if (type is InterfaceType &&
        type.nullabilitySuffix == NullabilitySuffix.none &&
        (type.isDartAsyncFuture || type.isDartAsyncFutureOr) &&
        type.typeArguments.length == 1 &&
        type.typeArguments.first is VoidType) {
      return true;
    }
    return false;
  }

  static bool _isRepositoryDisposeMethod(
    MethodDeclaration node,
    String unitPath,
    DartType returnType,
  ) {
    if (node.name.lexeme != 'dispose') return false;
    if (node.isStatic) return false;
    if (node.parameters?.parameters.isNotEmpty ?? false) return false;
    if (!isDomainRepositoryFile(unitPath) && !isDataRepositoryFile(unitPath)) {
      return false;
    }
    return _isVoidOrFutureVoid(returnType);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final RequireResultReturnType rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final unitPath = context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (!isTargetLayerFile(unitPath)) return;

    if (node.isGetter || node.isSetter || node.isOperator) return;

    final methodName = node.name.lexeme;
    if (methodName.startsWith('_')) return;
    if (RequireResultReturnType._ignoredObjectMethods.contains(methodName)) {
      return;
    }

    final returnType = node.declaredFragment?.element.returnType;
    if (returnType == null || returnType is InvalidType) return;

    if (RequireResultReturnType._isRepositoryDisposeMethod(node, unitPath, returnType)) {
      return;
    }

    if (RequireResultReturnType._isValidResultReturnType(returnType)) return;

    final returnTypeNode = node.returnType;
    if (returnTypeNode != null) {
      rule.reportAtNode(returnTypeNode);
    } else {
      rule.reportAtToken(node.name);
    }
  }
}
