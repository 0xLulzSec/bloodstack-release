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
# Duplicate fields or block comments would let this grep/sed
# parse diverge from the compiler's: exactly one of each field,
# no block comments in either manifest.
for manifest in package.blood examples/package.blood; do
    if grep -Fq '/*' "$manifest"; then
        fail "$manifest contains a block comment (gate parse would diverge)"
    fi
    for field in name version caps; do
        count="$(grep -cE "^[[:space:]]*$field:" "$manifest" || true)"
        [ "$count" = 1 ] || fail "$manifest has $count $field: fields (want 1)"
    done
done
count="$(grep -cE '^[[:space:]]*entry:' package.blood || true)"
[ "$count" = 0 ] || fail "package.blood has $count entry: fields (want 0)"
count="$(grep -cE '^[[:space:]]*entry:' examples/package.blood || true)"
[ "$count" = 1 ] || fail "examples/package.blood has $count entry: fields (want 1)"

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
count="$(grep -cE 'TOOL_VERSION: str =' release.blood || true)"
[ "$count" = 1 ] || fail "release.blood has $count TOOL_VERSION definitions (want 1)"
grep -Eq "TOOL_VERSION: str = \"$version\"" release.blood \
    || fail "TOOL_VERSION in release.blood != package version $version"

if [ -z "$expected_tag" ]; then expected_tag="v$version"; fi
[ "$expected_tag" = "v$version" ] \
    || fail "tag $expected_tag != manifest version v$version"

# --- changelog: empty Unreleased, top release heading is this version
heading_tmp="$(mktemp)"
trap 'rm -f "$heading_tmp"' EXIT
# Unreleased must exist exactly once, in canonical form, and be
# empty: any non-blank line that is not a subsection heading —
# "- ", "* ", "+ ", indented, or numbered bullets, prose, link
# definitions — is unreleased content, not just "- " at column 0.
awk '
    /^## \[Unreleased\][[:space:]]*$/ { unrel++; in_unreleased=1; next }
    /^## Unreleased/ { unrel = 99; next }
    /^## \[/ {
        in_unreleased = 0
        if (top == "") top = $0
        next
    }
    in_unreleased && NF {
        if ($0 !~ /^###[[:space:]]/) content = 1
    }
    END { print top; print unrel + 0; print content + 0 }
' CHANGELOG.md > "$heading_tmp"
top_heading="$(sed -n '1p' "$heading_tmp")"
unrel_count="$(sed -n '2p' "$heading_tmp")"
unrel_content="$(sed -n '3p' "$heading_tmp")"
rm -f "$heading_tmp"; trap - EXIT
[ "$unrel_count" = 1 ] \
    || fail "CHANGELOG must have exactly one canonical ## [Unreleased] section (found $unrel_count)"
[ "$unrel_content" = 0 ] \
    || fail "Unreleased section is not empty (fold it into $version or bump)"
case "$top_heading" in
    "## [$version]"*) ;;
    *) fail "top changelog release heading '$top_heading' != ## [$version]" ;;
esac

# --- toolchain pin consistent everywhere it is claimed
for f in workspace.blood .github/workflows/ci.yml README.md CHANGELOG.md; do
    grep -Fq "0.0.29" "$f" || fail "$f does not pin/claim toolchain 0.0.29"
done

# --- CI supply-chain pins: action by full SHA, installer by
# checksum, runner image pinned; a mutable tag or curl-pipe-sh fails.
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
grep -Eq '^[[:space:]]*runs-on:[[:space:]]*ubuntu-24\.04[[:space:]]*$' .github/workflows/ci.yml \
    || fail "ci.yml runner is not pinned to ubuntu-24.04"
other_workflows="$(find .github/workflows -type f ! -name 'ci.yml' 2>/dev/null || true)"
[ -z "$other_workflows" ] \
    || fail "unpinned workflow file(s) present: $other_workflows"
other_actions="$(grep -E 'uses:' .github/workflows/ci.yml | grep -v 'actions/checkout@11d5960a326750d5838078e36cf38b85af677262' || true)"
[ -z "$other_actions" ] \
    || fail "ci.yml uses an action other than the pinned checkout: $other_actions"
