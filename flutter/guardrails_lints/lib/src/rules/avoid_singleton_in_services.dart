import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that classes in `services`, `repositories`, and `use_cases` do not
/// access global singletons (such as `Supabase.instance`, `GetIt.I`, or
/// `SharedPreferences.getInstance()`) or declare singleton instances of
/// themselves. Dependencies must be injected via the constructor.
class AvoidSingletonInServices extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_singleton_in_services',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  static const Set<String> _singletonPropertyNames = {
    'instance',
    'shared',
    'sharedInstance',
    'defaultInstance',
    'singleton',
    'I',
  };

  static const Set<String> _singletonMethodNames = {
    'getInstance',
    'instance',
    'sharedInstance',
  };

  AvoidSingletonInServices()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows accessing global singletons or declaring singletons "
            "inside 'services', 'repositories', and 'use_cases'.",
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
    registry.addPrefixedIdentifier(this, visitor);
    registry.addPropertyAccess(this, visitor);
    registry.addMethodInvocation(this, visitor);
    registry.addFieldDeclaration(this, visitor);
    registry.addMethodDeclaration(this, visitor);
  }

  static bool _isExemptTargetClass(ClassElement element) {
    if (element is EnumElement) return true;
    if (element.library.isDartCore) return true;
    if (isDomainModelLibraryUri(element.library.uri)) return true;
    return false;
  }

  static ClassElement? _resolveStaticTargetClass(Expression? target) {
    if (target is SimpleIdentifier) {
      final element = target.element;
      return element is ClassElement ? element : null;
    }
    if (target is PrefixedIdentifier) {
      final element = target.element;
      return element is ClassElement ? element : null;
    }
    return null;
  }

  static bool _isSameClassType(DartType? type, ClassElement targetClass) {
    if (type is InterfaceType) {
      return type.element == targetClass;
    }
    return false;
  }

  static bool _isNonConstStaticSelfGetterOrField(
    Element? memberElement,
    ClassElement targetClass,
  ) {
    if (memberElement is PropertyAccessorElement) {
      if (!memberElement.isStatic) return false;
      final variable = memberElement.variable;
      if (variable.isConst) return false;
      return _isSameClassType(memberElement.returnType, targetClass);
    }
    if (memberElement is FieldElement) {
      if (!memberElement.isStatic || memberElement.isConst) return false;
      return _isSameClassType(memberElement.type, targetClass);
    }
    return false;
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, this.context);

  final AvoidSingletonInServices rule;
  final RuleContext context;

  bool get _isInTargetLayer {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    return isTargetLayerFile(unitPath);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    if (!_isInTargetLayer) return;

    final targetClass = AvoidSingletonInServices._resolveStaticTargetClass(
      node.prefix,
    );
    if (targetClass == null ||
        AvoidSingletonInServices._isExemptTargetClass(targetClass)) {
      return;
    }

    final memberName = node.identifier.name;
    final memberElement = node.identifier.element;

    if (_isForbiddenSingletonProperty(
      memberName: memberName,
      memberElement: memberElement,
      targetClass: targetClass,
    )) {
      rule.reportAtNode(
        node,
        arguments: [
          "Do not access singleton '${targetClass.name}.$memberName' inside a service.",
          "Inject this dependency through the service constructor instead.",
        ],
      );
    }
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    if (!_isInTargetLayer) return;

    final targetClass = AvoidSingletonInServices._resolveStaticTargetClass(
      node.target,
    );
    if (targetClass == null ||
        AvoidSingletonInServices._isExemptTargetClass(targetClass)) {
      return;
    }

    final memberName = node.propertyName.name;
    final memberElement = node.propertyName.element;

    if (_isForbiddenSingletonProperty(
      memberName: memberName,
      memberElement: memberElement,
      targetClass: targetClass,
    )) {
      rule.reportAtNode(
        node,
        arguments: [
          "Do not access singleton '${targetClass.name}.$memberName' inside a service.",
          "Inject this dependency through the service constructor instead.",
        ],
      );
    }
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (!_isInTargetLayer) return;

    final targetClass = AvoidSingletonInServices._resolveStaticTargetClass(
      node.target,
    );
    if (targetClass == null ||
        AvoidSingletonInServices._isExemptTargetClass(targetClass)) {
      return;
    }

    final methodName = node.methodName.name;
    if (!AvoidSingletonInServices._singletonMethodNames.contains(methodName)) {
      return;
    }

    rule.reportAtNode(
      node,
      arguments: [
        "Do not obtain singleton via '${targetClass.name}.$methodName()' inside a service.",
        "Inject this dependency through the service constructor instead.",
      ],
    );
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    if (!_isInTargetLayer || !node.isStatic) return;

    final enclosingClass = node.thisOrAncestorOfType<ClassDeclaration>();
    final classElement = enclosingClass?.declaredFragment?.element;
    if (classElement == null) return;

    for (final variable in node.fields.variables) {
      final variableType = variable.declaredFragment?.element.type;
      if (AvoidSingletonInServices._isSameClassType(
        variableType,
        classElement,
      )) {
        rule.reportAtToken(
          variable.name,
          arguments: [
            "Do not declare a singleton instance inside '${classElement.name}'.",
            "Instantiate '${classElement.name}' at the composition root and inject it via constructor.",
          ],
        );
      }
    }
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (!_isInTargetLayer || !node.isStatic || !node.isGetter) return;

    final enclosingClass = node.thisOrAncestorOfType<ClassDeclaration>();
    final classElement = enclosingClass?.declaredFragment?.element;
    if (classElement == null) return;

    final returnType = node.declaredFragment?.element.returnType;
    if (AvoidSingletonInServices._isSameClassType(returnType, classElement)) {
      rule.reportAtToken(
        node.name,
        arguments: [
          "Do not declare a singleton getter inside '${classElement.name}'.",
          "Instantiate '${classElement.name}' at the composition root and inject it via constructor.",
        ],
      );
    }
  }

  bool _isForbiddenSingletonProperty({
    required String memberName,
    required Element? memberElement,
    required ClassElement targetClass,
  }) {
    if (AvoidSingletonInServices._singletonPropertyNames.contains(memberName)) {
      return true;
    }
    return AvoidSingletonInServices._isNonConstStaticSelfGetterOrField(
      memberElement,
      targetClass,
    );
  }
}
