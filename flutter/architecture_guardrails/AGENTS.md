## Flutter Project Structure & Verification

### Folder Layout (`lib/`)

- **Respect existing project layouts:** If the project already organizes code by module or feature (e.g., `lib/modules/<module>/...` or `lib/features/<feature>/...`), follow that layout and place `domain/`, `data/`, and `ui/` inside the corresponding module while keeping shared primitives (`config/`, `router/`, `theme/`, `utils/`, shared `ui/widgets/`, `ui/helpers/`, or `models/`) at the root of `lib/`.
- **Always nest presentation folders under `ui/`:** Never leave `pages/`, `screens/`, `widgets/`, `helpers/`, or `viewmodels/` outside `ui/` (either at `lib/` root or inside any module/feature). Always organize them under `ui/pages/`, `ui/widgets/`, and `ui/helpers/`, migrating legacy sibling folders into `ui/` when refactoring.
- **Default layout for new projects (create folders on demand — never create empty unused layers like `domain/use_cases/` or `domain/rules/` until needed):**

```text
lib/
├── config/              # AppEnvironment & AppDependencies (composition root)
├── router/              # AppRoutes & AppRouter (go_router + route-scoped Providers)
├── theme/               # Design tokens & Material 3 AppTheme
├── utils/               # Pure, domain-agnostic utilities & Result<T> (result.dart)
├── domain/
│   ├── models/          # Pure immutable entities & enhanced enums
│   ├── repositories/    # abstract interface class *Repository contracts
│   ├── rules/           # Pure synchronous *Rules classes (only when warranted)
│   └── use_cases/       # Stateless *UseCase classes (multi-step/multi-repo workflows)
├── data/
│   ├── repositories/    # Concrete SSOT *Repository implementations
│   └── services/
│       ├── models/      # *Response / *Request DTOs
│       ├── mappers/     # Named extension mappers (*ResponseMapper / *RequestMapper)
│       └── *_service.dart
└── ui/
    ├── pages/           # <feature>/*_page.dart, *_view_model.dart, widgets/
    ├── widgets/         # Shared reusable widgets
    └── helpers/         # Shared UI helpers & domain-to-UI display extensions
```

### Verification

After finishing your Dart changes under `lib/` or `test/`, run `dart format` on the modified files and `dart analyze --fatal-warnings --format=json` to inspect both `problemMessage` and `correctionMessage` and verify all `flutter_guardrails_lints` architectural rules pass.
