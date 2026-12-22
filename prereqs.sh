#!/bin/bash
# Checks the tools the build needs and installs the ones that are missing (git-lfs, for the AtollExtensionKit package).
# Sourced by build.sh and all.sh, or run on its own: ./prereqs.sh
# AtollExtensionKit 1.0.0 lists a demo video (.github/assets/LiveActivity.mov) in Git LFS, but the file is missing on GitHub,
# so any checkout that downloads LFS files fails. The Swift sources don't need it. Skipping LFS downloads fetches the same
# revision and leaves a small pointer file in place of the video.
export GIT_LFS_SKIP_SMUDGE=1
<<<<<<< HEAD

ensure_git_lfs() {
  if git lfs version >/dev/null 2>&1; then
    git lfs install --skip-repo >/dev/null 2>&1 || true
=======
# AtollExtensionKit is pinned to commit 23d843e (see SwiftNote.xcodeproj and Package.resolved).
# Sparkle is NOT a Swift package any more: Xcode kept failing on its package product ("Sparkle-product couldn't be opened"),
# so the official Sparkle.framework is downloaded into Vendor/Sparkle and linked from there.
SPARKLE_VERSION="${SPARKLE_VERSION:-2.11.0}"

ensure_sparkle() {
  cd "$(dirname "${BASH_SOURCE[0]}")"
  if [ -f "Vendor/Sparkle/Sparkle.framework/Versions/Current/Sparkle" ] && [ "$(cat Vendor/Sparkle/.version 2>/dev/null)" = "$SPARKLE_VERSION" ]; then return 0; fi
  echo "▶︎ Downloading Sparkle $SPARKLE_VERSION…"
  rm -rf Vendor/Sparkle; mkdir -p Vendor/Sparkle
  if ! curl -fL "https://github.com/sparkle-project/Sparkle/releases/download/$SPARKLE_VERSION/Sparkle-$SPARKLE_VERSION.tar.xz" | tar -xJ -C Vendor/Sparkle ./Sparkle.framework; then
    echo "✖︎ Couldn't download Sparkle. Are you online?"; rm -rf Vendor/Sparkle; return 1
  fi
  echo "$SPARKLE_VERSION" > Vendor/Sparkle/.version
  echo "✅ Sparkle $SPARKLE_VERSION ready in Vendor/Sparkle"
}

ensure_git_lfs() {
  if git lfs version >/dev/null 2>&1; then
    # Xcode opened from the Dock doesn't see GIT_LFS_SKIP_SMUDGE, so also tell git itself (once, for your user) to skip
    # downloading LFS files while checking out. Repos you clone later keep small pointer files until you run `git lfs pull`.
    # To undo it: git lfs install --force
    if ! git config --global --get filter.lfs.smudge | grep -q -- "--skip"; then
      git lfs install --skip-smudge >/dev/null 2>&1 && echo "ℹ︎ git-lfs set to skip big-file downloads on checkout (undo with: git lfs install --force)"
    fi
>>>>>>> origin/main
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
# Xcode opened from the Dock doesn't see Homebrew's folders or this setting. Downloading the packages from Terminal
# fills the same cache and checkout folders Xcode uses, so it reuses them.
# Optional second argument: the derived-data folder the build will use, so the packages land where the build looks for them.
resolve_packages() {
  local project="${1:-SwiftNote.xcodeproj}"
  local derived="${2:-}"
  local extra=()
<<<<<<< HEAD
  [ -n "$derived" ] && extra=(-derivedDataPath "$derived")
=======
  # xcodebuild only accepts -derivedDataPath together with a scheme, so name the folder for the packages directly.
  [ -n "$derived" ] && extra=(-clonedSourcePackagesDirPath "$derived/SourcePackages")
>>>>>>> origin/main
  [ -d "$project" ] || return 0
  command -v xcodebuild >/dev/null 2>&1 || return 0
  # Throw away a half-finished download from an earlier failed attempt.
  rm -rf "$HOME/Library/Caches/org.swift.swiftpm/repositories"/AtollExtensionKit-* 2>/dev/null || true
  rm -rf "$HOME"/Library/Developer/Xcode/DerivedData/SwiftNote*/SourcePackages/checkouts/AtollExtensionKit \
         "$HOME"/Library/Developer/Xcode/DerivedData/SwiftNote*/SourcePackages/repositories/AtollExtensionKit-* 2>/dev/null || true
<<<<<<< HEAD
  echo "▶︎ Downloading Swift packages (Sparkle, AtollExtensionKit), skipping the package's broken LFS video…"
  if xcodebuild -resolvePackageDependencies -project "$project" ${extra[@]+"${extra[@]}"} >/tmp/swiftnote-resolve.log 2>&1; then
=======
  echo "▶︎ Downloading the Swift package (AtollExtensionKit), skipping its broken LFS video…"
  if xcodebuild -resolvePackageDependencies -project "$project" -scheme SwiftNote ${extra[@]+"${extra[@]}"} >/tmp/swiftnote-resolve.log 2>&1; then
>>>>>>> origin/main
    echo "✅ Packages ready. Xcode will reuse them; if it still shows an error, choose File ▸ Packages ▸ Resolve Package Versions."
  else
    grep -E "error:|Couldn" /tmp/swiftnote-resolve.log | sort -u | head -5
    echo "✖︎ Couldn't download the packages. Are you online? Details: /tmp/swiftnote-resolve.log"
    return 1
  fi
}

<<<<<<< HEAD
[ "${BASH_SOURCE[0]}" = "$0" ] && { set -euo pipefail; cd "$(dirname "$0")"; ensure_git_lfs && echo "✅ git-lfs ready"; resolve_packages; }
=======
[ "${BASH_SOURCE[0]}" = "$0" ] && { set -euo pipefail; cd "$(dirname "$0")"; ensure_git_lfs && echo "✅ git-lfs ready"; ensure_sparkle; resolve_packages; }
>>>>>>> origin/main
true
