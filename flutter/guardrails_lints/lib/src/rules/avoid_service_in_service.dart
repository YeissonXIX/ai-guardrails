import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that `*Service` classes inside `data/services/` do not depend on,
/// accept, or instantiate other `*Service` classes. Combining multiple services
/// belongs in a Repository; low-level shared clients (e.g., `ApiClient`,
/// `HttpClient`, `Database`) remain allowed.
class AvoidServiceInService extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_service_in_service',
    "Services must not depend on or instantiate another service ('{0}').",
    correctionMessage:
        "Coordinate multiple services inside a Repository instead; share only low-level clients (e.g., ApiClient, Database) across services.",
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidServiceInService()
    : super(
        name: code.lowerCaseName,
        description:
            'Disallows injecting, accepting, or instantiating another '
            '*Service inside a service class.',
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
    registry.addFieldDeclaration(this, visitor);
    registry.addConstructorDeclaration(this, visitor);
    registry.addMethodDeclaration(this, visitor);
    registry.addInstanceCreationExpression(this, visitor);
  }

  static bool _isSamePackageOrLocal(Uri uri, String? currentPackageName) {
    if (uri.scheme != 'package') return true;
    if (currentPackageName == null) return true;
    return uri.pathSegments.isNotEmpty &&
        uri.pathSegments.first == currentPackageName;
  }

  static String? _findOtherServiceTypeName(
    DartType? type, {
    required ClassElement? enclosingClassElement,
    required String? currentPackageName,
  }) {
    if (type == null || type is InvalidType) return null;

    if (type is InterfaceType) {
      final element = type.element;
      if (element is ClassElement &&
          element is! EnumElement &&
          element != enclosingClassElement) {
        final name = element.name;
        if (name != null &&
            name.endsWith('Service') &&
            _isSamePackageOrLocal(element.library.uri, currentPackageName)) {
          return name;
        }
      }

      for (final typeArg in type.typeArguments) {
        final nested = _findOtherServiceTypeName(
          typeArg,
          enclosingClassElement: enclosingClassElement,
          currentPackageName: currentPackageName,
        );
        if (nested != null) return nested;
      }
    } else if (type is FunctionType) {
      final fromReturn = _findOtherServiceTypeName(
        type.returnType,
        enclosingClassElement: enclosingClassElement,
        currentPackageName: currentPackageName,
      );
      if (fromReturn != null) return fromReturn;

      for (final param in type.formalParameters) {
        final fromParam = _findOtherServiceTypeName(
          param.type,
          enclosingClassElement: enclosingClassElement,
          currentPackageName: currentPackageName,
        );
        if (fromParam != null) return fromParam;
      }
    }

    return null;
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidServiceInService rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  bool get _isInServiceFile {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    return !isGeneratedDartFile(unitPath) && isServiceFile(unitPath);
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

  ClassElement? _enclosingClassElement(AstNode node) {
    return node.thisOrAncestorOfType<ClassDeclaration>()?.declaredFragment?.element;
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    if (!_isInServiceFile) return;
    final enclosingElement = _enclosingClassElement(node);

    for (final variable in node.fields.variables) {
      final type = variable.declaredFragment?.element.type;
      final serviceName = AvoidServiceInService._findOtherServiceTypeName(
        type,
        enclosingClassElement: enclosingElement,
        currentPackageName: _currentPackageName,
      );
      if (serviceName != null) {
        rule.reportAtNode(node.fields, arguments: [serviceName]);
        return;
      }
    }
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    if (!_isInServiceFile) return;
    final enclosingElement = _enclosingClassElement(node);

    for (final parameter in node.parameters.parameters) {
      if (parameter is FieldFormalParameter) continue;

      final type = parameter.declaredFragment?.element.type;
      final serviceName = AvoidServiceInService._findOtherServiceTypeName(
        type,
        enclosingClassElement: enclosingElement,
        currentPackageName: _currentPackageName,
      );
      if (serviceName != null) {
        rule.reportAtNode(parameter, arguments: [serviceName]);
      }
    }
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (!_isInServiceFile) return;
    final enclosingElement = _enclosingClassElement(node);

    final parameters = node.parameters?.parameters;
    if (parameters == null) return;

    for (final parameter in parameters) {
      final type = parameter.declaredFragment?.element.type;
      final serviceName = AvoidServiceInService._findOtherServiceTypeName(
        type,
        enclosingClassElement: enclosingElement,
        currentPackageName: _currentPackageName,
      );
      if (serviceName != null) {
        rule.reportAtNode(parameter, arguments: [serviceName]);
      }
    }
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (!_isInServiceFile) return;
    final enclosingElement = _enclosingClassElement(node);

    final serviceName = AvoidServiceInService._findOtherServiceTypeName(
      node.staticType,
      enclosingClassElement: enclosingElement,
      currentPackageName: _currentPackageName,
    );
    if (serviceName != null) {
      rule.reportAtNode(node.constructorName, arguments: [serviceName]);
    }
  }
}
