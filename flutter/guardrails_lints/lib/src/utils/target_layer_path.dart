const Set<String> _serviceDirectories = {'services'};

const Set<String> _repositoryAndUseCaseDirectories = {'repositories', 'use_cases'};

const Set<String> _serviceExcludedSubfolders = {
  'models',
  'mappers',
  'dto',
  'dtos',
  'request',
  'requests',
  'response',
  'responses',
};

const Set<String> _requestOnlyDirectories = {'request', 'requests'};

const Set<String> _responseOnlyDirectories = {'response', 'responses'};

const Set<String> _serviceModelDirectories = {
  'models',
  'request',
  'requests',
  'response',
  'responses',
};

const Set<String> _domainModelDirectories = {'models', 'entities', 'domain'};

const Set<String> _dataLayerDirectories = {'data', 'services'};

const Set<String> _forbiddenDomainImportDirectories = {
  'data',
  'services',
  'mappers',
  'dto',
  'dtos',
  'request',
  'requests',
  'response',
  'responses',
};

const Set<String> _forbiddenUtilsLayerDirectories = {
  'domain',
  'data',
  'services',
  'repositories',
  'use_cases',
  'rules',
  'mappers',
  'models',
  'entities',
  'dto',
  'dtos',
  'request',
  'requests',
  'response',
  'responses',
  'pages',
  'ui',
  'helpers',
  'screens',
  'features',
  'presentation',
  'widgets',
  'view_models',
  'viewmodels',
};

const Set<String> _serviceLocatorPackages = {'get_it', 'kiwi', 'injectable'};

const Set<String> _configAllowedConsumerDirectories = {'config', 'router', 'routing'};

const Set<String> _uiLayerDirectories = {
  'ui',
  'pages',
  'screens',
  'widgets',
  'helpers',
  'presentation',
  'viewmodels',
  'view_models',
};

const Set<String> _uiSubfolderDirectories = {
  'pages',
  'screens',
  'widgets',
  'helpers',
  'viewmodels',
  'view_models',
};

const Set<String> _pageDirectories = {'pages', 'screens'};

const Set<String> _nonUiOwnerDirectories = {
  'data',
  'domain',
  'services',
  'repositories',
  'use_cases',
  'mappers',
  'models',
  'entities',
  'dto',
  'dtos',
  'request',
  'requests',
  'response',
  'responses',
  'theme',
  'router',
  'routing',
  'config',
  'utils',
};

const Set<String> _forbiddenThemeLayerDirectories = {
  'domain',
  'data',
  'services',
  'repositories',
  'use_cases',
  'rules',
  'mappers',
  'models',
  'entities',
  'dto',
  'dtos',
  'request',
  'requests',
  'response',
  'responses',
  'router',
  'routing',
  'ui',
  'pages',
  'screens',
  'presentation',
  'widgets',
  'helpers',
  'viewmodels',
  'view_models',
};

const Set<String> _forbiddenSharedWidgetDirectories = {
  'pages',
  'screens',
  'viewmodels',
  'view_models',
  'repositories',
  'use_cases',
};

const Set<String> _strictDomainModelDirectories = {'models', 'entities'};

const Set<String> _forbiddenUtilsExternalIoPackages = {
  // HTTP / networking
  'dio',
  'dio_cache_interceptor',
  'http',
  'chopper',
  'retrofit',
  'graphql',
  'graphql_flutter',
  'web_socket_channel',
  // Local storage / databases
  'sqflite',
  'sqflite_common',
  'sqflite_common_ffi',
  'shared_preferences',
  'flutter_secure_storage',
  'hive',
  'hive_flutter',
  'isar',
  'drift',
  'objectbox',
  'path_provider',
  // Telemetry / backend / platform SDK wrappers
  'sentry',
  'sentry_flutter',
  'firebase_core',
  'firebase_auth',
  'cloud_firestore',
  'supabase',
  'supabase_flutter',
  'geolocator',
  'file_saver',
  'share_plus',
};

List<String> _libScopedDirectorySegments(String filePath) {
  final segments = filePath.split(RegExp(r'[/\\]'));
  if (segments.length < 2) return const [];

  final directorySegments = segments.sublist(0, segments.length - 1);
  final libIndex = directorySegments.lastIndexOf('lib');
  return libIndex >= 0 ? directorySegments.sublist(libIndex + 1) : directorySegments;
}

