import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that files inside `utils/` do not import external I/O, HTTP
/// clients, database drivers, or platform SDK wrappers (which belong in
/// `data/services/`).
class AvoidExternalIoInUtils extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_external_io_in_utils',
    "Files inside 'utils/' must not import external I/O or SDK package '{0}'.",
    correctionMessage:
        "Move external I/O, HTTP clients, database providers, or platform wrappers to 'data/services/'.",
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidExternalIoInUtils()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows importing 'dart:io' or external networking, storage, "
            "or platform SDK packages inside 'utils/'.",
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
  final AvoidExternalIoInUtils rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  bool get _isInUtils {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    return !isGeneratedDartFile(unitPath) && isUtilsFile(unitPath);
  }

  void _checkDirective(NamespaceDirective node) {
    if (!_isInUtils) return;

    final uriString = node.uri.stringValue;
    if (uriString == null || uriString.isEmpty) return;

    if (isForbiddenUtilsExternalIoUri(uriString)) {
      rule.reportAtNode(node.uri, arguments: [uriString]);
    }
  }

  @override
  void visitImportDirective(ImportDirective node) => _checkDirective(node);

  @override
  void visitExportDirective(ExportDirective node) => _checkDirective(node);
}
