#!/bin/bash
# Checks the tools the build needs and installs the ones that are missing (git-lfs, for the AtollExtensionKit package).
# Sourced by build.sh and all.sh, or run on its own: ./prereqs.sh
ensure_git_lfs() {
  if git lfs version >/dev/null 2>&1; then
    git lfs install --skip-repo >/dev/null 2>&1 || true
    return 0
  fi
  echo "▶︎ git-lfs is missing (the AtollExtensionKit package needs it to download)."
  if command -v brew >/dev/null 2>&1; then
    brew install git-lfs
    git lfs install --skip-repo
    # A failed earlier checkout can leave a broken copy of the package behind. Clear it so Xcode fetches it again.
    rm -rf "$HOME/Library/Caches/org.swift.swiftpm/repositories"/AtollExtensionKit-* 2>/dev/null || true
    rm -rf "${PWD}/build/SourcePackages/checkouts/AtollExtensionKit" "${PWD}/build/SourcePackages/repositories"/AtollExtensionKit-* 2>/dev/null || true
  else
    echo "✖︎ Install git-lfs and run this again:  brew install git-lfs && git lfs install"
    echo "  (no Homebrew found: see https://brew.sh)"
    return 1
  fi
}
[ "${BASH_SOURCE[0]}" = "$0" ] && { set -euo pipefail; ensure_git_lfs && echo "✅ git-lfs ready"; }
true
