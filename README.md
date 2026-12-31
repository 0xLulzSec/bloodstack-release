# bloodstack-release

Supply-chain provenance and release tooling for Blood applications:
SHA-256 checksums manifests, software bills of materials (CycloneDX
and SPDX), SLSA-style provenance attestations with DSSE envelopes,
and semantic-version / changelog tooling. Pure Blood, no
dependencies beyond the standard library, and no I/O of its own:
callers supply artifact bytes, component metadata, timestamps, and
signatures, and the package produces the release documents.

Every generated document is deterministic — sorted, canonical
timestamps, fixed formatting — so the same inputs always produce
byte-identical output that can itself be checksummed, signed, and
compared across rebuilds. Inputs are validated fail-closed:
malformed digests, duplicate names, unsafe artifact paths, and bad
timestamps are errors, never silently repaired.

## What it covers

- **Checksums manifests.** `checksums_manifest` emits GNU coreutils
  format (`<sha256>  <name>`, sorted by name) that `sha256sum -c`
  verifies directly. `parse_checksums_manifest` is the strict
  inverse (lowercase digests, `  ` or ` *` separators, `#` comments
  and CRLF accepted, duplicates and unsafe names refused), and
  `verify_checksums` compares a manifest against the artifacts
  actually present, reporting matched / mismatched / missing /
  extra by name.
- **SBOM generation.** One component list (name, version, CycloneDX
  type, purl, SPDX license expression, supplier, SHA-256) renders
  as **CycloneDX 1.5 JSON** (`sbom_cyclonedx_json`, with bom-refs,
  hashes, licenses, and a root `dependsOn` edge) or **SPDX 2.3
  JSON** (`sbom_spdx_json`, packages with purl externalRefs,
  SHA256 checksums, `licenseConcluded`, and DESCRIBES / DEPENDS_ON
  relationships).
- **SLSA provenance.** `provenance_statement_json` emits an in-toto
  Statement v1 with a SLSA Provenance v1 predicate: subjects with
  SHA-256 digests, `buildDefinition` (build type, sorted external
  parameters, resolved dependencies including the source repository
  and its git commit), and `runDetails` (builder id, invocation id,
  start/finish times). `dsse_pae` computes the exact DSSE
  pre-authentication bytes to sign, and `dsse_envelope_json` /
  `provenance_envelope_json` package the signed payload. Signing
  and signature verification stay with the caller and its key.
- **Versioning.** Strict SemVer 2.0.0 parsing (optional leading
  `v`), precedence comparison including the prerelease chain, and
  bumping (`major` / `minor` / `patch` / `prerelease` with optional
  label / `release`) with release-in-place semantics for
  prereleases. Conventional commits are parsed (scope, `!`, and
  `BREAKING CHANGE:` footers), and `next_version` derives the next
  release from a commit list (breaking → major, or minor while
  major is 0; `feat` → minor; `fix`/`perf`/`revert` → patch).
- **Changelog.** Keep a Changelog sections in canonical order
  (Added, Changed, Deprecated, Removed, Fixed, Security), entries
  derived from conventional commits (breaking changes land in
  Changed with a `Breaking: ` prefix), insertion after the
  Unreleased section with duplicate-version refusal, and
  `package.blood` version reading/rewriting/bumping.

## Install

```bash
blood pkg add github:0xLulzSec/bloodstack-release@v0.1.0 --name bloodstack_release
```

Or vendor the package and add it as a path dependency in
`package.blood`. No capabilities are required by the library
itself; the demo entry point uses `Stdio`.

## Usage

```blood
namespace my_app

pub fn release_notes() -> Result<str, str> {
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
```

See `main.blood` for a complete miniature release pipeline —
checksums, verification, both SBOM formats, a provenance statement
in a DSSE envelope, a commit-derived version bump, and a changelog
insertion — and run it with `blood run`.

## Conventions and limits

- Timestamps are UTC RFC 3339 in exactly `YYYY-MM-DDTHH:MM:SSZ`
  form, supplied by the caller. One canonical form keeps documents
  reproducible and makes lexical order chronological; offsets and
  fractional seconds are refused rather than normalized.
- Artifact names are clean relative paths: no absolute paths, `.`
  or `..` components, backslashes, or leading `-`.
- Component licenses must be SPDX ids or expressions (`MIT`,
  `Apache-2.0 OR MIT`); they are emitted as CycloneDX license
  expressions and SPDX `licenseConcluded` values.
- The package does not sign or verify signatures, fetch dependency
  metadata, or walk a filesystem. It formats and validates what
  the caller gives it; key management and artifact collection are
  the caller's responsibility.
- Unaudited. Review before relying on it for release integrity.

## Development

```bash
blood test    # 24 tests
cd examples && blood run     # miniature release pipeline demo
blood lint
```

Tested with Blood toolchain 0.0.28. The demo manifest was verified
externally with GNU `sha256sum -c`, and the generated CycloneDX,
SPDX, provenance, and DSSE documents parse as JSON with the DSSE
payload decoding back to the provenance statement.

## License

MIT. See [LICENSE](LICENSE).
