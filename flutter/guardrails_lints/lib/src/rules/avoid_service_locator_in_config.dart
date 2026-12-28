import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces manual constructor dependency injection in `config/` by
/// disallowing service locator packages (`get_it`, `kiwi`, `injectable`).
class AvoidServiceLocatorInConfig extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_service_locator_in_config',
    "Files inside 'config/' must not import service locator package '{0}'.",
    correctionMessage:
        "Assemble dependencies manually in 'AppDependencies.create(...)' and inject them via constructors.",
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidServiceLocatorInConfig()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows importing service locator packages ('get_it', 'kiwi', "
            "'injectable') inside 'config/'.",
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
  final AvoidServiceLocatorInConfig rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  bool get _isInConfig {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    return !isGeneratedDartFile(unitPath) && isConfigFile(unitPath);
  }

  void _checkDirective(NamespaceDirective node) {
    if (!_isInConfig) return;

    final uriString = node.uri.stringValue;
    if (uriString == null || uriString.isEmpty) return;

    if (isServiceLocatorPackageUri(uriString)) {
      rule.reportAtNode(node.uri, arguments: [uriString]);
    }
  }

  @override
  void visitImportDirective(ImportDirective node) => _checkDirective(node);

  @override
  void visitExportDirective(ExportDirective node) => _checkDirective(node);
}
