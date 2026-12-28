import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that UI files (`pages/` and `widgets/`) reference centralized asset
/// constants (e.g. `AppAssets.*`) instead of hardcoding `'assets/...'` paths.
///
/// Classes whose names end with `Assets` (e.g. `AppAssets`) are excluded so
/// centralized asset constant definitions remain allowed if placed under UI.
class AvoidHardcodedAssetPaths extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_hardcoded_asset_paths',
    "Avoid hardcoding asset path '{0}' in UI code.",
    correctionMessage:
        "Define asset paths as constants (e.g. in 'AppAssets') and reference the constant instead.",
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidHardcodedAssetPaths()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows hardcoded 'assets/...' string literals and "
            "interpolations inside 'pages/' and 'widgets/'.",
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
    registry.addSimpleStringLiteral(this, visitor);
    registry.addStringInterpolation(this, visitor);
  }

  static bool _isAssetPathPrefix(String value) {
    return value.startsWith('assets/') || value.startsWith('/assets/');
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidHardcodedAssetPaths rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  bool _shouldSkip(AstNode node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath) || !isUiLayerFile(unitPath)) return true;

    final enclosingClass = node.thisOrAncestorOfType<ClassDeclaration>();
    if (enclosingClass != null &&
        enclosingClass.namePart.typeName.lexeme.endsWith('Assets')) {
      return true;
    }

    return false;
  }

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) {
    if (_shouldSkip(node)) return;
    if (node.parent is NamespaceDirective) return;

    if (AvoidHardcodedAssetPaths._isAssetPathPrefix(node.value)) {
      rule.reportAtNode(node, arguments: [node.toSource()]);
    }
  }

  @override
  void visitStringInterpolation(StringInterpolation node) {
    if (_shouldSkip(node)) return;

    final firstElement = node.elements.firstOrNull;
    if (firstElement is InterpolationString &&
        AvoidHardcodedAssetPaths._isAssetPathPrefix(firstElement.value)) {
      rule.reportAtNode(node, arguments: [node.toSource()]);
    }
  }
}
