import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that UI code in `pages/` and `widgets/` never force-unwraps (`!`)
/// `.currentState` (e.g. `_formKey.currentState!`) or nullable properties /
/// getters on a `*ViewModel` / `*Coordinator` (e.g. `viewModel.order!`).
///
/// Use local null guards (`final formState = _formKey.currentState;`) or
/// pattern matching (`if (viewModel.order case final order?)`) instead.
class AvoidUnsafeNullAssertionInUi extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_unsafe_null_assertion_in_ui',
    "Avoid force-unwrapping '{0}' with '!'.",
    correctionMessage:
        "Use a local null guard or pattern matching (e.g. 'if ({0} case final value?)') instead of '!'.",
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidUnsafeNullAssertionInUi()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows using the '!' null-assertion operator on '.currentState' "
            "or '*ViewModel' properties inside 'pages/' and 'widgets/'.",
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
    registry.addPostfixExpression(this, visitor);
  }

  static bool _isViewModelType(DartType? type) {
    if (type is! InterfaceType) return false;
    final name = type.element.name;
    return name != null && isViewModelClassName(name);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidUnsafeNullAssertionInUi rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitPostfixExpression(PostfixExpression node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath) || !isUiLayerFile(unitPath)) return;

    if (node.operator.type != TokenType.BANG) return;

    final operand = node.operand;
    if (_isCurrentStateAccess(operand) || _isViewModelMemberAccess(operand)) {
      rule.reportAtNode(node, arguments: [operand.toSource()]);
    }
  }

  bool _isCurrentStateAccess(Expression operand) {
    if (operand is PrefixedIdentifier) {
      return operand.identifier.name == 'currentState';
    }
    if (operand is PropertyAccess) {
      return operand.propertyName.name == 'currentState';
    }
    return false;
  }

  bool _isViewModelMemberAccess(Expression operand) {
    if (operand is PrefixedIdentifier) {
      return AvoidUnsafeNullAssertionInUi._isViewModelType(
        operand.prefix.staticType,
      );
    }
    if (operand is PropertyAccess) {
      return AvoidUnsafeNullAssertionInUi._isViewModelType(
        operand.realTarget.staticType,
      );
    }
    return false;
  }
}
