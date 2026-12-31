#!/bin/bash
# Local tag+checksum release gate for bloodstack-release (library shape).
#
# Usage:
#   scripts/release-gate.sh [vX.Y.Z] [--with-tests] [--write-checksums]
#
# Default expected tag is v<package.blood version>. This script only
# VERIFIES (plus, with --write-checksums, regenerates SHA256SUMS
# locally). It never commits, tags, pushes, publishes, or approves.
# The publish path after the owner's final approval is:
#   git tag -> bloodbank -> blood.supply
# and its closing criteria live in RELEASE-GATE.md.
set -eu
cd "$(dirname "$0")/.."

expected_tag=""
with_tests=0
write_checksums=0
for arg in "$@"; do
    case "$arg" in
        --with-tests) with_tests=1 ;;
        --write-checksums) write_checksums=1 ;;
        v*) expected_tag="$arg" ;;
        *) echo "release-gate: unknown argument: $arg" >&2; exit 2 ;;
    esac
done

fail() { echo "release-gate: FAIL: $1" >&2; exit 1; }

# --- library shape: root package is a library, example is the program
grep -Eq '^[[:space:]]*name:[[:space:]]*"bloodstack_release"' package.blood \
    || fail "package.blood name is not bloodstack_release"
if grep -Eq '^[[:space:]]*entry:' package.blood; then
    fail "root package.blood declares entry: (program shape, not library)"
fi
grep -Eq '^[[:space:]]*caps:[[:space:]]*\[\]' package.blood \
    || fail "root package.blood must declare caps: []"
grep -Eq '^[[:space:]]*entry:' examples/package.blood \
    || fail "examples/package.blood lost its entry (demo program)"

