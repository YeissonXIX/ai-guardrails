import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that raw palette `Color` / `MaterialColor` / `ColorSwatch` values
/// in `theme/` palette classes (`*Colors` or `*_colors.dart`, excluding
/// `ThemeExtension` subclasses) remain private (`_...`) so UI code always
/// consumes `ColorScheme` or `ThemeExtension` semantic roles.
class AvoidPublicRawColorsInTheme extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_public_raw_colors_in_theme',
    "Raw color member '{0}' in '{1}' must be private.",
    correctionMessage:
        "Make '{0}' private (prefix with '_') and expose colors through 'ColorScheme' (e.g. 'lightColorScheme' / 'darkColorScheme') or a 'ThemeExtension'.",
    severity: DiagnosticSeverity.WARNING,
  );

  static const Set<String> _rawColorTypes = {
    'Color',
    'MaterialColor',
    'ColorSwatch',
    'MaterialAccentColor',
  };

  AvoidPublicRawColorsInTheme()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows public raw 'Color' fields or getters in '*Colors' "
            "palette classes inside 'theme/' (excluding 'ThemeExtension').",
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

  static bool _isThemeExtension(ClassDeclaration node) {
    final element = node.declaredFragment?.element;
    if (element == null) return false;

    for (final supertype in element.allSupertypes) {
      if (supertype.element.name == 'ThemeExtension') return true;
    }
    return false;
  }

  static bool _isRawColorType(DartType? type) {
    if (type is! InterfaceType) return false;
    final name = type.element.name;
    return name != null && _rawColorTypes.contains(name);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidPublicRawColorsInTheme rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath) || !isThemeFile(unitPath)) return;

    if (AvoidPublicRawColorsInTheme._isThemeExtension(node)) return;

    final className = node.namePart.typeName.lexeme;
    final isColorsClass = className.endsWith('Colors');
    final isColorsFile = unitPath.endsWith('_colors.dart');
    if (!isColorsClass && !isColorsFile) return;

    final members = switch (node.body) {
      BlockClassBody(:final members) => members,
      _ => const <ClassMember>[],
    };

    for (final member in members) {
      if (member is FieldDeclaration) {
        for (final variable in member.fields.variables) {
          final name = variable.name.lexeme;
          if (name.startsWith('_')) continue;
          final type = variable.declaredFragment?.element.type;
          if (AvoidPublicRawColorsInTheme._isRawColorType(type)) {
            rule.reportAtToken(variable.name, arguments: [name, className]);
          }
        }
      } else if (member is MethodDeclaration && member.isGetter) {
        final name = member.name.lexeme;
        if (name.startsWith('_')) continue;
        final returnType = member.declaredFragment?.element.returnType;
        if (AvoidPublicRawColorsInTheme._isRawColorType(returnType)) {
          rule.reportAtToken(member.name, arguments: [name, className]);
        }
      }
    }
  }
}
