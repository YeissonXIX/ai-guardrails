import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that `GlobalKey<T>` in `pages/` and `widgets/` is reserved for
/// Flutter framework `State` types (e.g. `GlobalKey<FormState>`,
/// `GlobalKey<ScaffoldState>`) and never parameterized with a project-owned
/// `State` class.
class AvoidCustomGlobalKey extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_custom_global_key',
    "Do not use 'GlobalKey<{0}>' on a custom widget State class.",
    correctionMessage:
        "Reserve 'GlobalKey<T>' for Flutter framework State classes (e.g. 'GlobalKey<FormState>') and coordinate custom widgets declaratively via props, callbacks, or a '*ViewModel'.",
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidCustomGlobalKey()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows using 'GlobalKey<T>' with project-defined State classes "
            "inside 'pages/' and 'widgets/'.",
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
    registry.addNamedType(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidCustomGlobalKey rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  String? get _currentPackageName {
    final libraryUri = context.libraryElement?.uri;
    if (libraryUri != null &&
        libraryUri.scheme == 'package' &&
        libraryUri.pathSegments.isNotEmpty) {
      return libraryUri.pathSegments.first;
    }
    return null;
  }

  @override
  void visitNamedType(NamedType node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath) || !isUiLayerFile(unitPath)) return;

    if (node.name.lexeme != 'GlobalKey') return;

    final typeArgs = node.typeArguments?.arguments;
    if (typeArgs == null || typeArgs.isEmpty) return;

    final argType = typeArgs.first.type;
    if (argType is! InterfaceType) return;

    final element = argType.element;
    if (element is! ClassElement) return;

    final typeUri = element.library.uri;
    final currentPkg = _currentPackageName;
    final isOwnPackage =
        (currentPkg != null &&
            typeUri.scheme == 'package' &&
            typeUri.pathSegments.isNotEmpty &&
            typeUri.pathSegments.first == currentPkg) ||
        typeUri.scheme == 'file';

    if (!isOwnPackage) return;

    final typeName = element.name ?? typeArgs.first.toSource();
    rule.reportAtNode(node, arguments: [typeName]);
  }
}
