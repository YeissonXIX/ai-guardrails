# ai-guardrails

Language-agnostic and framework-specific AI coding guardrails (`AGENTS.md` + static analyzer plugins) designed to keep AI-generated code architecturally consistent.

## Install the `guard` CLI (once per machine)

```bash
curl -fsSL https://raw.githubusercontent.com/YeissonXIX/ai-guardrails/main/scripts/install-cli.sh | bash
```

This installs `guard` into `~/.local/bin/guard` without cloning this repository. If `~/.local/bin` is not in your `PATH`, add:

```bash
export PATH="$HOME/.local/bin:$PATH"
```

## Usage in a Project

### Install universal core rules only

```bash
guard install
```

### Install core + Flutter architecture guardrails & lints

```bash
guard install --flutter
```

This will:
1. Resolve the latest SemVer tag on GitHub (or use `--ref <tag>` to pin a specific version).
2. Install `core/` into `.agents/core/` (creating `.agents/core/` if missing).
3. Add or update a managed pointer block (`<!-- guard:start --> ... <!-- guard:end -->`) in your root `AGENTS.md` without modifying your project-specific rules.
4. Install all `flutter/architecture_guardrails/` guides into their corresponding folders under `lib/` (e.g. `lib/pages/AGENTS.md`, `lib/domain/models/AGENTS.md`, `lib/data/services/AGENTS.md`), creating any missing directories.
5. Add or update `flutter_guardrails_lints` under `plugins:` in `analysis_options.yaml` pinned to the exact same tag.
6. Save installed state (tag, frameworks, and managed files) to `.agents/.guardrails.lock`.

### Update to the latest tag

```bash
guard update
```

`guard update` reads `.agents/.guardrails.lock`, preserves your configured frameworks (such as `--flutter`), replaces all managed `AGENTS.md` files, removes any obsolete managed files from previous versions, updates the root `AGENTS.md` pointer block, and bumps the `ref:` in `analysis_options.yaml`.

### Useful flags

- `--flutter` (or any future `--<framework>` matching `<framework>/architecture_guardrails/`): include framework layer rules.
- `--ref <tag>`: install or update to a specific tag or branch (e.g. `--ref v1.0.1`).
- `--force`: for `guard update`, re-apply files even if already on the target version.
- `guard help` / `guard --help` / `guard --version`: inspect usage and CLI version.

## Repository Structure

- `core/` — Universal rules (Result pattern, naming, member ordering, Clean Architecture, UI principles).
- `flutter/architecture_guardrails/` — Flutter layer-by-layer `AGENTS.md` guides and canonical examples.
- `flutter/guardrails_lints/` — Custom Dart `analysis_server_plugin` enforcing 54 architectural rules statically.
- `bin/guard` — Standalone CLI to install and update guardrails in target projects.
- `scripts/install-cli.sh` — One-line global installer for `guard`.
