#!/usr/bin/env bash
# CI smoke for bloodstack-release: example output verbatim, and a clean
# consumer package running the README quick-start snippet
# verbatim through a path dependency.
# scripts/release-gate.sh is a CLI: its unknown-argument exit 2
# and its default green run are pinned below, plus negative
# gate cases on mutated copies (unreleased content, stale or
# branch README pins, FIFO/symlink entries, duplicate manifest
# fields, unpinned CI action).
set -u
export PATH="$HOME/.blood/bin:$PATH"
BLOOD_BIN="${BLOOD_BIN:-blood}"
cd "$(dirname "$0")" || exit 1
TMP="$(mktemp -d /tmp/bloodstack-release-smoke.XXXXXX)"
trap 'rm -rf "$TMP"' EXIT
fails=0
expect_rc() { # wanted label command...
  local want="$1" label="$2"; shift 2
  "$@" > "$TMP/out.txt" 2> "$TMP/err.txt"
  local rc=$?
  if [ "$rc" -ne "$want" ]; then
    echo "SMOKE FAIL: $label: exit $rc, want $want"
    cat "$TMP/out.txt" "$TMP/err.txt"
    fails=$((fails+1))
  else
    echo "ok: $label (exit $rc)"
  fi
}

# README drift note: README.md describes the demo ("a complete
# miniature release pipeline", run with cd examples && blood run)
# but carries no verbatim example output block, so the real output
# is pinned here verbatim instead. README was not edited.
run_example() { (cd examples && timeout 300 "$BLOOD_BIN" run); }
expect_rc 0 "example blood run" run_example
cat > "$TMP/expected-example.txt" <<'EOF'
checksums (sha256 0e8688974b3b4da0dcf834328995c3bcdbaf52e16f3aca454c1d020c70d106ae):
f61e8522dbde630ba033d4ba3eb088a27f1ec5f4f9ca9c5e57ddb80f96657b50  dist/app-1.3.0.tar.gz
76d7ad9b5902020461ee993221ed8a21cd98c418d85d13a3164cba060948d4fb  dist/app-1.3.0.zip

verify ok: true, matched: 2

CycloneDX SBOM:
{
  "bomFormat": "CycloneDX",
  "specVersion": "1.5",
  "version": 1,
  "metadata": {
    "timestamp": "2026-12-31T00:00:00Z",
    "tools": [{"vendor": "bloodstack", "name": "bloodstack-release", "version": "0.1.3"}],
    "component": {
      "type": "application",
      "bom-ref": "app@1.3.0",
      "name": "app",
      "version": "1.3.0"
    }
  },
  "components": [
    {
      "type": "library",
      "bom-ref": "pkg:generic/libfoo@2.0.1",
      "supplier": {"name": "Example Inc"},
      "name": "libfoo",
      "version": "2.0.1",
      "hashes": [{"alg": "SHA-256", "content": "fdf55da9020b9dbc41ca851b828adc5d0ff9b2432e92d4ba93856d8318ab8f03"}],
      "licenses": [{"expression": "MIT"}],
      "purl": "pkg:generic/libfoo@2.0.1"
    },
    {
      "type": "library",
      "bom-ref": "libleaf@0.4.0",
      "name": "libleaf",
      "version": "0.4.0",
      "licenses": [{"expression": "MIT"}]
    }
  ],
  "dependencies": [
    {
      "ref": "app@1.3.0",
      "dependsOn": ["pkg:generic/libfoo@2.0.1"]
    },
    {
      "ref": "pkg:generic/libfoo@2.0.1",
      "dependsOn": ["libleaf@0.4.0"]
    },
    {
      "ref": "libleaf@0.4.0",
      "dependsOn": []
    }
  ]
}

