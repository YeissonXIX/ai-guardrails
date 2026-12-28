import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that files inside `router/` do not import `data/`, `services/`, or
/// concrete (non-domain) `repositories/`. Routers should consume
/// `AppDependencies` from `config/` and pass `domain/` interfaces.
class AvoidDataLayerInRouter extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_data_layer_in_router',
    "Files inside 'router/' must not import data-layer file '{0}'.",
    correctionMessage:
        "Consume repositories and use cases from 'AppDependencies' in 'config/' instead of importing 'data/' or 'services/' in 'router/'.",
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidDataLayerInRouter()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows importing 'data/', 'services/', or concrete "
            "'repositories/' inside 'router/'.",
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
  final AvoidDataLayerInRouter rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  bool get _isInRouter {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    return !isGeneratedDartFile(unitPath) && isRouterFile(unitPath);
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
    if (!_isInRouter) return;

    final uriString = node.uri.stringValue;
    if (uriString == null || uriString.isEmpty) return;

    if (isForbiddenRouterDataImportUri(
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
