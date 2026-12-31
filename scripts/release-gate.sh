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
        --with-tests)
            [ "$with_tests" = 0 ] || { echo "release-gate: duplicate argument: --with-tests" >&2; exit 2; }
            with_tests=1 ;;
        --write-checksums)
            [ "$write_checksums" = 0 ] || { echo "release-gate: duplicate argument: --write-checksums" >&2; exit 2; }
            write_checksums=1 ;;
        v[0-9]*.[0-9]*.[0-9]*)
            # One strict semver tag only. A loose v* tag carrying
            # a newline/ESC would forge gate output in logs
            # ("v9.9.9\nrelease-gate: OK FAKE"), and a second tag
            # must not silently override the first.
            case "$arg" in
                *[!0-9A-Za-z.+-]*)
                    printf 'release-gate: malformed tag argument: %q\n' "$arg" >&2; exit 2 ;;
            esac
            [ -z "$expected_tag" ] || { echo "release-gate: duplicate tag argument" >&2; exit 2; }
            expected_tag="$arg" ;;
        *) printf 'release-gate: unknown argument: %q\n' "$arg" >&2; exit 2 ;;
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
case "$version" in
    [0-9]*.[0-9]*.[0-9]*) case "$version" in *[!0-9A-Za-z.+-]*)
        fail "version in package.blood is not plain semver" ;; esac ;;
    *) fail "version in package.blood is not plain semver" ;;
esac
example_version="$(sed -nE 's/^[[:space:]]*version:[[:space:]]*"([^"]+)".*/\1/p' examples/package.blood | head -1)"
[ "$example_version" = "$version" ] \
    || fail "examples version $example_version != package version $version"
grep -Eq "TOOL_VERSION: str = \"$version\"" release.blood \
    || fail "TOOL_VERSION in release.blood != package version $version"

if [ -z "$expected_tag" ]; then expected_tag="v$version"; fi
[ "$expected_tag" = "v$version" ] \
    || fail "tag $expected_tag != manifest version v$version"

# --- changelog: empty Unreleased, top release heading is this version
heading_tmp="$(mktemp)"
trap 'rm -f "$heading_tmp"' EXIT
awk '
    /^## \[Unreleased\]/ { in_unreleased=1; next }
    /^## \[/ {
        if (in_unreleased && bullet) exit 3
        print; exit
    }
    in_unreleased && /^- / { bullet=1 }
' CHANGELOG.md > "$heading_tmp" || fail "Unreleased section is not empty (fold it into $version or bump)"
top_heading="$(cat "$heading_tmp")"; rm -f "$heading_tmp"; trap - EXIT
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

# --- README install pin matches the tag this gate prepares,
# or the README honestly states no tag exists yet (pre-approval
# state: claiming a copyable @v$version pin would be false).
# A stale pin for a different version fails either way.
stale_pin="$(grep -oE '@v[0-9]+\.[0-9]+\.[0-9]+' README.md | sort -u | grep -v "^@v$version\$" || true)"
[ -z "$stale_pin" ] || fail "README.md pins other tag(s): $stale_pin"
if ! grep -Fq "@v$version" README.md; then
    grep -Fq "not tagged or published yet" README.md \
        && grep -Fq "development version $version" README.md \
        || fail "README.md has no @v$version install pin and no honest not-tagged statement"
fi

# --- SHA256SUMS: completeness first, then content
list_files() {
    # .github/workflows/ci.yml is deliberately not covered:
    # workflow files cannot be updated by the snapshot push
    # path used for this repo, so a sums entry for the local
    # ci.yml could never verify against the pushed tree (and
    # an entry for the pushed ci.yml could never verify
    # locally). The gate still pin-checks ci.yml directly
    # above; SHA256SUMS covers every other package file, so
    # it verifies identically locally and on the pushed tree.
    find . -type f \
        -not -path './.git/*' -not -path './.blood/*' \
        -not -path './examples/.blood/*' \
        -not -path './.github/workflows/ci.yml' \
        -not -name 'SHA256SUMS' -not -name 'SHA256SUMS.tmp' -not -name 'SHA256SUMS.tmp.*' \
        | sed 's|^\./||' | LC_ALL=C sort
}
# Filenames with whitespace/control or a leading dash make the
# sums file ambiguous to parsers (and a symlink file would be
# silently uncovered by find -type f): fail closed.
if find . -type l -not -path './.git/*' -not -path './.blood/*' \
        -not -path './examples/.blood/*' | grep -q .; then
    fail "symlink in package tree (SHA256SUMS cannot cover it)"
fi
bad_name="$(list_files | grep -E '[[:space:]]|^-' || true)"
[ -z "$bad_name" ] || fail "filename with whitespace or leading dash: $bad_name"
if [ "$write_checksums" = 1 ]; then
    [ ! -L SHA256SUMS ] || fail "SHA256SUMS is a symlink"
    sums_tmp="$(mktemp ./SHA256SUMS.tmp.XXXXXX)"
    trap 'rm -f "$sums_tmp"' EXIT
    list_files | while IFS= read -r f; do sha256sum -- "$f"; done > "$sums_tmp"
    mv "$sums_tmp" SHA256SUMS
    trap - EXIT
    echo "release-gate: wrote SHA256SUMS ($(wc -l < SHA256SUMS) files)"
fi
[ ! -L SHA256SUMS ] || fail "SHA256SUMS is a symlink"
[ -f SHA256SUMS ] || fail "SHA256SUMS missing (run: scripts/release-gate.sh --write-checksums)"
listed="$(awk '{ name=$2; sub(/^\*/, "", name); print name }' SHA256SUMS | LC_ALL=C sort)"
dup_listed="$(printf '%s\n' "$listed" | uniq -d)"
[ -z "$dup_listed" ] || fail "SHA256SUMS has duplicate entries: $dup_listed"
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
