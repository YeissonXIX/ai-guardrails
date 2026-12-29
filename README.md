# ai-guardrails

Language-agnostic and framework-specific AI coding guardrails (Antigravity rules + static analyzer plugins) designed to keep AI-generated code architecturally consistent regardless of your project folder layout (flat, modular, or feature-first).

## Install the `guard` CLI (once per machine)

```bash
curl -fsSL https://raw.githubusercontent.com/YeissonXIX/ai-guardrails/main/scripts/install-cli.sh | bash
```

This installs `guard` into `~/.local/bin/guard` without cloning this repository. If `~/.local/bin` is not in your `PATH`, add:

```bash
export PATH="$HOME/.local/bin:$PATH"
```

## Usage in a Project

An explicit agent flag (currently `--antigravity`) is required on `guard install`.

### Install universal core rules only

```bash
guard install --antigravity
```

### Install core + Flutter architecture guardrails & lints

```bash
guard install --antigravity --flutter
```

This will:
1. Resolve the latest SemVer tag on GitHub (or use `--ref <tag>` to pin a specific version).
2. Install universal `core/` rules flat inside `.agents/rules/guardrails-core*.md` with Antigravity `trigger: always_on` frontmatter.
3. With `--flutter`, install all Flutter rules flat inside `.agents/rules/guardrails-flutter*.md` (`trigger: always_on` for format/lint verification and `trigger: glob` matching each layer anywhere under `lib/` — flat `lib/ui/pages/`, modular `lib/modules/app/ui/pages/`, or feature-first `lib/features/*/ui/pages/`), without creating folders inside `lib/` or modifying your root `AGENTS.md`.
4. With `--flutter`, merge an inline Antigravity `Stop` hook (`"guardrails-flutter-verify"`) into `.agents/hooks.json` (preserving any custom hooks) that runs `dart format .` and `dart analyze --fatal-warnings` once at the end of a turn.
5. With `--flutter`, add or update `flutter_guardrails_lints` under `plugins:` in `analysis_options.yaml` pinned to the exact same tag.
6. Save installed state (tag, agents, frameworks, managed files, and managed hooks) to `.agents/.guardrails.lock`.

### Update to the latest tag

```bash
guard update
```

`guard update` reads `.agents/.guardrails.lock`, preserves your configured agent (`--antigravity`) and frameworks (such as `--flutter`), replaces all managed rule files under `.agents/rules/`, removes any obsolete managed files from previous versions, and bumps the `ref:` in `analysis_options.yaml`.

> Migrating from a v1 lockfile (which had no agent recorded): run `guard update --antigravity` once. It will clean up previously managed files from `.agents/core/` and `lib/` and install the new `.agents/rules/guardrails-*.md` files.

### Useful flags

- `--antigravity` *(required on `install`)*: target Antigravity's `.agents/rules/*.md` format (`always_on` + `glob` triggers).
- `--flutter` (or any future `--<framework>` matching `<framework>/architecture_guardrails/`): include framework layer rules.
- `--ref <tag>`: install or update to a specific tag or branch (e.g. `--ref v2.0.0`).
- `--force` / `-f`: for `guard update`, re-apply files even if already on the target version.
- `guard help` / `guard --help` / `guard --version`: inspect usage and CLI version.

## Repository Structure

- `core/` — Universal rules (Result pattern, naming, member ordering, Clean Architecture, UI principles).
- `flutter/architecture_guardrails/` — Flutter layer-by-layer guides and canonical examples.
- `flutter/antigravity/` — Antigravity-specific Flutter config loaded with `--antigravity --flutter` (`rules.json` glob/trigger metadata and `hooks.json` end-of-turn `dart format` + `dart analyze` `Stop` hook).
- `flutter/guardrails_lints/` — Custom Dart `analysis_server_plugin` enforcing 57 architectural rules statically.
- `bin/guard` — Standalone CLI to install and update guardrails in target projects.
- `scripts/install-cli.sh` — One-line global installer for `guard`.