/// Returns `true` if [filePath] is a generated Dart file (`.g.dart`,
/// `.freezed.dart`).
bool isGeneratedDartFile(String filePath) {
  return filePath.endsWith('.g.dart') || filePath.endsWith('.freezed.dart');
}

/// Returns `true` if [filePath] is inside a `services` directory under `lib/`,
/// excluding `models/`, `mappers/`, `request/`/`requests/`, and
/// `response/`/`responses/` subfolders.
bool isServiceFile(String filePath) {
  final scopedSegments = _libScopedDirectorySegments(filePath);
  if (scopedSegments.isEmpty) return false;

  if (scopedSegments.any(_serviceExcludedSubfolders.contains)) {
    return false;
  }

  return scopedSegments.any(_serviceDirectories.contains);
}

/// Returns `true` if [filePath] is inside a `repositories` or `use_cases`
/// directory under `lib/`, excluding model/mapper subfolders.
bool isRepositoryOrUseCaseFile(String filePath) {
  final scopedSegments = _libScopedDirectorySegments(filePath);
  if (scopedSegments.isEmpty) return false;

  if (scopedSegments.any(_serviceExcludedSubfolders.contains)) {
    return false;
  }

  return scopedSegments.any(_repositoryAndUseCaseDirectories.contains);
}

/// Returns `true` if [filePath] is inside a `repositories` directory that is
/// NOT under `domain/` (i.e., concrete repository implementations in
/// `data/repositories/`).
bool isDataRepositoryFile(String filePath) {
  final scopedSegments = _libScopedDirectorySegments(filePath);
  if (scopedSegments.isEmpty) return false;

  if (scopedSegments.any(_serviceExcludedSubfolders.contains)) {
    return false;
  }

  return scopedSegments.contains('repositories') && !scopedSegments.contains('domain');
}

/// Returns `true` if [filePath] is inside `domain/repositories/` under `lib/`.
bool isDomainRepositoryFile(String filePath) {
  final scopedSegments = _libScopedDirectorySegments(filePath);
  if (scopedSegments.isEmpty) return false;

  return scopedSegments.contains('domain') && scopedSegments.contains('repositories');
}

/// Returns `true` if [filePath] is anywhere inside `domain/` under `lib/`.
bool isDomainFile(String filePath) {
  final scopedSegments = _libScopedDirectorySegments(filePath);
  if (scopedSegments.isEmpty) return false;

  return scopedSegments.contains('domain');
}

/// Returns `true` if [filePath] is inside `domain/models/` (or `entities/` or
/// a non-data `models/` folder) under `lib/`.
bool isDomainModelFile(String filePath) {
  final scopedSegments = _libScopedDirectorySegments(filePath);
  if (scopedSegments.isEmpty) return false;

  if (scopedSegments.any(_dataLayerDirectories.contains)) {
    return false;
  }

  return scopedSegments.contains('models') || scopedSegments.contains('entities');
}

/// Returns `true` if [filePath] is inside `domain/rules/` under `lib/`.
bool isDomainRuleFile(String filePath) {
  final scopedSegments = _libScopedDirectorySegments(filePath);
  if (scopedSegments.isEmpty) return false;

  return scopedSegments.contains('domain') && scopedSegments.contains('rules');
}

/// Returns `true` if [filePath] is inside `use_cases/` under `lib/`.
bool isUseCaseFile(String filePath) {
  final scopedSegments = _libScopedDirectorySegments(filePath);
  if (scopedSegments.isEmpty) return false;

  return scopedSegments.contains('use_cases');
}

/// Returns `true` if [filePath] is inside `mappers/` under `lib/`.
bool isMapperFile(String filePath) {
  final scopedSegments = _libScopedDirectorySegments(filePath);
  if (scopedSegments.isEmpty) return false;

  return scopedSegments.contains('mappers');
}

/// Returns `true` if [filePath] is inside a `services`, `repositories`, or
/// `use_cases` directory under `lib/`, excluding model and mapper subfolders.
bool isTargetLayerFile(String filePath) {
  return isServiceFile(filePath) || isRepositoryOrUseCaseFile(filePath);
}

/// Returns `true` if [filePath] is inside `services/.../models/`, `request/`,
/// `requests/`, `response/`, or `responses/` under `lib/`.
bool isServiceModelFile(String filePath) {
  final scopedSegments = _libScopedDirectorySegments(filePath);
  if (scopedSegments.isEmpty) return false;

  if (scopedSegments.any(_requestOnlyDirectories.contains) ||
      scopedSegments.any(_responseOnlyDirectories.contains)) {
    return true;
  }

  return scopedSegments.any(_serviceDirectories.contains) && scopedSegments.contains('models');
}

