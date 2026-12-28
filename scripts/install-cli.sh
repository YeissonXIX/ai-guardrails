#!/usr/bin/env bash
set -euo pipefail

readonly GUARD_REPO="${GUARD_REPO:-YeissonXIX/ai-guardrails}"
raw_install_dir="${GUARD_INSTALL_DIR:-$HOME/.local/bin}"
while [[ "$raw_install_dir" != "/" && "$raw_install_dir" == */ ]]; do
  raw_install_dir="${raw_install_dir%/}"
done
readonly INSTALL_DIR="$raw_install_dir"

_INSTALL_TMP_FILE=""
cleanup_tmp() {
  if [[ -n "${_INSTALL_TMP_FILE:-}" && -f "$_INSTALL_TMP_FILE" ]]; then
    rm -f "$_INSTALL_TMP_FILE"
  fi
}
trap cleanup_tmp EXIT

usage() {
  cat <<'EOF'
install-cli.sh - Install the global `guard` CLI into ~/.local/bin/guard.

Usage:
  install-cli.sh [--ref <tag-or-branch>] [--help]

Environment:
  GUARD_REPO         Override GitHub repo (default: YeissonXIX/ai-guardrails).
  GUARD_INSTALL_DIR  Override install directory (default: ~/.local/bin).
  GUARD_CLI_REF      Override tag or branch to install.
EOF
}

die() {
  printf 'install-cli: error: %s\n' "$*" >&2
  exit 1
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "Required command '$1' not found in PATH."
}

is_dir_in_path() {
  local needle="$1"
  local IFS=":"
  local entry
  for entry in $PATH; do
    while [[ "$entry" != "/" && "$entry" == */ ]]; do
      entry="${entry%/}"
    done
    if [[ "$entry" == "$needle" ]]; then
      return 0
    fi
  done
  return 1
}

resolve_ref() {
  if [[ -n "${GUARD_CLI_REF:-}" ]]; then
    printf '%s\n' "$GUARD_CLI_REF"
    return 0
  fi

  # Prefer latest SemVer tag if it already contains bin/guard; otherwise fall back to main.
  local latest_tag=""
  if command -v git >/dev/null 2>&1 && command -v python3 >/dev/null 2>&1; then
    local raw_tags
    raw_tags="$(git ls-remote --tags --refs "https://github.com/${GUARD_REPO}.git" 2>/dev/null || true)"
    latest_tag="$(python3 - "$raw_tags" <<'PY'
import re, sys

raw = sys.argv[1]
semver_re = re.compile(
    r"^v?(\d+)\.(\d+)\.(\d+)(?:-([0-9A-Za-z.-]+))?(?:\+[0-9A-Za-z.-]+)?$"
)
stable = []
prerelease = []

def prerelease_key(pre: str):
    return tuple((0, int(p)) if p.isdigit() else (1, p) for p in pre.split("."))

for line in raw.splitlines():
    parts = line.split("\t")
    if len(parts) == 2 and parts[1].startswith("refs/tags/"):
        tag = parts[1][len("refs/tags/"):]
        m = semver_re.match(tag)
        if not m:
            continue
        core_key = (int(m.group(1)), int(m.group(2)), int(m.group(3)))
        if m.group(4) is None:
            stable.append((core_key, tag))
        else:
            prerelease.append((core_key, prerelease_key(m.group(4)), tag))

if stable:
    stable.sort(key=lambda item: item[0])
    print(stable[-1][1])
elif prerelease:
    prerelease.sort(key=lambda item: (item[0], item[1]))
    print(prerelease[-1][2])
PY
)"
  fi

  if [[ -n "$latest_tag" ]]; then
    local tag_url="https://raw.githubusercontent.com/${GUARD_REPO}/${latest_tag}/bin/guard"
    if curl -fsSIL "$tag_url" >/dev/null 2>&1; then
      printf '%s\n' "$latest_tag"
      return 0
    fi
  fi

  printf 'main\n'
}

main() {
  require_cmd curl

  while [[ $# -gt 0 ]]; do
    case "$1" in
      -h|--help)
        usage
        exit 0
        ;;
      --ref)
        [[ $# -ge 2 ]] || die "Option '--ref' requires a value."
        [[ -n "$2" && "$2" != -* ]] || die "Option '--ref' requires a valid tag or branch name."
        GUARD_CLI_REF="$2"
        shift 2
        ;;
      --ref=*)
        GUARD_CLI_REF="${1#--ref=}"
        [[ -n "$GUARD_CLI_REF" && "$GUARD_CLI_REF" != -* ]] || die "Option '--ref' requires a valid tag or branch name."
        shift
        ;;
      *)
        die "Unexpected argument '$1'. Run with --help for usage."
        ;;
    esac
  done

  local ref
  ref="$(resolve_ref)"
  local url="https://raw.githubusercontent.com/${GUARD_REPO}/${ref}/bin/guard"

  mkdir -p "$INSTALL_DIR"
  _INSTALL_TMP_FILE="$(mktemp "${INSTALL_DIR}/.guard.tmp.XXXXXX")"

  printf 'Installing guard (%s) from github.com/%s...\n' "$ref" "$GUARD_REPO"
  curl -fsSL "$url" -o "$_INSTALL_TMP_FILE" || die "Failed to download ${url}"
  chmod +x "$_INSTALL_TMP_FILE"
  mv -f "$_INSTALL_TMP_FILE" "${INSTALL_DIR}/guard"
  _INSTALL_TMP_FILE=""

  printf 'Installed guard to %s/guard\n' "$INSTALL_DIR"

  if is_dir_in_path "$INSTALL_DIR"; then
    printf 'Ready! Run `guard --help` to get started.\n'
  else
    printf '\nWarning: %s is not in your PATH.\n' "$INSTALL_DIR"
    printf 'Add this line to your ~/.zshrc or ~/.bashrc and restart your shell:\n\n'
    printf '  export PATH="%s:$PATH"\n\n' "$INSTALL_DIR"
  fi
}

main "$@"
