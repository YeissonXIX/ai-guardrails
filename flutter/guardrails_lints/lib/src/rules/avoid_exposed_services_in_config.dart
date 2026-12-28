import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../utils/target_layer_path.dart';

enum _ExposedTypeKind {
  service,
  concreteRepository,
  infrastructure,
}

class _ForbiddenExposure {
  final String typeName;
  final _ExposedTypeKind kind;

  const _ForbiddenExposure(this.typeName, this.kind);
}

/// Enforces that classes inside `config/` encapsulate data-layer services,
/// concrete repository implementations, and raw infrastructure clients
/// (HTTP clients, databases, local storage) instead of exposing them publicly.
class AvoidExposedServicesInConfig extends AnalysisRule {
  static const LintCode code = LintCode(
    'avoid_exposed_services_in_config',
    '{0}',
    correctionMessage: '{1}',
    severity: DiagnosticSeverity.WARNING,
  );

  static const Set<String> _infrastructureExactNames = {
    'Database',
    'Dio',
    'SharedPreferences',
    'SQLiteProvider',
  };

  AvoidExposedServicesInConfig()
    : super(
        name: code.lowerCaseName,
        description:
            "Disallows publicly exposing '*Service' classes, concrete data "
            "repositories, or raw infrastructure clients/storage from 'config/'.",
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

  static _ForbiddenExposure? _findForbiddenExposure(DartType? type) {
    if (type == null || type is InvalidType) return null;

    if (type is InterfaceType) {
      final element = type.element;
      if (element is ClassElement && element is! EnumElement) {
        final name = element.name;
        final uri = element.library.uri;
        if (name != null) {
          if (isServiceLibraryUri(uri) || name.endsWith('Service')) {
            return _ForbiddenExposure(name, _ExposedTypeKind.service);
          }
          if (isDataRepositoryLibraryUri(uri)) {
            return _ForbiddenExposure(
              name,
              _ExposedTypeKind.concreteRepository,
            );
          }
          if (isConfigInfrastructureLibraryUri(uri) ||
              _infrastructureExactNames.contains(name) ||
              name.endsWith('ApiClient') ||
              name.endsWith('HttpClient')) {
            return _ForbiddenExposure(name, _ExposedTypeKind.infrastructure);
          }
        }
      }

      for (final typeArg in type.typeArguments) {
        final nested = _findForbiddenExposure(typeArg);
        if (nested != null) return nested;
      }
    }

    if (type is RecordType) {
      for (final field in type.positionalFields) {
        final nested = _findForbiddenExposure(field.type);
        if (nested != null) return nested;
      }
      for (final field in type.namedFields) {
        final nested = _findForbiddenExposure(field.type);
        if (nested != null) return nested;
      }
    }

    if (type is FunctionType) {
      final returnNested = _findForbiddenExposure(type.returnType);
      if (returnNested != null) return returnNested;
      for (final param in type.formalParameters) {
        final nested = _findForbiddenExposure(param.type);
        if (nested != null) return nested;
      }
    }

    return null;
  }

  static List<String> _messagesFor(
    String className,
    _ForbiddenExposure exposure,
  ) {
    return switch (exposure.kind) {
      _ExposedTypeKind.service => [
        "Config class '$className' must not publicly expose service '${exposure.typeName}'.",
        "Keep '${exposure.typeName}' local inside 'create(...)' and expose a 'domain/repositories/' interface instead.",
      ],
      _ExposedTypeKind.concreteRepository => [
        "Config class '$className' must not publicly expose concrete repository '${exposure.typeName}'.",
        "Type this member using its 'domain/repositories/' interface instead of the concrete implementation.",
      ],
      _ExposedTypeKind.infrastructure => [
        "Config class '$className' must not publicly expose infrastructure type '${exposure.typeName}'.",
        "Keep '${exposure.typeName}' private (if needed for 'dispose()') or local inside 'create(...)'.",
      ],
    };
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final AvoidExposedServicesInConfig rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final unitPath =
        context.currentUnit?.file.path ?? context.definingUnit.file.path;
    if (isGeneratedDartFile(unitPath) || !isConfigFile(unitPath)) return;

    final className = node.namePart.typeName.lexeme;
    final members = switch (node.body) {
      BlockClassBody(:final members) => members,
      _ => const <ClassMember>[],
    };

    for (final member in members) {
      if (member is FieldDeclaration && !member.isStatic) {
        for (final variable in member.fields.variables) {
          if (variable.name.lexeme.startsWith('_')) continue;

          final fieldType = variable.declaredFragment?.element.type;
          final exposure = AvoidExposedServicesInConfig._findForbiddenExposure(
            fieldType,
          );
          if (exposure != null) {
            rule.reportAtToken(
              variable.name,
              arguments: AvoidExposedServicesInConfig._messagesFor(
                className,
                exposure,
              ),
            );
          }
        }
      } else if (member is MethodDeclaration &&
          !member.isStatic &&
          member.isGetter) {
        if (member.name.lexeme.startsWith('_')) continue;

        final returnType = member.declaredFragment?.element.returnType;
        final exposure = AvoidExposedServicesInConfig._findForbiddenExposure(
          returnType,
        );
        if (exposure != null) {
          rule.reportAtToken(
            member.name,
            arguments: AvoidExposedServicesInConfig._messagesFor(
              className,
              exposure,
            ),
          );
        }
      }
    }
  }
}
