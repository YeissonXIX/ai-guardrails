# Cross-Layer Communication (Result Pattern)

- **Always use the `Result` pattern for cross-layer communication** across architectural boundaries (data -> domain -> presentation/entry points).
- Every data/domain method crossing these boundaries must return a `Result` type (`SuccessResult` / `ErrorResult` or the project's equivalent discriminated union/sealed type), excluding lifecycle cleanup methods (`dispose`) and synchronous reactive getters (`current`, `stream`).
- **Never use exceptions for control flow** across application layers. Do not `throw` or `raise` exceptions for business rules, validation failures, or expected runtime errors.

# Naming Conventions

- **Always use full, explicit, domain-specific names** for variables, fields, parameters, functions, and classes.
- Every identifier must clearly communicate both **its domain** and **its role**. Never use generic layer names or vague placeholders.

## Variables & Dependencies
- **Include the domain prefix:** Name injected dependencies and fields after their specific responsibility, not just their architectural layer.
  - Bad: `_service`, `_repository`, `client`, `controller`, `data`
  - Good: `_cartService`, `_orderRepository`, `paymentClient`, `checkoutController`, `invoiceData`
- **Be explicit with locals and parameters:** Avoid vague or truncated names (`val`, `obj`, `tmp`, `info`, `item`).
  - Bad: `usr`, `prod`, `qty`, `res`
  - Good: `currentUser`, `product`, `quantity`, `discountResult`

## Abbreviations
- **Avoid abbreviations that drop context or require guessing.** Always write the complete word.
  - Bad: `vm`, `ctx`, `cfg`, `repo`, `req`, `res`, `err`, `cb`, `idx`, `btn`
  - Good: `viewModel`, `context`, `configuration`, `repository`, `request`, `response`, `error`, `callback`, `index`, `button`
- **Allowed exceptions:** Only universally recognized technical acronyms are permitted (e.g., `id`, `url`, `uri`, `http`, `api`, `json`, `html`, `ui`, `uuid`, `ttl`).
- **Iteration variables:** Single-letter names (`i`, `j`) are only allowed in trivial numeric index loops. When iterating over collections, always use the full singular domain noun (e.g., `order` instead of `o` or `x` when iterating over `orders`).

## Strict Constraints
- Never shorten an identifier just to save keystrokes or reduce line length.
- Keep domain terminology consistent across all layers: if a concept is named `invoice`, never abbreviate or alias it as `inv` or `bill` in another layer.

# Class Member Ordering

- **Always declare class members in the following strict order:**
  1. **Variables / Fields** (properties, constants, and dependencies) at the top of the class.
  2. **Constructors** immediately after the variables/fields.
  3. **Methods** after the constructors.
- Never place constructors above class variables or interleave field declarations between constructors and methods.

# Code Hygiene

- **Avoid redundant caller-side logic:** Before wrapping a call in an `if`/`else`, verify whether the target method already handles that branch — prefer a direct call or function reference instead of duplicating conditions.
- **Linear conditionals:** Single-level ternaries (`isActive ? 'Active' : 'Inactive'`) are fine for short values; never nest ternaries (`a ? b : c ? d : e`), place ternaries inside string interpolations, or duplicate the same condition across multiple arguments/properties — use early returns or an exhaustive `switch`/`match`.
- **Readable, document-like flow (non-trivial methods only):** Aim for code that reads cleanly top-to-bottom like a document. Apply this as a pragmatic readability guideline—not a rigid rule—only in methods/functions longer than roughly 5 lines where wrapped expressions (long ternaries, null-coalescing `??` chains, or multi-line inline fallbacks split across lines by the formatter) hurt scannability; leave short methods and concise single-line expressions inline.
  - **Prefer descriptive local variables first:** Split wide expressions into named intermediate locals (e.g., compute `defaultTextStyle` first, then `effectiveStyle = textStyle ?? defaultTextStyle`) so each line stays short and flat.
  - **Extract only when it genuinely improves readability:** When an inline branch or fallback still spans multiple lines, extract a focused private helper (passing as few arguments as possible) or—for UI blocks in frameworks that disallow UI-returning helper methods (e.g., Flutter widgets)—a dedicated private sub-component/widget. If a local variable already keeps the code clear, do not extract a method.
- **Extract non-trivial callbacks & validators:** Inside render/build or declarative call trees, allow only direct function references or single-expression forwarding lambdas. Move callbacks/validators with multiple statements, conditionals, navigation fallbacks, or `async` work into intent-named private helpers.
- **Preserve Whole Object (smell threshold — avoid unpacking clumps):** When a call site extracts **4+ properties or forwarding callbacks** from the same object or state holder solely to pass them as separate parameters to a single private helper or feature-scoped sub-component, pass the whole object (or let the feature-scoped sub-component read it from DI/context) instead. Keep explicit parameters for small 1–3 argument calls, values outside that object, and generic reusable components that must stay decoupled.
- **Normalize mutually exclusive inputs at construction:** When a class or rule operates on mutually exclusive input sources, prefer named constructors or static factory methods (e.g., `fromBar`, `fromDirectFoo`) that normalize inputs once into immutable fields instead of accepting optional nullable inputs and repeating null checks across methods.
- **Keep comments accurate after refactors:** Whenever you move, rename, or remove callers or behavior, update or delete affected comments so they never contradict the current code.
- **Keep imports cleanly grouped and sorted:** Group imports consistently — SDK/standard libraries → external packages → relative imports ordered from outer paths (`../../../`, `../`) to local (`./`) — and sort alphabetically within each group.

> See also `core/architecture/AGENTS.md` for universal layered architecture rules and `core/ui/AGENTS.md` for universal frontend/UI principles.
