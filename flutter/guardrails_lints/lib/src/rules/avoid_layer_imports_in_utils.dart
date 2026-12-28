import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that files inside `utils/` never import app architectural layers
/// (`domain/`, `data/`, `services/`, `repositories/`, `use_cases/`, `pages/`,
/// `ui/`, `widgets/`, etc.).
class AvoidLayerImportsInUtils extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_layer_imports_in_utils',
    "Files inside 'utils/' must not import app layer '{0}'.",
    correctionMessage:
        "Remove this import; 'utils/' must stay domain-agnostic and independent of app layers.",
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidLayerImportsInUtils()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows importing 'domain/', 'data/', 'services/', "
            "'repositories/', or UI layer files inside 'utils/'.",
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
  final AvoidLayerImportsInUtils rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  bool get _isInUtils {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    return !isGeneratedDartFile(unitPath) && isUtilsFile(unitPath);
  }

  String? get _currentPackageName {
    final libraryUri = context.libraryElement?.uri;
    if (libraryUri != null &&
        libraryUri.scheme == 'package' &&
        libraryUri.pathSegments.isNotEmpty) {
      return libraryUri.pathSegments.first;
    }
    return null;
  }

  void _checkDirective(NamespaceDirective node) {
    if (!_isInUtils) return;

    final uriString = node.uri.stringValue;
    if (uriString == null || uriString.isEmpty) return;

    if (isForbiddenUtilsLayerImportUri(
      uriString,
      currentPackageName: _currentPackageName,
    )) {
      rule.reportAtNode(node.uri, arguments: [uriString]);
    }
  }

  @override
  void visitImportDirective(ImportDirective node) => _checkDirective(node);

  @override
  void visitExportDirective(ExportDirective node) => _checkDirective(node);
}
