## Theme & Design Tokens (`theme/`)

Material 3 design system in Flutter (`app_colors.dart`, `app_semantic_colors.dart`, `app_spacing.dart`, `app_typography.dart`, `app_theme.dart`). Follows `core/ui/AGENTS.md`.

- **Dart token namespaces:** Declare `AppColors`, `AppSpacing`, `AppRadius`, `AppTypography`, and `AppTheme` as `abstract final class`es, with private raw hex values in `app_colors.dart` exposing `lightColorScheme` and `darkColorScheme`.
- **Material 3 `ThemeExtension` & colorless `TextTheme`:** Put custom semantic tokens outside `ColorScheme` in a `ThemeExtension<T>` with `light`/`dark` presets; keep `AppTypography.textTheme` colorless so Material 3 adapts contrast automatically; assemble `AppTheme.light` and `AppTheme.dark` via one `_buildTheme(...)` helper and expose `BuildContext` accessors (`AppThemeContext`).
- **Consume tokens in Flutter UI:** Use `context.colorScheme`, `context.textTheme`, `context.semanticColors`, `AppSpacing`, and `AppRadius` across `ui/pages/`, `ui/widgets/`, and `ui/helpers/`.

```dart
// theme/app_semantic_colors.dart
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  static const light = AppSemanticColors(success: Color(0xFF1E7E34));
  static const dark = AppSemanticColors(success: Color(0xFF66D18B));

  final Color success;

  const AppSemanticColors({required this.success});

  @override
  AppSemanticColors copyWith({Color? success}) =>
      AppSemanticColors(success: success ?? this.success);

  @override
  AppSemanticColors lerp(AppSemanticColors? other, double t) =>
      other is! AppSemanticColors
          ? this
          : AppSemanticColors(success: Color.lerp(success, other.success, t)!);
}

// theme/app_theme.dart
abstract final class AppTheme {
  static ThemeData get light =>
      _buildTheme(AppColors.lightColorScheme, AppSemanticColors.light);

  static ThemeData get dark =>
      _buildTheme(AppColors.darkColorScheme, AppSemanticColors.dark);

  static ThemeData _buildTheme(
    ColorScheme colorScheme,
    AppSemanticColors semanticColors,
  ) => ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    textTheme: AppTypography.textTheme,
    extensions: [semanticColors],
  );
}

extension AppThemeContext on BuildContext {
  ColorScheme get colorScheme => Theme.of(this).colorScheme;
  TextTheme get textTheme => Theme.of(this).textTheme;
  AppSemanticColors get semanticColors =>
      Theme.of(this).extension<AppSemanticColors>()!;
}
```
