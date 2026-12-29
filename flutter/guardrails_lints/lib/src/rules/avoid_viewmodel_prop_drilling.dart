import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

/// Enforces Preserve Whole Object for route-scoped ViewModels in feature-scoped
/// sub-widgets inside `pages/` or `screens/`.
///
/// When a constructor call to a feature-scoped widget (declared under `pages/`
/// or `screens/`, never shared `widgets/`) unpacks 4 or more properties or
/// forwarding callbacks from the same `*ViewModel`, that child should read the
/// ViewModel directly via Provider (`context.watch`/`select`/`read`) instead
/// of prop-drilling.
class AvoidViewModelPropDrilling extends AnalysisRule {
  static const int minDrilledArguments = 4;

  static const LintCode code = LintCode(
    'avoid_viewmodel_prop_drilling',
    "Avoid passing {0} properties/callbacks from '{1}' into feature-scoped widget '{2}'.",
    correctionMessage: "Read '{1}' directly inside '{2}' via 'context.watch<{1}>()', 'context.select<{1}, ...>()', or 'context.read<{1}>()' instead of prop-drilling, passing only non-DI inputs via constructor.",
    severity: DiagnosticSeverity.WARNING,
  );

  AvoidViewModelPropDrilling()
    : super(
        name: code.lowerCaseName,
        description:
            "Flags feature-scoped widget constructor calls inside 'pages/' "
            "that unpack 4 or more properties or callbacks from the same "
            "'*ViewModel' instead of reading it from Provider/DI.",
      );

  @override
  DiagnosticCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    if (!context.isInLibDir || context.isInTestDirectory) return;

    final visitor = _Visitor(this, context);
    registry.addInstanceCreationExpression(this, visitor);
  }

  static bool _isWidgetClass(ClassElement element) {
    for (final supertype in element.allSupertypes) {
      final superName = supertype.element.name;
      if (superName == 'Widget' ||
          superName == 'StatelessWidget' ||
          superName == 'StatefulWidget') {
        return true;
      }
    }
    return false;
  }

  static String? _viewModelNameFromType(DartType? type) {
    if (type is! InterfaceType) return null;
    final className = type.element.name;
    if (className == null || !isViewModelClassName(className)) return null;
    return className;
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  static const Set<String> _providerReadMethods = {'read', 'watch', 'select'};

  final AvoidViewModelPropDrilling rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  bool get _isInPages {
    final unitPath = context.currentUnit?.file.path ?? context.definingUnit.file.path;
    return !isGeneratedDartFile(unitPath) && isPageFile(unitPath);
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

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (!_isInPages) return;

    final element = node.constructorName.type.element;
    if (element is! ClassElement) return;
    if (!AvoidViewModelPropDrilling._isWidgetClass(element)) return;

    final targetUri = element.library.uri;
    final currentPackage = _currentPackageName;
    if (targetUri.scheme == 'package' &&
        currentPackage != null &&
        targetUri.pathSegments.isNotEmpty &&
        targetUri.pathSegments.first != currentPackage) {
      return;
    }

    // Only flag feature-scoped widgets declared inside `pages/` or `screens/`.
    // Shared widgets in `ui/widgets/` MUST remain decoupled and prop-driven.
    if (!isPageLibraryUri(targetUri)) return;

    final localVarViewModels = _collectLocalViewModelDerivedVariables(node);
    final countsByViewModel = <String, int>{};

    for (final argument in node.argumentList.arguments) {
      if (argument is NamedArgument) {
        final argName = argument.name.lexeme;
        if ((argName == 'builder' || argName.endsWith('Builder')) &&
            argument.argumentExpression is FunctionExpression) {
          continue;
        }
      }

      final referencedViewModels = _collectReferencedViewModels(
        argument.argumentExpression,
        localVarViewModels,
      );
      for (final viewModelName in referencedViewModels) {
        countsByViewModel[viewModelName] = (countsByViewModel[viewModelName] ?? 0) + 1;
      }
    }

    final widgetName = element.name ?? node.constructorName.type.name.lexeme;
    for (final entry in countsByViewModel.entries) {
      if (entry.value >= AvoidViewModelPropDrilling.minDrilledArguments) {
        rule.reportAtNode(
          node.constructorName,
          arguments: [entry.value.toString(), entry.key, widgetName],
        );
        return;
      }
    }
  }

  Map<Element, Set<String>> _collectLocalViewModelDerivedVariables(
    InstanceCreationExpression node,
  ) {
    final enclosingBody = node.thisOrAncestorOfType<FunctionBody>();
    if (enclosingBody == null) return const {};

    final collector = _LocalDerivedVariableCollector(_providerReadMethods);
    enclosingBody.accept(collector);
    return collector.localVarViewModels;
  }

  Set<String> _collectReferencedViewModels(
    Expression expression,
    Map<Element, Set<String>> localVarViewModels,
  ) {
    final collector = _ViewModelReferenceCollector(_providerReadMethods, localVarViewModels);
    expression.accept(collector);
    return collector.viewModelNames;
  }
}

