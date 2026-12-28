# Layered Architecture (`core/architecture/`)

Language-agnostic Clean Architecture guardrails for `domain/`, `data/`, `config/`, and `utils/`. Combine with `core/AGENTS.md` (and your framework-specific layer files).

## Dependency Direction

- **Strict inward dependencies:** `domain/` has zero dependencies on `data/`, serialization/JSON, external I/O, or UI frameworks.
- **Interface-driven boundaries:** `domain/repositories/` defines one repository contract per domain data type; `data/repositories/` provides concrete implementations.
- **Composition root (`config/`):** Keep dependency assembly at application startup using manual constructor injection (no global service locators). Split pure runtime environment configuration (loaded from env/build flags — never hardcode environment URLs in wiring or bundle secrets in committed assets) from dependency wiring, bootstrap async infrastructure once at startup, and release owned resources in an explicit cleanup/`dispose` method.

## Domain Layer (`domain/`)

- **Domain models (`domain/models/`):** Pure, immutable entities and enums shared across layers. Keep trivial 1–2 line single-model invariants (e.g., `availableCount > 0`) directly on the model. Domain enums may hold domain constants, invariants, or `tryParse` helpers, but **never** user-facing UI labels, icons, or colors.
- **Domain rules (`domain/rules/`):** Pure, synchronous, immutable business rules and calculations operating on `domain/models/`. Create a `*Rules` class **only** when logic:
  - spans **2 or more domain models** (e.g., `Foo` + `Bar`), **or**
  - involves **3+ business conditions/branches** or a multi-step calculation on a single model.
  Inject the primary model via constructor and pass secondary models/context values to methods.
- **Use cases (`domain/use_cases/`):** Optional orchestration layer for complex multi-step workflows. Create a `*UseCase` **only** when a workflow requires **4+ repository calls** (for 3 or fewer calls, invoke repositories directly from the caller/state holder). Keep use cases stateless with a single public entry point (`run`/`execute`) returning `Result<T>`, delegate pure business logic to `domain/rules/`, and never depend on another `*UseCase`.

## Data Layer (`data/`)

- **Services (`data/services/`):** Stateless wrappers around external data sources (REST APIs, databases, local storage, platform SDKs) with a many-to-many relationship to repositories. Keep services free of business logic and caching; never depend on another `*Service` (share only low-level clients such as an HTTP client or DB handle). Wrap external calls in error handling returning `Result<*Response>` (or a stream of `Result`), accept `*Request` DTOs or primitives for writes, and never accept or return `domain/models/`.
- **Service DTOs (`data/services/models/`) & Mappers (`data/services/mappers/`):** Keep external API/storage contracts (`*Response` for reads, action-named `Create*Request`/`Update*Request` for writes) strictly separate from `domain/models/`. Centralize all `*Response` ↔ `domain/models/` ↔ `*Request` translation in dedicated mappers with private parsing helpers.
- **Repositories (`data/repositories/`):** Concrete **Single Source of Truth (SSOT)** per domain data type. Combine one or more `*Service` dependencies using mappers, own data-layer concerns (caching, refresh/retry, synchronization), expose only `domain/models/` wrapped in `Result`, and never depend on other repositories.
  - **Shared reactive state:** When multiple consumers share reactive domain state, instantiate the repository once in `config/` and expose **both** a synchronous snapshot (`current`) and a broadcast/multicast reactive stream (updating memory and emitting on mutations, closing the stream on cleanup).

## Utilities (`utils/`)

- Pure, domain-agnostic helpers usable from **any layer**, with zero dependencies on app layers (`domain/`, `data/`, UI) or external I/O.
- Default to stateless namespaces (`<Topic>Utils`) for formatting, parsing, validation, and static lookup tables.
- Use an instantiable helper **only** when lightweight lifecycle state is inherent (e.g., a `Debouncer` owning a timer), and always expose an explicit cleanup method (`cancel()` / `dispose()`).
