import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces that internally-owned disposable resources (`StreamSubscription`,
/// `StreamController`, `Timer`, `TextEditingController`, `FocusNode`,
/// `ScrollController`, `AnimationController`, `TabController`,
/// `PageController`, `ValueNotifier`, `Command`, `Command0`, `Command1`)
/// declared as fields on `State` subclasses or `*ViewModel` / `*Coordinator`
/// classes are cleaned up in `dispose()`.
class RequireDisposeResources extends AnalysisRule {
  static const LintCode code = LintCode(
    'require_dispose_resources',
    "Field '{0}' ('{1}') is owned by '{2}' and must be cleaned up in 'dispose()'.",
    correctionMessage:
        "Override 'dispose()' and call '{0}.{3}()' before calling 'super.dispose()'.",
    severity: DiagnosticSeverity.WARNING,
  );

  static const Map<String, String> _disposableTypeCleanupMethods = {
    'StreamSubscription': 'cancel',
    'Timer': 'cancel',
    'StreamController': 'close',
    'TextEditingController': 'dispose',
    'FocusNode': 'dispose',
    'ScrollController': 'dispose',
    'AnimationController': 'dispose',
    'TabController': 'dispose',
    'PageController': 'dispose',
    'ValueNotifier': 'dispose',
    'Command': 'dispose',
    'Command0': 'dispose',
    'Command1': 'dispose',
  };

  static const Set<String> _cleanupMethodNames = {'dispose', 'cancel', 'close'};

  RequireDisposeResources()
    : super(
        name: code.lowerCaseName,
        description:
            "Enforces that 'StreamSubscription', 'StreamController', 'Timer', "
            "and Flutter controller fields owned by 'State' or '*ViewModel' "
            "classes are cleaned up in 'dispose()'.",
      );

  @override
  DiagnosticCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    if (!context.isInLibDir || context.isInTestDirectory) return;

    final visitor = _Visitor(this, context);
    registry.addClassDeclaration(this, visitor);
  }

  static bool _isTargetClass(ClassDeclaration node) {
    final className = node.namePart.typeName.lexeme;
    if (isViewModelClassName(className)) return true;

    final element = node.declaredFragment?.element;
    if (element == null) return false;

    for (final supertype in element.allSupertypes) {
      final name = supertype.element.name;
      if (name == 'State' || name == 'ChangeNotifier') {
        return true;
      }
    }
    return false;
  }

  static String? _disposableTypeName(DartType? type) {
    if (type is! InterfaceType) return null;
    final name = type.element.name;
    if (name != null && _disposableTypeCleanupMethods.containsKey(name)) {
      return name;
    }
    for (final supertype in type.element.allSupertypes) {
      final superName = supertype.element.name;
      if (superName == 'Command' || superName == 'ValueNotifier') {
        return name ?? superName;
      }
    }
    return null;
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final RequireDisposeResources rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final unitPath = context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath)) return;
    if (node.abstractKeyword != null) return;
    if (!RequireDisposeResources._isTargetClass(node)) return;

    final members = switch (node.body) {
      BlockClassBody(:final members) => members,
      _ => const <ClassMember>[],
    };

    // Collect fields injected via constructors (`this._foo` or `: _foo = param`).
    final injectedFields = <String>{};
    for (final member in members.whereType<ConstructorDeclaration>()) {
      for (final param in member.parameters.parameters) {
        if (param is FieldFormalParameter) {
          injectedFields.add(param.name.lexeme);
        }
      }
      for (final init in member.initializers) {
        if (init is ConstructorFieldInitializer) {
          if (_isParameterOrWidgetReference(init.expression)) {
            injectedFields.add(init.fieldName.name);
          }
        }
      }
    }

    // Collect fields assigned solely from `widget.*` in methods (external ownership).
    final externalAssignedFields = <String>{};
    final internalAssignedFields = <String>{};
    final assignCollector = _FieldAssignmentCollector(
      externalAssignedFields,
      internalAssignedFields,
    );
    for (final member in members.whereType<MethodDeclaration>()) {
      member.body.accept(assignCollector);
    }

    // Collect owned disposable fields.
    final ownedFields = <String, ({VariableDeclaration node, String typeName})>{};
    for (final member in members.whereType<FieldDeclaration>()) {
      if (member.isStatic) continue;
      for (final variable in member.fields.variables) {
        final fieldName = variable.name.lexeme;
        if (injectedFields.contains(fieldName)) continue;

        final typeName = RequireDisposeResources._disposableTypeName(
          variable.declaredFragment?.element.type,
        );
        if (typeName == null) continue;

        final initializer = variable.initializer;
        if (initializer != null && _isParameterOrWidgetReference(initializer)) {
          continue;
        }
        if (initializer == null &&
            externalAssignedFields.contains(fieldName) &&
            !internalAssignedFields.contains(fieldName)) {
          continue;
        }

        ownedFields[fieldName] = (node: variable, typeName: typeName);
      }
    }

    if (ownedFields.isEmpty) return;

    // Collect all methods by name so we can follow 1-level private helpers called from dispose().
    final methodsByName = <String, MethodDeclaration>{};
    for (final member in members.whereType<MethodDeclaration>()) {
      if (!member.isStatic && !member.isGetter && !member.isSetter) {
        methodsByName[member.name.lexeme] = member;
      }
    }

    final disposedFields = <String>{};
    final disposeMethod = methodsByName['dispose'];
    if (disposeMethod != null) {
      final calledPrivateHelpers = <String>{};
      final collector = _DisposeCallCollector(disposedFields, calledPrivateHelpers);
      disposeMethod.body.accept(collector);

      for (final helperName in calledPrivateHelpers) {
        final helper = methodsByName[helperName];
        if (helper != null) {
          helper.body.accept(_DisposeCallCollector(disposedFields, <String>{}));
        }
      }
    }

    final className = node.namePart.typeName.lexeme;
    for (final entry in ownedFields.entries) {
      if (disposedFields.contains(entry.key)) continue;
      final expectedCleanup =
          RequireDisposeResources._disposableTypeCleanupMethods[entry.value.typeName] ?? 'dispose';
      rule.reportAtToken(
        entry.value.node.name,
        arguments: [entry.key, entry.value.typeName, className, expectedCleanup],
      );
    }
  }

  static bool _isParameterOrWidgetReference(Expression expr) {
    if (expr is SimpleIdentifier) return true;
    if (expr is PrefixedIdentifier && expr.prefix.name == 'widget') return true;
    if (expr is PropertyAccess) {
      final target = expr.target;
      if (target is SimpleIdentifier && target.name == 'widget') return true;
    }
    return false;
  }
}