/// Returns `true` if [filePath] is inside a dedicated `request/` or `requests/`
/// folder under `lib/`.
bool isRequestOnlyDirectoryFile(String filePath) {
  final scopedSegments = _libScopedDirectorySegments(filePath);
  if (scopedSegments.isEmpty) return false;

  return scopedSegments.any(_requestOnlyDirectories.contains);
}

/// Returns `true` if [filePath] is inside a dedicated `response/` or
/// `responses/` folder under `lib/`.
bool isResponseOnlyDirectoryFile(String filePath) {
  final scopedSegments = _libScopedDirectorySegments(filePath);
  if (scopedSegments.isEmpty) return false;

  return scopedSegments.any(_responseOnlyDirectories.contains);
}

/// Returns `true` if [uri] points to a domain model file (inside `domain/models/`,
/// `entities/`, or a `models/` directory that is NOT under `data/` or
/// `services/`).
bool isDomainModelLibraryUri(Uri uri) {
  final segments = uri.pathSegments;
  if (segments.length < 2) return false;

  final directorySegments = segments.sublist(0, segments.length - 1);

  if (directorySegments.any(_dataLayerDirectories.contains)) {
    return false;
  }

  if (directorySegments.contains('repositories') ||
      directorySegments.contains('rules') ||
      directorySegments.contains('use_cases')) {
    return false;
  }

  return directorySegments.any(_domainModelDirectories.contains);
}

/// Returns `true` if [uri] points to a service model file (`*Response` or
/// `*Request`) under `services/.../models/`, `request/`/`requests/`, or
/// `response/`/`responses/`.
bool isServiceModelLibraryUri(Uri uri) {
  final segments = uri.pathSegments;
  if (segments.length < 2) return false;

  final directorySegments = segments.sublist(0, segments.length - 1);

  if (directorySegments.any(_requestOnlyDirectories.contains) ||
      directorySegments.any(_responseOnlyDirectories.contains)) {
    return true;
  }

  return directorySegments.any(_serviceDirectories.contains) &&
      directorySegments.any(_serviceModelDirectories.contains);
}

/// Returns `true` if [uri] points to a file inside a `use_cases/` folder.
bool isUseCaseLibraryUri(Uri uri) {
  final segments = uri.pathSegments;
  if (segments.length < 2) return false;

  final directorySegments = segments.sublist(0, segments.length - 1);
  return directorySegments.contains('use_cases');
}

/// Returns `true` if [className] follows the ViewModel / Coordinator naming
/// convention.
bool isViewModelClassName(String className) {
  return className.endsWith('ViewModel') || className.endsWith('Coordinator');
}

/// Returns `true` if [uri] points to a file inside a `repositories/` folder.
bool isRepositoryLibraryUri(Uri uri) {
  final segments = uri.pathSegments;
  if (segments.length < 2) return false;

  final directorySegments = segments.sublist(0, segments.length - 1);
  return directorySegments.contains('repositories');
}

/// Returns `true` if [uri] points to a service implementation under `services/`
/// (excluding `models/` and `mappers/`).
bool isServiceLibraryUri(Uri uri) {
  final segments = uri.pathSegments;
  if (segments.length < 2) return false;

  final directorySegments = segments.sublist(0, segments.length - 1);
  if (directorySegments.any(_serviceExcludedSubfolders.contains)) {
    return false;
  }

  return directorySegments.contains('services');
}

/// Returns `true` if an import/export [uriString] references `package:flutter/`
/// or a data/infrastructure layer folder forbidden inside `domain/`.
bool isForbiddenDomainImportUri(String uriString) {
  if (uriString.startsWith('package:flutter/')) return true;

  final parsed = Uri.tryParse(uriString);
  if (parsed == null) return false;

  final segments = parsed.pathSegments;
  if (segments.length < 2) return false;

  final directorySegments = segments.sublist(0, segments.length - 1);
  return directorySegments.any(_forbiddenDomainImportDirectories.contains);
}

/// Returns `true` if [filePath] is inside a `utils/` directory under `lib/`.
bool isUtilsFile(String filePath) {
  final scopedSegments = _libScopedDirectorySegments(filePath);
  if (scopedSegments.isEmpty) return false;

  return scopedSegments.contains('utils');
}