class _LocalDerivedVariableCollector extends RecursiveAstVisitor<void> {
  final Set<String> providerReadMethods;
  final Map<Element, Set<String>> localVarViewModels = <Element, Set<String>>{};

  _LocalDerivedVariableCollector(this.providerReadMethods);

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    final initializer = node.initializer;
    final element = node.declaredFragment?.element;
    if (initializer != null && element != null) {
      final collector = _ViewModelReferenceCollector(providerReadMethods, localVarViewModels);
      initializer.accept(collector);
      if (collector.viewModelNames.isNotEmpty) {
        localVarViewModels[element] = Set<String>.of(collector.viewModelNames);
      }
    }
    super.visitVariableDeclaration(node);
  }

  @override
  void visitPatternVariableDeclaration(PatternVariableDeclaration node) {
    final collector = _ViewModelReferenceCollector(providerReadMethods, localVarViewModels);
    node.expression.accept(collector);
    if (collector.viewModelNames.isNotEmpty) {
      final patternCollector = _DeclaredPatternVariableCollector();
      node.pattern.accept(patternCollector);
      for (final element in patternCollector.elements) {
        localVarViewModels[element] = Set<String>.of(collector.viewModelNames);
      }
    }
    super.visitPatternVariableDeclaration(node);
  }
}

class _DeclaredPatternVariableCollector extends RecursiveAstVisitor<void> {
  final List<Element> elements = <Element>[];

  @override
  void visitDeclaredVariablePattern(DeclaredVariablePattern node) {
    final element = node.declaredFragment?.element;
    if (element != null) {
      elements.add(element);
    }
    super.visitDeclaredVariablePattern(node);
  }
}

class _ViewModelReferenceCollector extends RecursiveAstVisitor<void> {
  final Set<String> providerReadMethods;
  final Map<Element, Set<String>> localVarViewModels;
  final Set<String> viewModelNames = <String>{};

  _ViewModelReferenceCollector(this.providerReadMethods, this.localVarViewModels);

  void _recordIfViewModel(DartType? type) {
    final name = AvoidViewModelPropDrilling._viewModelNameFromType(type);
    if (name != null) {
      viewModelNames.add(name);
    }
  }

  static bool _isProviderTarget(Expression? target) {
    return target is SimpleIdentifier && target.name == 'Provider';
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    // Do not recurse into nested Widget constructor calls (e.g., layout slots
    // like `header: _Header(title: viewModel.title)`). Each nested widget is
    // evaluated independently by the outer visitor.
    final element = node.constructorName.type.element;
    if (element is ClassElement && AvoidViewModelPropDrilling._isWidgetClass(element)) {
      return;
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    _recordIfViewModel(node.staticType);
    final element = node.element;
    if (element != null) {
      final derivedFrom = localVarViewModels[element];
      if (derivedFrom != null) {
        viewModelNames.addAll(derivedFrom);
      }
    }
    super.visitSimpleIdentifier(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    _recordIfViewModel(node.prefix.staticType);
    super.visitPrefixedIdentifier(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    _recordIfViewModel(node.realTarget.staticType);
    super.visitPropertyAccess(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    _recordIfViewModel(node.realTarget?.staticType);
    _recordIfViewModel(node.staticType);

    final methodName = node.methodName.name;
    if (providerReadMethods.contains(methodName) ||
        (methodName == 'of' && _isProviderTarget(node.realTarget))) {
      final typeArgs = node.typeArguments?.arguments;
      if (typeArgs != null && typeArgs.isNotEmpty) {
        _recordIfViewModel(typeArgs.first.type);
      }
    }

    super.visitMethodInvocation(node);
  }
}