version="$(sed -nE 's/^[[:space:]]*version:[[:space:]]*"([^"]+)".*/\1/p' package.blood | head -1)"
[ -n "$version" ] || fail "no version in package.blood"
example_version="$(sed -nE 's/^[[:space:]]*version:[[:space:]]*"([^"]+)".*/\1/p' examples/package.blood | head -1)"
[ "$example_version" = "$version" ] \
    || fail "examples version $example_version != package version $version"
grep -Eq "TOOL_VERSION: str = \"$version\"" release.blood \
    || fail "TOOL_VERSION in release.blood != package version $version"

if [ -z "$expected_tag" ]; then expected_tag="v$version"; fi
[ "$expected_tag" = "v$version" ] \
    || fail "tag $expected_tag != manifest version v$version"

# --- changelog: empty Unreleased, top release heading is this version
awk '
    /^## \[Unreleased\]/ { in_unreleased=1; next }
    /^## \[/ {
        if (in_unreleased && bullet) exit 3
        print; exit
    }
    in_unreleased && /^- / { bullet=1 }
' CHANGELOG.md > /tmp/.bs-gate-heading.$$ || fail "Unreleased section is not empty (fold it into $version or bump)"
top_heading="$(cat /tmp/.bs-gate-heading.$$)"; rm -f /tmp/.bs-gate-heading.$$
case "$top_heading" in
    "## [$version]"*) ;;
    *) fail "top changelog release heading '$top_heading' != ## [$version]" ;;
esac

# --- toolchain pin consistent everywhere it is claimed
for f in workspace.blood .github/workflows/ci.yml README.md CHANGELOG.md; do
    grep -Fq "0.0.28" "$f" || fail "$f does not pin/claim toolchain 0.0.28"
done

# --- CI supply-chain pins: action by full SHA, installer by
# checksum, runner image pinned; a mutable tag or curl|sh fails.
grep -Fq "actions/checkout@11d5960a326750d5838078e36cf38b85af677262" .github/workflows/ci.yml \
    || fail "ci.yml does not pin actions/checkout by full SHA"
if grep -Eq 'uses:[[:space:]]*[^[:space:]]+@v[0-9]' .github/workflows/ci.yml; then
    fail "ci.yml uses a mutable action tag (pin by full SHA)"
fi
grep -Eq 'BLOOD_INSTALLER_SHA256:[[:space:]]*"[0-9a-f]{64}"' .github/workflows/ci.yml \
    || fail "ci.yml has no pinned BLOOD_INSTALLER_SHA256"
grep -Fq 'sha256sum -c -' .github/workflows/ci.yml \
    || fail "ci.yml does not verify the installer checksum"
if grep -Eq '\|[[:space:]]*sh([[:space:]]|$)' .github/workflows/ci.yml; then
    fail "ci.yml pipes a download into sh (verify checksum first)"
fi
if grep -Fq 'ubuntu-latest' .github/workflows/ci.yml; then
    fail "ci.yml uses the mutable ubuntu-latest runner"
fi
# Toolchain claim must live inside the top release section, not
# float at the end of the file where the next release inherits it.
awk -v ver="$version" '
    $0 ~ "^## \\[ " ver "\\]" { next }
    /^## \[/ { if (in_top) exit; if ($0 ~ "^## \\[" ver "\\]") in_top=1; next }
    in_top && /0\.0\.28/ { found=1 }
    END { exit(found ? 0 : 1) }
' CHANGELOG.md || fail "CHANGELOG top section [$version] has no toolchain 0.0.28 line"

# --- README install pin matches the tag this gate prepares
grep -Fq "@v$version" README.md \
    || fail "README.md has no @v$version install pin"

# --- SHA256SUMS: completeness first, then content
list_files() {
    find . -type f \
        -not -path './.git/*' -not -path './.blood/*' \
        -not -path './examples/.blood/*' \
        -not -name 'SHA256SUMS' -not -name 'SHA256SUMS.tmp' \
        | sed 's|^\./||' | LC_ALL=C sort
}
if [ "$write_checksums" = 1 ]; then
    list_files | while IFS= read -r f; do sha256sum "$f"; done > SHA256SUMS.tmp
    mv SHA256SUMS.tmp SHA256SUMS
    echo "release-gate: wrote SHA256SUMS ($(wc -l < SHA256SUMS) files)"
fi
[ -f SHA256SUMS ] || fail "SHA256SUMS missing (run: scripts/release-gate.sh --write-checksums)"
listed="$(awk '{ name=$2; sub(/^\*/, "", name); print name }' SHA256SUMS | LC_ALL=C sort)"
actual="$(list_files)"
if [ "$listed" != "$actual" ]; then
    echo "release-gate: SHA256SUMS file list != actual file list" >&2
    diff <(printf '%s\n' "$listed") <(printf '%s\n' "$actual") >&2 || true
    fail "SHA256SUMS is incomplete or stale (regenerate with --write-checksums)"
fi
sha256sum -c SHA256SUMS >/dev/null || fail "sha256sum -c SHA256SUMS failed"

# --- optional: tests, example, clean consumer (vendored library)
if [ "$with_tests" = 1 ]; then
    BLOOD="${BLOOD:-$HOME/.blood/bin/blood}"
    [ -x "$BLOOD" ] || BLOOD="$(command -v blood)" || fail "blood toolchain not found"
    "$BLOOD" check
    "$BLOOD" test --release
    (cd examples && "$BLOOD" run >/dev/null) || fail "examples demo failed"
    tmp="$(mktemp -d)"
    trap 'rm -rf "$tmp"' EXIT
    mkdir -p "$tmp/vendor"
    cp -R . "$tmp/vendor/bloodstack-release"
    rm -rf "$tmp/vendor/bloodstack-release/.blood" "$tmp/vendor/bloodstack-release/.git" \
           "$tmp/vendor/bloodstack-release/examples/.blood"
    cat > "$tmp/workspace.blood" <<EOF
Workspace {
    members: [".", "vendor/bloodstack-release"]
    toolchain: "0.0.28"
}
EOF
    cat > "$tmp/package.blood" <<EOF
Package {
    name: "bs_consumer"
    version: "0.1.0"
    entry: "bs_consumer.main"
    caps: [.Stdio]
    deps: [
        Dep { name: "bloodstack_release", source: .Path { path: "vendor/bloodstack-release" }, caps: [] }
    ]
}
EOF
    cat > "$tmp/main.blood" <<EOF
namespace bs_consumer
pub fn main() needs { std.sys.Stdio } fails { std.sys.IoError } {
    std.sys.Stdio.write_out("consumer ok\\n")?
}
EOF
    (cd "$tmp" && "$BLOOD" run >/dev/null) \
        || fail "clean consumer (vendored library) failed"
    echo "release-gate: consumer vendored-library check ok"
fi

echo "release-gate: OK bloodstack-release $expected_tag (library shape, changelog, SHA256SUMS complete+verified)"