SPDX SBOM:
{
  "spdxVersion": "SPDX-2.3",
  "dataLicense": "CC0-1.0",
  "SPDXID": "SPDXRef-DOCUMENT",
  "name": "app-1.3.0",
  "documentNamespace": "https://spdx.org/spdxdocs/app-1.3.0-15067e8a94c568b66c7a2a16e56e1c2308edb5e723c72085ca397a956244c2fb",
  "creationInfo": {
    "created": "2026-12-31T00:00:00Z",
    "creators": ["Tool: bloodstack-release-0.1.3"]
  },
  "packages": [
    {
      "name": "app",
      "SPDXID": "SPDXRef-Package-app-root",
      "versionInfo": "1.3.0",
      "downloadLocation": "NOASSERTION",
      "filesAnalyzed": false,
      "licenseConcluded": "NOASSERTION",
      "copyrightText": "NOASSERTION"
    },
    {
      "name": "libfoo",
      "SPDXID": "SPDXRef-Package-libfoo-0",
      "versionInfo": "2.0.1",
      "supplier": "Organization: Example Inc",
      "downloadLocation": "NOASSERTION",
      "filesAnalyzed": false,
      "checksums": [{"algorithm": "SHA256", "checksumValue": "fdf55da9020b9dbc41ca851b828adc5d0ff9b2432e92d4ba93856d8318ab8f03"}],
      "licenseConcluded": "MIT",
      "copyrightText": "NOASSERTION",
      "externalRefs": [{"referenceCategory": "PACKAGE-MANAGER", "referenceType": "purl", "referenceLocator": "pkg:generic/libfoo@2.0.1"}]
    },
    {
      "name": "libleaf",
      "SPDXID": "SPDXRef-Package-libleaf-1",
      "versionInfo": "0.4.0",
      "downloadLocation": "NOASSERTION",
      "filesAnalyzed": false,
      "licenseConcluded": "MIT",
      "copyrightText": "NOASSERTION"
    }
  ],
  "relationships": [
    {"spdxElementId": "SPDXRef-DOCUMENT", "relationshipType": "DESCRIBES", "relatedSpdxElement": "SPDXRef-Package-app-root"},
    {"spdxElementId": "SPDXRef-Package-app-root", "relationshipType": "DEPENDS_ON", "relatedSpdxElement": "SPDXRef-Package-libfoo-0"},
    {"spdxElementId": "SPDXRef-Package-libfoo-0", "relationshipType": "DEPENDS_ON", "relatedSpdxElement": "SPDXRef-Package-libleaf-1"}
  ]
}

SLSA provenance statement:
{
  "_type": "https://in-toto.io/Statement/v1",
  "subject": [
    {"name": "dist/app-1.3.0.tar.gz", "digest": {"sha256": "f61e8522dbde630ba033d4ba3eb088a27f1ec5f4f9ca9c5e57ddb80f96657b50"}},
    {"name": "dist/app-1.3.0.zip", "digest": {"sha256": "76d7ad9b5902020461ee993221ed8a21cd98c418d85d13a3164cba060948d4fb"}}
  ],
  "predicateType": "https://slsa.dev/provenance/v1",
  "predicate": {
    "buildDefinition": {
      "buildType": "https://example.com/buildtypes/blood/v1",
      "externalParameters": {
        "sequence": "1",
        "target": "release"
      },
      "internalParameters": {},
      "resolvedDependencies": [
        {"uri": "git+https://github.com/example/app", "digest": {"gitCommit": "0123456789abcdef0123456789abcdef01234567"}},
        {"uri": "https://example.com/toolchain.tar.gz", "digest": {"sha256": "0db3de82a739e43a2b560d166d037c3c0061601bb194866eb79b2c87045d00f2"}}
      ]
    },
    "runDetails": {
      "builder": {"id": "https://builder.example.com/bloodstack-release/v1"},
      "metadata": {"invocationId": "build-2026-12-31-001", "startedOn": "2026-12-31T00:00:00Z", "finishedOn": "2026-12-31T00:02:30Z"}
    }
  }
}