/// Returns `true` if an import/export [uriString] inside `utils/` references
/// an app layer directory (`domain/`, `data/`, `services/`, `repositories/`,
/// `pages/`, `ui/`, `widgets/`, etc.) within the same project.
bool isForbiddenUtilsLayerImportUri(String uriString, {String? currentPackageName}) {
  if (uriString.startsWith('dart:')) return false;

  final parsed = Uri.tryParse(uriString);
  if (parsed == null) return false;

  final segments = parsed.pathSegments;
  if (segments.length < 2) return false;

  if (parsed.scheme == 'package') {
    if (currentPackageName != null && segments.first != currentPackageName) {
      return false;
    }
    final directorySegments = segments.sublist(1, segments.length - 1);
    return _hasForbiddenUtilsSegments(directorySegments, isRelative: false);
  }

  final directorySegments = segments.sublist(0, segments.length - 1);
  return _hasForbiddenUtilsSegments(directorySegments, isRelative: true);
}

bool _hasForbiddenUtilsSegments(List<String> directorySegments, {required bool isRelative}) {
  final matched = directorySegments.where(_forbiddenUtilsLayerDirectories.contains).toSet();
  if (matched.isEmpty) return false;

  // Allow `utils/helpers/...` (or downward relative `helpers/...` inside `utils/`).
  if (matched.length == 1 && matched.contains('helpers')) {
    if (isRelative) {
      return directorySegments.contains('..');
    }
    return !directorySegments.contains('utils');
  }

  return true;
}

/// Returns `true` if an import/export [uriString] inside `utils/` references
/// `dart:io` or an external I/O, networking, database, or platform SDK package.
bool isForbiddenUtilsExternalIoUri(String uriString) {
  if (uriString == 'dart:io') return true;

  final parsed = Uri.tryParse(uriString);
  if (parsed == null || parsed.scheme != 'package') return false;

  final segments = parsed.pathSegments;
  if (segments.isEmpty) return false;

  return _forbiddenUtilsExternalIoPackages.contains(segments.first);
}

/// Returns `true` if [filePath] is inside a `config/` directory under `lib/`.
bool isConfigFile(String filePath) {
  final scopedSegments = _libScopedDirectorySegments(filePath);
  if (scopedSegments.isEmpty) return false;

  return scopedSegments.contains('config');
}

/// Returns `true` if [filePath] is allowed to import files from `config/`
/// (top-level `lib/*.dart` entrypoints such as `main.dart`/`app.dart`, sibling
/// files in `config/`, or routing files in `router/`).
bool isConfigConsumerAllowedFile(String filePath) {
  final scopedSegments = _libScopedDirectorySegments(filePath);
  if (scopedSegments.isEmpty) return true;

  return scopedSegments.any(_configAllowedConsumerDirectories.contains);
}

/// Returns `true` if an import/export [uriString] references a file inside
/// `config/` within the same project.
bool isConfigImportUri(String uriString, {String? currentPackageName}) {
  if (uriString.startsWith('dart:')) return false;

  final parsed = Uri.tryParse(uriString);
  if (parsed == null) return false;

  final segments = parsed.pathSegments;
  if (segments.length < 2) return false;

  if (parsed.scheme == 'package') {
    if (currentPackageName != null && segments.first != currentPackageName) {
      return false;
    }
    final directorySegments = segments.sublist(1, segments.length - 1);
    return directorySegments.contains('config');
  }

  final directorySegments = segments.sublist(0, segments.length - 1);
  return directorySegments.contains('config');
}

/// Returns `true` if [uri] points to a concrete repository implementation
/// inside `repositories/` that is NOT under `domain/`.
bool isDataRepositoryLibraryUri(Uri uri) {
  final segments = uri.pathSegments;
  if (segments.length < 2) return false;

  final directorySegments = segments.sublist(0, segments.length - 1);
  if (directorySegments.any(_serviceExcludedSubfolders.contains)) {
    return false;
  }

  return directorySegments.contains('repositories') && !directorySegments.contains('domain');
}

/// Returns `true` if [uri] points to `dart:io` or an external networking,
/// database, storage, or platform SDK package that should not be publicly
/// exposed by `config/`.
bool isConfigInfrastructureLibraryUri(Uri uri) {
  if (uri.scheme == 'dart' && uri.path == 'io') return true;
  if (uri.scheme != 'package' || uri.pathSegments.isEmpty) return false;

  return _forbiddenUtilsExternalIoPackages.contains(uri.pathSegments.first);
}

