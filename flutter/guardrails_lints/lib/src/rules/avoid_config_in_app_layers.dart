import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that `config/` (such as `AppDependencies` and `AppEnvironment`) is
/// only imported by top-level entrypoints (`lib/main*.dart`, `lib/app.dart`),
/// `router/`, or sibling files inside `config/` — never by `pages/`, `widgets/`,
/// `domain/`, `data/`, or `utils/`.
class AvoidConfigInAppLayers extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_config_in_app_layers',
    "Files outside 'main*.dart', 'router/', and 'config/' must not import '{0}'.",
    correctionMessage:
        "Inject the required repositories or use cases via constructor from 'router/' instead of importing 'config/'.",
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidConfigInAppLayers()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows importing 'config/' from application layers ('pages/', "
            "'widgets/', 'domain/', 'data/', 'utils/', etc.); only top-level "
            "entrypoints, 'router/', and 'config/' may import it.",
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
  final AvoidConfigInAppLayers rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  bool get _isDisallowedConsumer {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    return !isGeneratedDartFile(unitPath) &&
        !isConfigConsumerAllowedFile(unitPath);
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
    if (!_isDisallowedConsumer) return;

    final uriString = node.uri.stringValue;
    if (uriString == null || uriString.isEmpty) return;

    if (isConfigImportUri(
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
