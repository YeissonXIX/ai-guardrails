import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that classes inside `config/` are immutable and fully initialized
/// at construction time:
///
/// 1. Instance fields must be `final` and must not use `late`.
/// 2. Static fields must be `const` (no mutable global state or singletons).
/// 3. Generative constructors must be `const`.
/// 4. Must not declare mutable two-phase setup methods (`setup`, `init`,
///    `initialize`, `configure`) or static singleton self-getters.
class RequireImmutableConfigClasses extends AnalysisRule {
  static const LintCode code = LintCode(
    'require_immutable_config_classes',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  static const Set<String> _forbiddenSetupMethodNames = {
    'setup',
    'init',
    'initialize',
    'configure',
  };

  RequireImmutableConfigClasses()
    : super(
        name: code.lowerCaseName,
        description:
            "Enforces that classes inside 'config/' are immutable (no 'late' "
            "or mutable fields, 'const' constructors, no mutable setup methods "
            "or static singletons).",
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

  static bool _isSameClassType(DartType? type, ClassElement targetClass) {
    if (type is InterfaceType) {
      return type.element == targetClass;
    }
    return false;
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final RequireImmutableConfigClasses rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath) || !isConfigFile(unitPath)) return;

    final className = node.namePart.typeName.lexeme;
    final classElement = node.declaredFragment?.element;
    final members = switch (node.body) {
      BlockClassBody(:final members) => members,
      _ => const <ClassMember>[],
    };

    for (final member in members) {
      if (member is FieldDeclaration) {
        if (member.isStatic) {
          if (!member.fields.isConst) {
            for (final variable in member.fields.variables) {
              rule.reportAtToken(
                variable.name,
                arguments: [
                  "Static field '${variable.name.lexeme}' in config class '$className' must be 'const'; do not store mutable global state or singletons in 'config/'.",
                  "Make '${variable.name.lexeme}' 'static const' or pass the instance explicitly from the composition root.",
                ],
              );
            }
          }
          continue;
        }

        if (member.fields.isLate) {
          for (final variable in member.fields.variables) {
            rule.reportAtToken(
              variable.name,
              arguments: [
                "Field '${variable.name.lexeme}' in config class '$className' must not use 'late'.",
                "Initialize '${variable.name.lexeme}' through a 'const' constructor and an async 'static Future<$className> create(...)' factory instead.",
              ],
            );
          }
        } else if (!member.fields.isFinal) {
          for (final variable in member.fields.variables) {
            rule.reportAtToken(
              variable.name,
              arguments: [
                "Field '${variable.name.lexeme}' in config class '$className' must be 'final'.",
                "Mark '${variable.name.lexeme}' as 'final' to keep '$className' immutable.",
              ],
            );
          }
        }
      } else if (member is ConstructorDeclaration) {
        if (member.factoryKeyword == null && member.constKeyword == null) {
          rule.reportAtSourceRange(
            member.errorRange,
            arguments: [
              "Constructor of config class '$className' must be 'const'.",
              "Add the 'const' keyword so '$className' is immutable and fully initialized on construction.",
            ],
          );
        }
      } else if (member is MethodDeclaration) {
        if (member.isStatic) {
          if (member.isGetter && classElement != null) {
            final returnType = member.declaredFragment?.element.returnType;
            if (RequireImmutableConfigClasses._isSameClassType(
              returnType,
              classElement,
            )) {
              rule.reportAtToken(
                member.name,
                arguments: [
                  "Config class '$className' must not expose static singleton getter '${member.name.lexeme}'.",
                  "Create '$className' once in 'main.dart' via 'static Future<$className> create(...)' and pass it explicitly.",
                ],
              );
            }
          }
          continue;
        }

        if (!member.isGetter && !member.isSetter && !member.isOperator) {
          final methodName = member.name.lexeme;
          if (RequireImmutableConfigClasses._forbiddenSetupMethodNames.contains(
            methodName,
          )) {
            rule.reportAtToken(
              member.name,
              arguments: [
                "Config class '$className' must not declare mutable setup method '$methodName'.",
                "Replace '$methodName' with a 'static Future<$className> create(...)' factory returning a fully initialized instance.",
              ],
            );
          }
        }
      }
    }
  }
}
