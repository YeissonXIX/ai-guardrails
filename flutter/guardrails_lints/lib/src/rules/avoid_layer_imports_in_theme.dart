import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that files inside `theme/` never import other application layers
/// (`domain/`, `data/`, `services/`, `repositories/`, `use_cases/`, `router/`,
/// `pages/`, `widgets/`, etc.). Sibling `theme/` files, `utils/`, Flutter UI,
/// and font packages remain allowed (`config/` is already enforced by
/// `avoid_config_in_app_layers`).
class AvoidLayerImportsInTheme extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_layer_imports_in_theme',
    "Files inside 'theme/' must not import application layer '{0}'.",
    correctionMessage:
        "Keep 'theme/' isolated to Flutter UI, font packages, 'utils/', and sibling 'theme/' files.",
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidLayerImportsInTheme()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows importing 'domain/', 'data/', 'router/', 'pages/', or "
            "'widgets/' inside 'theme/'.",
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
  final AvoidLayerImportsInTheme rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  bool get _isInTheme {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    return !isGeneratedDartFile(unitPath) && isThemeFile(unitPath);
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
    if (!_isInTheme) return;

    final uriString = node.uri.stringValue;
    if (uriString == null || uriString.isEmpty) return;

    if (isForbiddenThemeLayerImportUri(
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
