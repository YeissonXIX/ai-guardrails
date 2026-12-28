import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that:
/// 1. Top-level shared `widgets/` (outside `pages/`) never import feature
///    pages, ViewModels, repositories, or use cases.
/// 2. Widget / State classes inside `pages/` never directly inject repositories
///    or use cases (they must interact through their `*ViewModel`).
class AvoidFeatureCouplingInSharedWidgets extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_feature_coupling_in_shared_widgets',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidFeatureCouplingInSharedWidgets()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows feature/page/ViewModel/repository/use-case coupling in "
            "top-level shared 'widgets/', and disallows injecting repositories "
            "or use cases directly into widgets inside 'pages/'.",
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
    registry.addFieldDeclaration(this, visitor);
    registry.addConstructorDeclaration(this, visitor);
  }

  static bool _isWidgetOrStateClass(ClassDeclaration node) {
    final className = node.namePart.typeName.lexeme;
    if (isViewModelClassName(className)) return false;

    final element = node.declaredFragment?.element;
    if (element == null) {
      return isPageClassName(className);
    }

    for (final supertype in element.allSupertypes) {
      final superName = supertype.element.name;
      if (superName == 'Widget' ||
          superName == 'StatelessWidget' ||
          superName == 'StatefulWidget' ||
          superName == 'State') {
        return true;
      }
    }

    return isPageClassName(className);
  }

  static String? _findRepositoryOrUseCaseTypeName(DartType? type) {
    if (type == null || type is InvalidType) return null;

    if (type is InterfaceType) {
      final element = type.element;
      if (element is ClassElement && element is! EnumElement) {
        final uri = element.library.uri;
        if (isRepositoryLibraryUri(uri) || isUseCaseLibraryUri(uri)) {
          return element.name;
        }
      }

      for (final typeArg in type.typeArguments) {
        final nested = _findRepositoryOrUseCaseTypeName(typeArg);
        if (nested != null) return nested;
      }
    }

    return null;
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidFeatureCouplingInSharedWidgets rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  String get _unitPath =>
      context.currentUnit?.file.path ?? context.definingUnit.file.path;

  bool get _isSharedWidget {
    final path = _unitPath;
    return !isGeneratedDartFile(path) && isSharedWidgetFile(path);
  }

  bool get _isInPages {
    final path = _unitPath;
    return !isGeneratedDartFile(path) && isPageFile(path);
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
    if (!_isSharedWidget) return;

    final uriString = node.uri.stringValue;
    if (uriString == null || uriString.isEmpty) return;

    if (isForbiddenSharedWidgetImportUri(
      uriString,
      currentPackageName: _currentPackageName,
    )) {
      rule.reportAtNode(
        node.uri,
        arguments: [
          "Shared widget file in 'widgets/' must not import feature or domain-logic file '$uriString'.",
          "Pass data and callbacks via constructor parameters instead, or move feature-specific widgets under 'pages/<domain>/widgets/'.",
        ],
      );
    }
  }

  @override
  void visitImportDirective(ImportDirective node) => _checkDirective(node);

  @override
  void visitExportDirective(ExportDirective node) => _checkDirective(node);

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    if (!_isInPages) return;

    final enclosingClass = node.thisOrAncestorOfType<ClassDeclaration>();
    if (enclosingClass == null ||
        !AvoidFeatureCouplingInSharedWidgets._isWidgetOrStateClass(
          enclosingClass,
        )) {
      return;
    }

    final className = enclosingClass.namePart.typeName.lexeme;
    for (final variable in node.fields.variables) {
      final type = variable.declaredFragment?.element.type;
      final forbidden = AvoidFeatureCouplingInSharedWidgets
          ._findRepositoryOrUseCaseTypeName(type);
      if (forbidden != null) {
        rule.reportAtNode(
          node.fields,
          arguments: [
            "Widget '$className' must not depend directly on repository or use case '$forbidden'.",
            "Inject '$forbidden' into a '*ViewModel' and read state/actions from the ViewModel instead.",
          ],
        );
        return;
      }
    }
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    if (!_isInPages) return;

    final enclosingClass = node.thisOrAncestorOfType<ClassDeclaration>();
    if (enclosingClass == null ||
        !AvoidFeatureCouplingInSharedWidgets._isWidgetOrStateClass(
          enclosingClass,
        )) {
      return;
    }

    final className = enclosingClass.namePart.typeName.lexeme;
    for (final parameter in node.parameters.parameters) {
      if (parameter is FieldFormalParameter) continue;

      final type = parameter.declaredFragment?.element.type;
      final forbidden = AvoidFeatureCouplingInSharedWidgets
          ._findRepositoryOrUseCaseTypeName(type);
      if (forbidden != null) {
        rule.reportAtNode(
          parameter,
          arguments: [
            "Widget '$className' constructor must not accept repository or use case '$forbidden'.",
            "Inject '$forbidden' into a '*ViewModel' and pass UI state/callbacks to '$className' instead.",
          ],
        );
      }
    }
  }
}