DSSE envelope (demo seed):
{
  "payload": "ewogICJfdHlwZSI6ICJodHRwczovL2luLXRvdG8uaW8vU3RhdGVtZW50L3YxIiwKICAic3ViamVjdCI6IFsKICAgIHsibmFtZSI6ICJkaXN0L2FwcC0xLjMuMC50YXIuZ3oiLCAiZGlnZXN0IjogeyJzaGEyNTYiOiAiZjYxZTg1MjJkYmRlNjMwYmEwMzNkNGJhM2ViMDg4YTI3ZjFlYzVmNGY5Y2E5YzVlNTdkZGI4MGY5NjY1N2I1MCJ9fSwKICAgIHsibmFtZSI6ICJkaXN0L2FwcC0xLjMuMC56aXAiLCAiZGlnZXN0IjogeyJzaGEyNTYiOiAiNzZkN2FkOWI1OTAyMDIwNDYxZWU5OTMyMjFlZDhhMjFjZDk4YzQxOGQ4NWQxM2EzMTY0Y2JhMDYwOTQ4ZDRmYiJ9fQogIF0sCiAgInByZWRpY2F0ZVR5cGUiOiAiaHR0cHM6Ly9zbHNhLmRldi9wcm92ZW5hbmNlL3YxIiwKICAicHJlZGljYXRlIjogewogICAgImJ1aWxkRGVmaW5pdGlvbiI6IHsKICAgICAgImJ1aWxkVHlwZSI6ICJodHRwczovL2V4YW1wbGUuY29tL2J1aWxkdHlwZXMvYmxvb2QvdjEiLAogICAgICAiZXh0ZXJuYWxQYXJhbWV0ZXJzIjogewogICAgICAgICJzZXF1ZW5jZSI6ICIxIiwKICAgICAgICAidGFyZ2V0IjogInJlbGVhc2UiCiAgICAgIH0sCiAgICAgICJpbnRlcm5hbFBhcmFtZXRlcnMiOiB7fSwKICAgICAgInJlc29sdmVkRGVwZW5kZW5jaWVzIjogWwogICAgICAgIHsidXJpIjogImdpdCtodHRwczovL2dpdGh1Yi5jb20vZXhhbXBsZS9hcHAiLCAiZGlnZXN0IjogeyJnaXRDb21taXQiOiAiMDEyMzQ1Njc4OWFiY2RlZjAxMjM0NTY3ODlhYmNkZWYwMTIzNDU2NyJ9fSwKICAgICAgICB7InVyaSI6ICJodHRwczovL2V4YW1wbGUuY29tL3Rvb2xjaGFpbi50YXIuZ3oiLCAiZGlnZXN0IjogeyJzaGEyNTYiOiAiMGRiM2RlODJhNzM5ZTQzYTJiNTYwZDE2NmQwMzdjM2MwMDYxNjAxYmIxOTQ4NjZlYjc5YjJjODcwNDVkMDBmMiJ9fQogICAgICBdCiAgICB9LAogICAgInJ1bkRldGFpbHMiOiB7CiAgICAgICJidWlsZGVyIjogeyJpZCI6ICJodHRwczovL2J1aWxkZXIuZXhhbXBsZS5jb20vYmxvb2RzdGFjay1yZWxlYXNlL3YxIn0sCiAgICAgICJtZXRhZGF0YSI6IHsiaW52b2NhdGlvbklkIjogImJ1aWxkLTIwMjYtMTItMzEtMDAxIiwgInN0YXJ0ZWRPbiI6ICIyMDI2LTEyLTMxVDAwOjAwOjAwWiIsICJmaW5pc2hlZE9uIjogIjIwMjYtMTItMzFUMDA6MDI6MzBaIn0KICAgIH0KICB9Cn0K",
  "payloadType": "application/vnd.in-toto+json",
  "signatures": [
    {"keyid": "demo-key", "sig": "Jagw1pX9xTp802PjMrObe7Zg0JDXVpCc0jWDEBRUlMHZXES9mqSgwtjAXevXffk9auPncqu4uuJig2KuUlQuDQ=="}
  ]
}

fetch+walk ok: sequence 1, 1164 payload bytes

next version after 3 commits: 1.3.0

compare 1.3.0 vs 1.2.0: 1
1.3.0 is a prerelease: false

bumped package.blood:
Package {
    name: "app"
    version: "1.3.0"
}

changelog:
# Changelog

## [Unreleased]

## [1.3.0] - 2026-12-31

### Added

- cli: add --json output

### Fixed

- stop dropping the last manifest line

### Security

- Rotate the release signing key.

## [1.2.0] - 2026-12-01

### Added

- First release.
EOF
diff -u "$TMP/expected-example.txt" "$TMP/out.txt" \
  || { echo "SMOKE FAIL: example output drifted"; fails=$((fails+1)); }

# Clean consumer: fresh package, path dependency on this library,
# README "Usage" snippet as its main. The snippet is a function
# over a caller-supplied tarball_bytes, so it is kept verbatim
# with that value passed in (bytes_of the example's fake tarball)
# and main prints the manifest it returns.
mkdir -p "$TMP/ws/consumer"
cp -r "$PWD" "$TMP/ws/bloodstack-release"
cat > "$TMP/ws/workspace.blood" <<'EOF'
Workspace {
    members: ["consumer", "bloodstack-release"]
    toolchain: "0.0.29"
}
EOF
cat > "$TMP/ws/consumer/package.blood" <<'EOF'
Package {
    name: "release_consumer"
    version: "0.1.0"
    entry: "app.main"
    caps: [.Stdio]
    deps: [
        Dep { name: "bloodstack_release", source: .Path { path: "../bloodstack-release" }, caps: [] }
    ]
}
EOF
cat > "$TMP/ws/consumer/main.blood" <<'EOF'
namespace app

pub fn release_notes(tarball_bytes: Vec<u8>) -> Result<str, str> {
    let artifacts: Vec<bloodstack_release.Artifact> = [
        bloodstack_release.Artifact.new("dist/app.tar.gz", tarball_bytes),
    ]
    let manifest = match bloodstack_release.checksums_manifest(artifacts) {
        .Ok(v) => v,
        .Err(m) => return .Err(m),
    }
    // manifest verifies with: sha256sum -c SHA256SUMS
    .Ok(manifest)
}