class _FieldAssignmentCollector extends RecursiveAstVisitor<void> {
  final Set<String> externalAssigned;
  final Set<String> internalAssigned;

  _FieldAssignmentCollector(this.externalAssigned, this.internalAssigned);

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    final lhs = node.leftHandSide;
    String? fieldName;
    if (lhs is SimpleIdentifier) {
      fieldName = lhs.name;
    } else if (lhs is PropertyAccess && lhs.target is ThisExpression) {
      fieldName = lhs.propertyName.name;
    }

    if (fieldName != null) {
      if (_Visitor._isParameterOrWidgetReference(node.rightHandSide)) {
        externalAssigned.add(fieldName);
      } else {
        internalAssigned.add(fieldName);
      }
    }

    super.visitAssignmentExpression(node);
  }
}

class _DisposeCallCollector extends RecursiveAstVisitor<void> {
  final Set<String> disposedFields;
  final Set<String> calledPrivateHelpers;

  _DisposeCallCollector(this.disposedFields, this.calledPrivateHelpers);

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final methodName = node.methodName.name;
    final target = node.realTarget;

    if (RequireDisposeResources._cleanupMethodNames.contains(methodName)) {
      if (target is SimpleIdentifier) {
        disposedFields.add(target.name);
      } else if (target is PropertyAccess && target.target is ThisExpression) {
        disposedFields.add(target.propertyName.name);
      } else if (target is PrefixedIdentifier && target.prefix.name == 'this') {
        disposedFields.add(target.identifier.name);
      }
    } else if ((target == null || target is ThisExpression) && methodName.startsWith('_')) {
      calledPrivateHelpers.add(methodName);
    }

    super.visitMethodInvocation(node);
  }
}
