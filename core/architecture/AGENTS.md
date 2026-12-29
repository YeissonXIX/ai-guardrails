# Layered Architecture (`core/architecture/`)

Language-agnostic Clean Architecture map describing the purpose and boundaries of each layer. Combine with `core/AGENTS.md`, `core/ui/AGENTS.md`, and your framework-specific layer files for implementation details.

## Dependency Direction

- **Strict inward dependencies:** `domain/` has zero dependencies on `data/`, serialization/JSON, external I/O, or UI frameworks.
- **Interface-driven boundaries:** `domain/repositories/` defines contracts; `data/repositories/` provides concrete implementations.
- **Composition root (`config/`):** Pure runtime environment configuration and manual startup dependency wiring.

## Domain Layer (`domain/`)

- **Domain models (`domain/models/`):** Pure, immutable entities and enums shared across layers.
- **Repository contracts (`domain/repositories/`):** One repository interface per domain data type.
- **Domain rules (`domain/rules/`):** Pure, synchronous business rules and calculations — create **only** for **2+ domain models** or **3+ business conditions/branches**.
- **Use cases (`domain/use_cases/`):** Stateless multi-step workflow orchestrators — create for **3+ sequential/dependent repository calls**, **2+ coordinated repositories with step logic**, or flows reused across **2+ state holders** (never pass-through wrappers for 1–2 direct calls).

## Data Layer (`data/`)

- **Services (`data/services/`):** Stateless wrappers around external data sources (APIs, databases, local storage, platform SDKs).
- **Service DTOs (`data/services/models/`) & Mappers (`data/services/mappers/`):** External I/O contracts (`*Response` / `*Request`) and centralized DTO ↔ domain model translation.
- **Repositories (`data/repositories/`):** Concrete Single Source of Truth (SSOT) per domain data type combining services and mappers.

## Presentation Layer (`ui/`, `router/`, `theme/`)

- **Pages & state holders (`ui/pages/`):** Domain-grouped screens paired with route-scoped state holders (ViewModels) and feature-local sub-components.
- **Shared components (`ui/widgets/`):** Reusable visual UI components shared across 2+ screens.
- **UI helpers (`ui/helpers/`):** Reusable presentation utilities and domain-to-UI display mappers (labels, icons, colors, dialogs/toasts) that depend on `domain/models/` or UI frameworks.
- **Theme (`theme/`):** Centralized semantic design tokens (color roles, statuses, typography, spacing, radii) with light and dark presets.
- **Router (`router/`):** Centralized route constants, encoded path builders, and route-scoped state holder wiring.

## Utilities (`utils/`)

- Pure, domain-agnostic helpers usable from **any layer**, with zero dependencies on app layers (`domain/`, `data/`, `ui/`) or external I/O.