pub fn main() needs { std.sys.Stdio } fails { std.sys.IoError } {
    let tarball_bytes = bloodstack_release.bytes_of("fake tarball bytes")
    match release_notes(tarball_bytes) {
        .Ok(manifest) => std.sys.Stdio.write_out(manifest)?,
        .Err(m) => std.sys.Stdio.write_out("manifest failed: ${m}\n")?,
    }
}
EOF
run_consumer() { (cd "$TMP/ws/consumer" && timeout 300 "$BLOOD_BIN" run); }
expect_rc 0 "clean consumer blood run" run_consumer
cat > "$TMP/expected-consumer.txt" <<'EOF'
f61e8522dbde630ba033d4ba3eb088a27f1ec5f4f9ca9c5e57ddb80f96657b50  dist/app.tar.gz
EOF
diff -u "$TMP/expected-consumer.txt" "$TMP/out.txt" \
  || { echo "SMOKE FAIL: consumer quick-start output drifted from README"; fails=$((fails+1)); }

# CLI exit codes: release-gate refuses unknown arguments with 2.
run_gate_bogus() { bash scripts/release-gate.sh --bogus; }
expect_rc 2 "release-gate unknown argument" run_gate_bogus
grep -qx 'release-gate: unknown argument: --bogus' "$TMP/err.txt" \
  || { echo "SMOKE FAIL: release-gate unknown-argument message"; cat "$TMP/err.txt"; fails=$((fails+1)); }
# r3: release-gate argument injection: duplicate tag/flag and
# a newline-bearing tag are usage errors (2), never a forged OK.
run_gate_dup_tag() { bash scripts/release-gate.sh v9.9.9 v0.1.0; }
expect_rc 2 "release-gate duplicate tag" run_gate_dup_tag
run_gate_dup_flag() { bash scripts/release-gate.sh --with-tests --with-tests; }
expect_rc 2 "release-gate duplicate flag" run_gate_dup_flag
run_gate_newline_tag() { bash scripts/release-gate.sh $'v9.9.9\nrelease-gate: OK FAKE'; }
expect_rc 2 "release-gate newline tag" run_gate_newline_tag
grep -q 'OK FAKE' "$TMP/err.txt" && ! grep -qx 'release-gate: OK FAKE' "$TMP/err.txt" \
  || { echo "SMOKE FAIL: release-gate newline tag forged an OK line"; cat "$TMP/err.txt"; fails=$((fails+1)); }

# Release gate: green on the tree as shipped, red on each
# mutated copy. Mutations are the audit bypasses: "* bullet"
# unreleased content, @v0.1 / @main README pins, a FIFO the
# file list cannot see, a duplicate version field the grep
# parse would miss, and a mutable checkout tag.
gate_copy() {
  rm -rf "$TMP/gate"
  mkdir -p "$TMP/gate"
  cp -R "$PWD" "$TMP/gate/repo"
  rm -rf "$TMP/gate/repo/.git" "$TMP/gate/repo/.blood" \
    "$TMP/gate/repo/examples/.blood"
}
run_gate_copy() { (cd "$TMP/gate/repo" && bash scripts/release-gate.sh); }
gate_copy
expect_rc 0 "release-gate default green" run_gate_copy
gate_copy
sed -i 's/^## \[Unreleased\]$/## [Unreleased]\n\n### Added\n\n* sneaky/' \
  "$TMP/gate/repo/CHANGELOG.md"
expect_rc 1 "release-gate unreleased star bullet" run_gate_copy
gate_copy
printf 'blood pkg add github:x/y@v0.1\n' >> "$TMP/gate/repo/README.md"
expect_rc 1 "release-gate stale README pin @v0.1" run_gate_copy
gate_copy
printf 'blood pkg add github:x/y@main\n' >> "$TMP/gate/repo/README.md"
expect_rc 1 "release-gate branch README pin" run_gate_copy
gate_copy
mkfifo "$TMP/gate/repo/evil.fifo"
expect_rc 1 "release-gate FIFO in tree" run_gate_copy
gate_copy
ln -s /etc/hostname "$TMP/gate/repo/evil-link"
expect_rc 1 "release-gate symlink in tree" run_gate_copy
gate_copy
printf 'version: "9.9.9"\n' >> "$TMP/gate/repo/package.blood"
expect_rc 1 "release-gate duplicate version field" run_gate_copy
gate_copy
sed -i 's|actions/checkout@11d5960a326750d5838078e36cf38b85af677262|actions/checkout@v4|' \
  "$TMP/gate/repo/.github/workflows/ci.yml"
expect_rc 1 "release-gate unpinned checkout" run_gate_copy
echo "release smoke: $fails failure(s)"
[ "$fails" -eq 0 ]