# Toolchain claim must live inside the top release section, not
# float at the end of the file where the next release inherits it.
# Dots in the version are literal, not regex wildcards:
# "0.1.0" must not match a "0x1y0" heading.
version_re="$(printf '%s' "$version" | sed 's/\./\\\\./g')"
awk -v ver="$version_re" '
    /^## \[/ { if (in_top) exit; if ($0 ~ "^## \\[" ver "\\]") in_top=1; next }
    in_top && /0\.0\.29/ { found=1 }
    END { exit(found ? 0 : 1) }
' CHANGELOG.md || fail "CHANGELOG top section [$version] has no toolchain 0.0.29 line"

# --- README install pin matches the tag this gate prepares,
# or the README honestly states no tag exists yet (pre-approval
# state: claiming a copyable @v$version pin would be false).
# A stale pin for a different version fails either way.
# Any version-shaped pin (@v1, @v0.1, @v0.1.0-rc.1) other than
# the exact release tag is stale; branch pins are mutable.
stale_pin="$(grep -oE '@v[0-9][A-Za-z0-9.+-]*' README.md | sort -u | grep -v "^@v$version\$" || true)"
[ -z "$stale_pin" ] || fail "README.md pins other tag(s): $stale_pin"
if grep -Eq '(blood pkg add|github:)[^`[:space:]]*@(main|master|develop|HEAD)([^A-Za-z0-9_-]|$)' README.md; then
    fail "README.md install pin uses a mutable branch"
fi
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
# FIFO/device/socket entries are invisible to find -type f and
# would ship uncovered (or block a reader): refuse them.
if find . \( -type p -o -type s -o -type b -o -type c \) \
        -not -path './.git/*' -not -path './.blood/*' \
        -not -path './examples/.blood/*' | grep -q .; then
    fail "special file (FIFO/device/socket) in package tree"
fi
# Hash through an opened fd whose target is verified to be the
# repo file itself: a path swapped for a symlink between the
# file-list scan and hashing cannot redirect the digest to an
# external target under a repo name.
repo_root="$(pwd -P)"
hash_file() {
    local f="$1" target digest
    [ -f "$f" ] && [ ! -L "$f" ] || return 1
    exec 3<"$f" || return 1
    target="$(readlink "/proc/self/fd/3" 2>/dev/null || echo "")"
    case "$target" in
        "$repo_root/$f"|"$repo_root/$f (deleted)") ;;
        *) exec 3<&-; return 1 ;;
    esac
    digest="$(sha256sum <&3 | awk '{print $1}')"
    exec 3<&-
    [ -n "$digest" ] || return 1
    printf '%s' "$digest"
}
bad_name="$(list_files | grep -E '[[:space:]]|^-' || true)"
[ -z "$bad_name" ] || fail "filename with whitespace or leading dash: $bad_name"
if [ "$write_checksums" = 1 ]; then
    [ ! -L SHA256SUMS ] || fail "SHA256SUMS is a symlink"
    sums_tmp="$(mktemp ./SHA256SUMS.tmp.XXXXXX)"
    trap 'rm -f "$sums_tmp"' EXIT
    list_files | while IFS= read -r f; do
        digest="$(hash_file "$f")" || { echo "release-gate: FAIL: cannot hash $f" >&2; exit 1; }
        printf '%s  %s\n' "$digest" "$f"
    done > "$sums_tmp"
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
# Verify each entry through hash_file (fd-pinned) instead of
# sha256sum -c reopening paths by name.
while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
        [0-9a-f][0-9a-f]*"  "*) ;;
        *) fail "SHA256SUMS line is malformed: $line" ;;
    esac
    want="${line%%  *}"
    name="${line#*  }"
    [ "${#want}" = 64 ] || fail "SHA256SUMS digest is malformed: $line"
    case "$want" in *[!0-9a-f]*) fail "SHA256SUMS digest is malformed: $line" ;; esac
    got="$(hash_file "$name")" || fail "cannot hash $name for SHA256SUMS verification"
    [ "$got" = "$want" ] || fail "SHA256SUMS digest mismatch for $name"
done < SHA256SUMS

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
    toolchain: "0.0.29"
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
