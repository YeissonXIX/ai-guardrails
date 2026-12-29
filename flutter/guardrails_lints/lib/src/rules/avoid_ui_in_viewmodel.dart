import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that `*ViewModel` / `*Coordinator` files and classes stay free of
/// Flutter UI libraries (`material.dart`, `widgets.dart`, `cupertino.dart`,
/// `rendering.dart`, `painting.dart`, `dart:ui`, `go_router`, `theme/`,
/// `widgets/`) and UI types (`Widget`, `BuildContext`, `IconData`, `Color`,
/// `TextStyle`, `TextEditingController`, `FocusNode`, `GlobalKey`,
/// `ScrollController`, `AnimationController`, `TabController`, `PageController`).
///
/// `package:flutter/foundation.dart` (for `ChangeNotifier`) and `dart:async`
/// (including `Timer`) remain allowed.
class AvoidUiInViewModel extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_ui_in_viewmodel',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  static const Set<String> _forbiddenFlutterImportUris = {
    'package:flutter/material.dart',
    'package:flutter/widgets.dart',
    'package:flutter/cupertino.dart',
    'package:flutter/rendering.dart',
    'package:flutter/painting.dart',
    'dart:ui',
  };

  static const Set<String> _forbiddenUiTypeNames = {
    'Widget',
    'StatelessWidget',
    'StatefulWidget',
    'State',
    'BuildContext',
    'IconData',
    'Color',
    'MaterialColor',
    'ColorScheme',
    'TextStyle',
    'ThemeData',
    'TextEditingController',
    'FocusNode',
    'GlobalKey',
    'ScrollController',
    'AnimationController',
    'TabController',
    'PageController',
  };

  AvoidUiInViewModel()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows Flutter UI imports and UI/controller types inside "
            "'*ViewModel' / '*Coordinator' classes and files.",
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
    registry.addMethodDeclaration(this, visitor);
  }

  static bool _isForbiddenImportUri(
    String uriString, {
    String? currentPackageName,
  }) {
    if (_forbiddenFlutterImportUris.contains(uriString)) return true;
    if (uriString.startsWith('package:go_router/')) return true;

    final parsed = Uri.tryParse(uriString);
    if (parsed == null) return false;
    final segments = parsed.pathSegments;
    if (segments.length < 2) return false;

    final List<String> directorySegments;
    if (parsed.scheme == 'package') {
      if (currentPackageName != null && segments.first != currentPackageName) {
        return false;
      }
      directorySegments = segments.sublist(1, segments.length - 1);
    } else if (parsed.scheme.isEmpty) {
      directorySegments = segments.sublist(0, segments.length - 1);
    } else {
      return false;
    }

    if (directorySegments.contains('theme') ||
        directorySegments.contains('widgets')) {
      return true;
    }

    return directorySegments.contains('helpers') &&
        !directorySegments.contains('domain') &&
        !directorySegments.contains('utils');
  }

  static String? _findForbiddenUiTypeName(DartType? type) {
    if (type == null || type is InvalidType) return null;

    if (type is InterfaceType) {
      final element = type.element;
      if (element is ClassElement) {
        final name = element.name;
        if (name != null && _forbiddenUiTypeNames.contains(name)) {
          return name;
        }
        for (final supertype in element.allSupertypes) {
          final superName = supertype.element.name;
          if (superName == 'Widget' || superName == 'State') {
            return name ?? superName;
          }
        }
      }

      for (final typeArg in type.typeArguments) {
        final nested = _findForbiddenUiTypeName(typeArg);
        if (nested != null) return nested;
      }
    } else if (type is FunctionType) {
      final fromReturn = _findForbiddenUiTypeName(type.returnType);
      if (fromReturn != null) return fromReturn;
      for (final param in type.formalParameters) {
        final fromParam = _findForbiddenUiTypeName(param.type);
        if (fromParam != null) return fromParam;
      }
    }

    return null;
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidUiInViewModel rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  String get _unitPath =>
      context.currentUnit?.file.path ?? context.definingUnit.file.path;

  bool get _isGenerated => isGeneratedDartFile(_unitPath);

  String? get _currentPackageName {
    final libraryUri = context.libraryElement?.uri;
    if (libraryUri != null &&
        libraryUri.scheme == 'package' &&
        libraryUri.pathSegments.isNotEmpty) {
      return libraryUri.pathSegments.first;
    }
    return null;
  }

  bool _isViewModelOnlyUnit(AstNode node) {
    if (isViewModelFile(_unitPath)) return true;

    final unit = node.thisOrAncestorOfType<CompilationUnit>();
    if (unit == null) return false;
    final classes = unit.declarations.whereType<ClassDeclaration>().toList();
    if (classes.isEmpty) return false;

    return classes.every(
      (c) => isViewModelClassName(c.namePart.typeName.lexeme),
    );
  }

  ClassDeclaration? _enclosingViewModelClass(AstNode node) {
    if (_isGenerated) return null;
    final enclosingClass = node.thisOrAncestorOfType<ClassDeclaration>();
    if (enclosingClass == null) return null;
    if (!isViewModelClassName(enclosingClass.namePart.typeName.lexeme)) {
      return null;
    }
    return enclosingClass;
  }

  void _checkDirective(NamespaceDirective node) {
    if (_isGenerated || !_isViewModelOnlyUnit(node)) return;

    final uriString = node.uri.stringValue;
    if (uriString == null || uriString.isEmpty) return;

    if (AvoidUiInViewModel._isForbiddenImportUri(
      uriString,
      currentPackageName: _currentPackageName,
    )) {
      rule.reportAtNode(
        node.uri,
        arguments: [
          "ViewModel files must not import UI library '$uriString'.",
          "Import 'package:flutter/foundation.dart' for ChangeNotifier and keep icons, colors, themes, navigation, and controllers in the UI layer.",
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
    final enclosingClass = _enclosingViewModelClass(node);
    if (enclosingClass == null) return;

    for (final variable in node.fields.variables) {
      final type = variable.declaredFragment?.element.type;
      final forbidden = AvoidUiInViewModel._findForbiddenUiTypeName(type);
      if (forbidden != null) {
        rule.reportAtNode(
          node.fields,
          arguments: [
            "ViewModel must not hold UI type '$forbidden'.",
            "Expose pure domain data/enums from the ViewModel and keep Flutter UI types and lifecycle controllers inside widgets.",
          ],
        );
        return;
      }
    }
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    final enclosingClass = _enclosingViewModelClass(node);
    if (enclosingClass == null) return;

    for (final parameter in node.parameters.parameters) {
      if (parameter is FieldFormalParameter) continue;
      final type = parameter.declaredFragment?.element.type;
      final forbidden = AvoidUiInViewModel._findForbiddenUiTypeName(type);
      if (forbidden != null) {
        rule.reportAtNode(
          parameter,
          arguments: [
            "ViewModel constructor must not accept UI type '$forbidden'.",
            "Keep Flutter UI types and controllers in widgets and pass pure data to the ViewModel.",
          ],
        );
      }
    }
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final enclosingClass = _enclosingViewModelClass(node);
    if (enclosingClass == null) return;

    final returnType = node.declaredFragment?.element.returnType;
    final forbiddenReturn = AvoidUiInViewModel._findForbiddenUiTypeName(
      returnType,
    );
    if (forbiddenReturn != null) {
      rule.reportAtNode(
        node.returnType ?? node,
        arguments: [
          "ViewModel member '${node.name.lexeme}' must not expose UI type '$forbiddenReturn'.",
          "Expose pure domain enums or data and map them to icons, colors, or widgets inside 'widgets/'.",
        ],
      );
    }

    final parameters = node.parameters?.parameters;
    if (parameters == null) return;

    for (final parameter in parameters) {
      final type = parameter.declaredFragment?.element.type;
      final forbiddenParam = AvoidUiInViewModel._findForbiddenUiTypeName(type);
      if (forbiddenParam != null) {
        rule.reportAtNode(
          parameter,
          arguments: [
            "ViewModel method '${node.name.lexeme}' must not accept UI type '$forbiddenParam'.",
            "Pass pure data values instead of Flutter UI types to ViewModel methods.",
          ],
        );
      }
    }
  }
}
