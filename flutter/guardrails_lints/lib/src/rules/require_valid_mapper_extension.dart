import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that files inside `mappers/` declare only named Dart extensions
/// (never `*Mapper` classes or unnamed extensions).
class RequireValidMapperExtension extends AnalysisRule {
  static const LintCode code = LintCode(
    'require_valid_mapper_extension',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  RequireValidMapperExtension()
    : super(
        name: code.lowerCaseName,
        description:
            "Enforces that files inside 'mappers/' use named Dart extensions "
            "instead of mapper classes or unnamed extensions.",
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
    registry.addExtensionDeclaration(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final RequireValidMapperExtension rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  bool get _isInMapperFile {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    return isMapperFile(unitPath);
  }

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    if (!_isInMapperFile) return;

    final nameToken = node.namePart.typeName;
    final className = nameToken.lexeme;
    rule.reportAtToken(
      nameToken,
      arguments: [
        "Do not declare class '$className' inside 'mappers/'; use named Dart extensions instead.",
        "Replace '$className' with a named extension (e.g., 'extension PersonResponseMapper on PersonResponse').",
      ],
    );
  }

  @override
  void visitExtensionDeclaration(ExtensionDeclaration node) {
    if (!_isInMapperFile) return;

    if (node.name == null) {
      rule.reportAtToken(
        node.extensionKeyword,
        arguments: [
          "Extensions inside 'mappers/' must be named.",
          "Give this extension an explicit name (e.g., 'extension PersonResponseMapper on PersonResponse').",
        ],
      );
    }
  }
}
