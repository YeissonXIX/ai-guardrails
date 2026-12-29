import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that presentation folders (`pages/`, `screens/`, `widgets/`,
/// `helpers/`, `viewmodels/`, `view_models/`) are always nested under a `ui/`
/// directory (e.g. `lib/ui/pages/`, `lib/ui/widgets/`, `lib/ui/helpers/`, or
/// `lib/modules/<module>/ui/pages/`).
class RequireUiLayerFolder extends AnalysisRule {
  static const LintCode code = LintCode(
    'require_ui_layer_folder',
    "UI directory '{0}/' must be nested under 'ui/'.",
    correctionMessage: "Move this file under '{1}' (e.g. 'lib/{1}' or 'lib/modules/<module>/{1}') instead of placing '{0}/' outside 'ui/'.",
    severity: DiagnosticSeverity.WARNING,
  );

  RequireUiLayerFolder()
    : super(
        name: code.lowerCaseName,
        description:
            "Requires presentation directories ('pages/', 'screens/', "
            "'widgets/', 'helpers/', 'viewmodels/') under 'lib/' to be nested "
            "inside a 'ui/' directory.",
      );

  @override
  DiagnosticCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    if (!context.isInLibDir || context.isInTestDirectory) return;

    final visitor = _Visitor(this, context);
    registry.addCompilationUnit(this, visitor);
  }

  static String _suggestedFolderFor(String misplacedSegment) {
    return switch (misplacedSegment) {
      'widgets' => 'ui/widgets/',
      'helpers' => 'ui/helpers/',
      _ => 'ui/pages/',
    };
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final RequireUiLayerFolder rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final unitPath = context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath)) return;

    final misplacedSegment = findMisplacedUiSubfolder(unitPath);
    if (misplacedSegment == null) return;

    final suggestedFolder = RequireUiLayerFolder._suggestedFolderFor(misplacedSegment);
    rule.reportAtToken(node.beginToken, arguments: [misplacedSegment, suggestedFolder]);
  }
}
