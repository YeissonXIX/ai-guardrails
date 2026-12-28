import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that `State<T>` subclasses in `pages/` and `widgets/` remain
/// private (`_MyWidgetState`) so parent widgets cannot imperatively access
/// getters or invoke methods on child `State` objects.
class AvoidPublicStateClass extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_public_state_class',
    "State class '{0}' must be private.",
    correctionMessage:
        "Rename '{0}' to '_{0}' and coordinate parent-child flows declaratively via props, callbacks, or a '*ViewModel'.",
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidPublicStateClass()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows public concrete 'State<T>' subclasses inside 'pages/' "
            "and 'widgets/'.",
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
    registry.addClassDeclaration(this, visitor);
  }

  static bool _extendsState(ClassDeclaration node) {
    final element = node.declaredFragment?.element;
    if (element != null) {
      for (final supertype in element.allSupertypes) {
        if (supertype.element.name == 'State') return true;
      }
    }

    final superName = node.extendsClause?.superclass.name.lexeme;
    return superName == 'State';
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidPublicStateClass rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath) || !isUiLayerFile(unitPath)) return;

    if (node.abstractKeyword != null) return;

    final nameToken = node.namePart.typeName;
    final className = nameToken.lexeme;
    if (className.startsWith('_')) return;

    if (!AvoidPublicStateClass._extendsState(node)) return;

    rule.reportAtToken(nameToken, arguments: [className]);
  }
}