/// Returns `true` if an import/export [uriString] references a third-party
/// service locator package (`get_it`, `kiwi`, `injectable`).
bool isServiceLocatorPackageUri(String uriString) {
  final parsed = Uri.tryParse(uriString);
  if (parsed == null || parsed.scheme != 'package') return false;

  final segments = parsed.pathSegments;
  if (segments.isEmpty) return false;

  return _serviceLocatorPackages.contains(segments.first);
}

/// Returns `true` if [filePath] is inside a `router/` or `routing/` directory
/// under `lib/`.
bool isRouterFile(String filePath) {
  final scopedSegments = _libScopedDirectorySegments(filePath);
  if (scopedSegments.isEmpty) return false;

  return scopedSegments.contains('router') || scopedSegments.contains('routing');
}

/// Returns `true` if an import/export [uriString] inside `router/` references
/// `data/`, `services/`, or concrete (non-domain) `repositories/` within the
/// same project.
bool isForbiddenRouterDataImportUri(String uriString, {String? currentPackageName}) {
  if (uriString.startsWith('dart:')) return false;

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
  } else {
    directorySegments = segments.sublist(0, segments.length - 1);
  }

  if (directorySegments.contains('data') || directorySegments.contains('services')) {
    return true;
  }

  return directorySegments.contains('repositories') && !directorySegments.contains('domain');
}

/// Returns `true` if [filePath] is inside a `theme/` directory under `lib/`.
bool isThemeFile(String filePath) {
  final scopedSegments = _libScopedDirectorySegments(filePath);
  if (scopedSegments.isEmpty) return false;

  return scopedSegments.contains('theme');
}

/// Returns `true` if [filePath] is inside a presentation/UI directory
/// (`ui/`, `pages/`, `screens/`, `widgets/`, `helpers/`, `presentation/`,
/// `viewmodels/`, `view_models/`) under `lib/` and not nested inside a non-UI
/// layer.
bool isUiLayerFile(String filePath) {
  final scopedSegments = _libScopedDirectorySegments(filePath);
  if (scopedSegments.isEmpty) return false;

  if (scopedSegments.any(_nonUiOwnerDirectories.contains)) {
    return false;
  }

  return scopedSegments.any(_uiLayerDirectories.contains);
}

/// Returns `true` if [filePath] is inside `pages/` or `screens/` under `lib/`.
bool isPageFile(String filePath) {
  final scopedSegments = _libScopedDirectorySegments(filePath);
  if (scopedSegments.isEmpty) return false;

  return scopedSegments.any(_pageDirectories.contains);
}

/// Returns `true` if [filePath] is inside a top-level shared `widgets/`
/// directory (not scoped inside `pages/` or `screens/`).
bool isSharedWidgetFile(String filePath) {
  final scopedSegments = _libScopedDirectorySegments(filePath);
  if (scopedSegments.isEmpty) return false;

  if (scopedSegments.any(_pageDirectories.contains) ||
      scopedSegments.any(_nonUiOwnerDirectories.contains)) {
    return false;
  }

  return scopedSegments.contains('widgets');
}

/// Returns `true` if [filePath]'s basename follows the ViewModel / Coordinator
/// file naming convention (`*_view_model.dart`, `*_viewmodel.dart`,
/// `*_coordinator.dart`).
bool isViewModelFile(String filePath) {
  final segments = filePath.split(RegExp(r'[/\\]'));
  if (segments.isEmpty) return false;
  final fileName = segments.last;
  return fileName.endsWith('_view_model.dart') ||
      fileName.endsWith('_viewmodel.dart') ||
      fileName.endsWith('_coordinator.dart');
}

/// Returns `true` if [className] follows the Page naming convention.
bool isPageClassName(String className) {
  return className.endsWith('Page');
}

/// Returns `true` if [uri] points strictly to a domain model file inside
/// `models/` or `entities/` (not under `data/`, `services/`, `repositories/`,
/// `rules/`, or `use_cases/`).
bool isStrictDomainModelLibraryUri(Uri uri) {
  final segments = uri.pathSegments;
  if (segments.length < 2) return false;

  final directorySegments = segments.sublist(0, segments.length - 1);

  if (directorySegments.any(_dataLayerDirectories.contains)) {
    return false;
  }

  if (directorySegments.contains('repositories') ||
      directorySegments.contains('rules') ||
      directorySegments.contains('use_cases')) {
    return false;
  }

  return directorySegments.any(_strictDomainModelDirectories.contains);
}

