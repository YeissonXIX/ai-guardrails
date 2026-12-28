import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that UI layer files (`pages/`, `widgets/`, `screens/`,
/// `presentation/`, `viewmodels/`, `view_models/`) never import `data/`,
/// `services/`, `mappers/`, `dto/`, `request/`, `response/`, or concrete
/// (non-domain) `repositories/`.
class AvoidDataLayerInUi extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_data_layer_in_ui',
    "UI layer files must not import data-layer file '{0}'.",
    correctionMessage:
        "Depend only on 'domain/' interfaces and models (e.g. 'domain/repositories/', 'domain/use_cases/', 'domain/models/') instead of importing data-layer files in UI.",
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidDataLayerInUi()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows importing 'data/', 'services/', 'mappers/', DTOs, or "
            "concrete 'repositories/' inside UI layer files ('pages/', 'widgets/').",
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
  final AvoidDataLayerInUi rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  bool get _isInUi {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    return !isGeneratedDartFile(unitPath) && isUiLayerFile(unitPath);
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
    if (!_isInUi) return;

    final uriString = node.uri.stringValue;
    if (uriString == null || uriString.isEmpty) return;

    if (isForbiddenUiDataImportUri(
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
