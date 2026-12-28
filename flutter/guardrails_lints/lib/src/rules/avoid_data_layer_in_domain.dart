import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that files inside `domain/` never import Flutter UI packages or
/// data/infrastructure layer files (`data/`, `services/`, `mappers/`,
/// `requests/`, `responses/`).
class AvoidDataLayerInDomain extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_data_layer_in_domain',
    "Files inside 'domain/' must not import '{0}'.",
    correctionMessage:
        "Remove this import; 'domain/' must stay independent of 'data/' and Flutter UI.",
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidDataLayerInDomain()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows importing 'data/' layer files or 'package:flutter/' "
            "inside 'domain/'.",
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
    registry.addImportDirective(this, visitor);
    registry.addExportDirective(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidDataLayerInDomain rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  bool get _isInDomain {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    return isDomainFile(unitPath);
  }

  void _checkDirective(NamespaceDirective node) {
    if (!_isInDomain) return;

    final uriString = node.uri.stringValue;
    if (uriString == null || uriString.isEmpty) return;

    if (isForbiddenDomainImportUri(uriString)) {
      rule.reportAtNode(node.uri, arguments: [uriString]);
    }
  }

  @override
  void visitImportDirective(ImportDirective node) => _checkDirective(node);

  @override
  void visitExportDirective(ExportDirective node) => _checkDirective(node);
}