List<String>? _sameProjectImportDirectorySegments(String uriString, {String? currentPackageName}) {
  if (uriString.startsWith('dart:')) return null;

  final parsed = Uri.tryParse(uriString);
  if (parsed == null) return null;

  final segments = parsed.pathSegments;
  if (segments.length < 2) return null;

  if (parsed.scheme == 'package') {
    if (currentPackageName != null && segments.first != currentPackageName) {
      return null;
    }
    return segments.sublist(1, segments.length - 1);
  }

  return segments.sublist(0, segments.length - 1);
}

/// Returns `true` if an import/export [uriString] inside `pages/` or `widgets/`
/// references `data/`, `services/`, `mappers/`, `dto/`/`dtos/`,
/// `request/`/`requests/`, `response/`/`responses/`, or concrete (non-domain)
/// `repositories/`.
bool isForbiddenUiDataImportUri(String uriString, {String? currentPackageName}) {
  final directorySegments = _sameProjectImportDirectorySegments(
    uriString,
    currentPackageName: currentPackageName,
  );
  if (directorySegments == null) return false;

  if (directorySegments.any(_forbiddenDomainImportDirectories.contains)) {
    return true;
  }

  return directorySegments.contains('repositories') && !directorySegments.contains('domain');
}

/// Returns `true` if an import/export [uriString] inside `theme/` references
/// another application layer (excluding `config/`, which is already covered by
/// `avoid_config_in_app_layers`, and allowing `utils/` and sibling `theme/`).
bool isForbiddenThemeLayerImportUri(String uriString, {String? currentPackageName}) {
  final directorySegments = _sameProjectImportDirectorySegments(
    uriString,
    currentPackageName: currentPackageName,
  );
  if (directorySegments == null) return false;

  final matched = directorySegments.where(_forbiddenThemeLayerDirectories.contains).toSet();
  if (matched.isEmpty) return false;

  // Allow `theme/helpers/...`, `utils/helpers/...`, and downward relative `helpers/...` inside `theme/`.
  if (matched.length == 1 && matched.contains('helpers')) {
    final parsed = Uri.tryParse(uriString);
    if (parsed != null && parsed.scheme.isEmpty) {
      return directorySegments.contains('..') &&
          !directorySegments.contains('theme') &&
          !directorySegments.contains('utils');
    }
    return !directorySegments.contains('theme') && !directorySegments.contains('utils');
  }

  return true;
}

/// Returns `true` if an import/export [uriString] inside shared top-level
/// `widgets/` references feature-coupled directories (`pages/`, `screens/`,
/// `viewmodels/`, `repositories/`, `use_cases/`) or a `*_view_model.dart` file.
bool isForbiddenSharedWidgetImportUri(String uriString, {String? currentPackageName}) {
  final directorySegments = _sameProjectImportDirectorySegments(
    uriString,
    currentPackageName: currentPackageName,
  );
  if (directorySegments == null) return false;

  if (directorySegments.any(_forbiddenSharedWidgetDirectories.contains)) {
    return true;
  }

  final parsed = Uri.tryParse(uriString);
  if (parsed == null || parsed.pathSegments.isEmpty) return false;
  return isViewModelFile(parsed.pathSegments.last);
}

/// Returns the first UI subfolder segment (`pages`, `screens`, `widgets`,
/// `helpers`, `viewmodels`, `view_models`) under `lib/` that is NOT nested
/// inside a `ui/` directory (ignoring files owned by non-UI layers such as
/// `utils/helpers/`, `data/`, `domain/`, `theme/`, etc.), or `null` if valid.
String? findMisplacedUiSubfolder(String filePath) {
  final scopedSegments = _libScopedDirectorySegments(filePath);
  if (scopedSegments.isEmpty) return null;

  for (final segment in scopedSegments) {
    if (segment == 'ui' || _nonUiOwnerDirectories.contains(segment)) {
      return null;
    }
    if (_uiSubfolderDirectories.contains(segment)) {
      return segment;
    }
  }

  return null;
}

/// Returns `true` if [uri] points to a file inside `pages/` or `screens/`.
bool isPageLibraryUri(Uri uri) {
  final segments = uri.pathSegments;
  if (segments.length < 2) return false;

  final directorySegments = segments.sublist(0, segments.length - 1);
  return directorySegments.any(_pageDirectories.contains);
}
