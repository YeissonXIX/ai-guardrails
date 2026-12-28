import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that dependencies injected into constructors of classes inside
/// `services`, `repositories`, and `use_cases` are non-nullable required
/// positional parameters (e.g., `CartService(this._preferences)`).
///
/// Optional configuration parameters of primitive/config types (`String`,
/// `int`, `double`, `bool`, `Duration`, `Uri`) with a non-null default value
/// are allowed.
class RequirePositionalRequiredDependencies extends AnalysisRule {
  static const LintCode code = LintCode(
    'require_positional_required_dependencies',
    "Dependencies injected into 'services', 'repositories', and 'use_cases' "
        'must be non-nullable required positional parameters.',
    correctionMessage:
        'Declare this dependency as a non-nullable positional parameter '
        "(e.g., 'MyService(this.dependency)').",
    severity: DiagnosticSeverity.WARNING,
  );

  static const Set<String> _allowedConfigTypes = {
    'String',
    'int',
    'double',
    'bool',
    'Duration',
    'Uri',
  };

  RequirePositionalRequiredDependencies()
    : super(
        name: code.lowerCaseName,
        description:
            "Enforces that dependencies injected into 'services', "
            "'repositories', and 'use_cases' are non-nullable required "
            'positional constructor parameters.',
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
    registry.addConstructorDeclaration(this, visitor);
  }

  static bool _isAllowedOptionalConfigParameter(
    FormalParameter parameter,
    DartType? type,
  ) {
    if (!parameter.isOptional) return false;

    final defaultValue = parameter.defaultClause?.value;
    if (defaultValue == null || defaultValue is NullLiteral) return false;

    if (type == null || type is InvalidType) return false;
    return _isAllowedConfigType(type);
  }

  static bool _isAllowedConfigType(DartType type) {
    if (type is! InterfaceType) return false;
    if (type.nullabilitySuffix != NullabilitySuffix.none) return false;
    if (!type.element.library.isDartCore) return false;
    return _allowedConfigTypes.contains(type.element.name);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, this.context);

  final RequirePositionalRequiredDependencies rule;
  final RuleContext context;

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (!isTargetLayerFile(unitPath)) return;

    if (node.factoryKeyword != null) return;

    final constructorName = node.name?.lexeme;
    if (constructorName != null && constructorName.startsWith('_')) return;

    for (final parameter in node.parameters.parameters) {
      final type = parameter.declaredFragment?.element.type;

      if (RequirePositionalRequiredDependencies._isAllowedOptionalConfigParameter(
        parameter,
        type,
      )) {
        continue;
      }

      if (!parameter.isRequiredPositional) {
        rule.reportAtNode(parameter);
        continue;
      }

      if (type == null || type is InvalidType) continue;

      if (type.nullabilitySuffix != NullabilitySuffix.none ||
          type.isDartCoreNull) {
        rule.reportAtNode(parameter);
      }
    }
  }
}
