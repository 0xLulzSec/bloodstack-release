# bloodstack-release

Supply-chain provenance and release tooling for Blood applications:
SHA-256 checksums manifests, software bills of materials (CycloneDX
and SPDX), SLSA-style provenance attestations with DSSE envelopes,
and semantic-version / changelog tooling. Pure Blood, no
dependencies beyond the standard library, and no I/O of its own:
callers supply artifact bytes, component metadata, timestamps, and
signing seeds / verification keys, and envelope bytes, and the
package produces and verifies the release documents.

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
  inverse (lowercase digests, `  ` or ` *` separators, CRLF
  accepted, blank/comment lines, duplicates, and unsafe names
  refused), and
  `verify_checksums` compares a manifest against the artifacts
  actually present, reporting matched / mismatched / missing /
  extra by name.
- **SBOM generation.** One component list (name, version, CycloneDX
  type, purl, SPDX license expression, supplier, SHA-256, and
  `depends_on` refs naming other components) renders as
  **CycloneDX 1.5 JSON** (`sbom_cyclonedx_json`, with bom-refs,
  hashes, licenses, a root `dependsOn` edge to the direct
  components, and a per-component `dependsOn` entry carrying the
  transitive graph) or **SPDX 2.3 JSON** (`sbom_spdx_json`,
  packages with purl externalRefs, SHA256 checksums,
  `licenseConcluded`, and DESCRIBES / DEPENDS_ON relationships for
  both the root and each component edge). Unknown `depends_on`
  refs, self-edges, duplicate edges, and dependency cycles are
  validation errors.
- **SLSA provenance.** `provenance_statement_json` emits an in-toto
  Statement v1 with a SLSA Provenance v1 predicate: subjects with
  SHA-256 digests, `buildDefinition` (build type, sorted external
  parameters, resolved dependencies including the source repository
  and its git commit), and `runDetails` (builder id, invocation id,
  start/finish times). `dsse_pae` computes the exact DSSE
  pre-authentication bytes to sign, and `dsse_envelope_json` /
  `provenance_envelope_json` package the signed payload.
  Packaging is not verification: `dsse_verify_ed25519` and
  `dsse_envelope_json_verified_ed25519` check an Ed25519
  signature over the PAE against the signer's public key and
  refuse to package a signature that does not verify.
  `dsse_sign_ed25519` / `dsse_sign_provenance_ed25519` sign the
  PAE with a caller-supplied 32-byte Ed25519 seed (all-zero
  placeholder seeds refused) and self-verify before returning
  the envelope; provenance signing requires exactly one
  `sequence` external parameter (decimal, >= 1) as the
  anti-rollback anchor. `dsse_fetch_verified_ed25519` strictly
  parses an envelope — duplicate keys (including unicode-escaped
  spellings), extra fields such as an injected `alg`, a
  substituted `payloadType`, non-canonical base64, and trailing
  data are refused — and releases the payload only when the
  named key's signature verifies.
  `dsse_fetch_statement_verified_ed25519` additionally pins the
  in-toto Statement v1 / SLSA Provenance v1 shape and refuses a
  signed sequence below the caller's minimum (rollback), and
  `dsse_walk_verify` compares the signed subject set against a
  caller-collected tree exactly: traversal paths, symlinks or
  special files, extra/missing files, stray directories, and
  digest mismatches are errors. Key management and transport
  stay with the caller.
- **Versioning.** Strict SemVer 2.0.0 parsing (optional leading
  `v`), precedence comparison including the prerelease chain
  (build metadata ignored, per spec), an additive
  `compare_semver_total` total order that breaks precedence ties
  by build metadata for deterministic sorting/deduplication
  (not a precedence rule), and bumping (`major` / `minor` / `patch` / `prerelease` with optional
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

This package is a library (no `entry`, `caps: []`); the demo program
lives in `examples/`. It is **not tagged or published yet** — the
local release gate is prepared (see [RELEASE-GATE.md](RELEASE-GATE.md))
and the publish path after final approval is git tag → bloodbank →
blood.supply. No release tag exists yet for this package (local
development version 0.1.3), so there is no pinned
`blood pkg add github:…@vX.Y.Z` install to copy today.

Vendor the package inside your checkout as a workspace member and
add it as a path dependency in `package.blood` (path dependencies
outside the checkout are refused by the toolchain). No capabilities
are required by the library itself; the demo entry point uses
`Stdio`.


```blood
Dep { name: "bloodstack_release", source: .Path { path: "../bloodstack-release" }, caps: [] }
```

Path dependencies must be workspace members: put a `workspace.blood`
at the common ancestor of your project and the clone, declaring both
(a bare `../bloodstack-release` path dependency without it is refused by the
toolchain):

```blood
Workspace {
    members: ["app", "bloodstack-release"]
    toolchain: "0.0.29"
}
```

That is, `app/` (your project; replace `app` with its directory name)
sits next to `bloodstack-release/` under that ancestor, and the `Dep` above goes in
`app/package.blood`. If your layout differs, adjust the member names
and the `Dep` path together so both still resolve to workspace members.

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

See `examples/main.blood` for a complete miniature release
pipeline — checksums, verification, both SBOM formats, a provenance
statement signed into a DSSE envelope and then fetched and
walk-verified, a commit-derived version bump, and a changelog
insertion — and run it with `cd examples && blood run`. The example
signs with a clearly-labelled demo seed; never sign a real release
with a seed printed in source.

## Conventions and limits

- Timestamps are UTC RFC 3339 in exactly `YYYY-MM-DDTHH:MM:SSZ`
  form, supplied by the caller. One canonical form keeps documents
  reproducible and makes lexical order chronological; offsets and
  fractional seconds are refused rather than normalized.
- Artifact names are clean relative paths: no absolute paths, `.`
  or `..` components, backslashes, leading `-`, or
  invisible/format characters (BOM, zero-width, word joiner,
  bidi overrides, exotic spaces) that render as nothing while
  comparing unequal to the visible name. Ordinary non-ASCII
  names remain legal.
- Component licenses must be SPDX ids or expressions (`MIT`,
  `Apache-2.0 OR MIT`); they are emitted as CycloneDX license
  expressions and SPDX `licenseConcluded` values.
  `NOASSERTION`/`NONE` are standalone values only, never part of
  an expression (and are omitted from CycloneDX, where they are
  not license expressions); `LicenseRef-`/`DocumentRef-...:LicenseRef-`
  suffixes must be real idstrings; redundant or deeply nested
  parentheses are refused.
- The package keeps `caps: []`: it does no network or filesystem
  IO of its own. The caller transports envelope bytes and
  collects tree entries (`WalkEntry` file/dir records); signing,
  strict envelope/statement fetch with anti-rollback sequence
  enforcement, and exact subject-tree walk verification happen
  inside the package, fail-closed. Key management and artifact
  collection remain the caller's responsibility. Envelope
  packaging does refuse empty or duplicate key ids and
  implausibly short signatures, and
  `validate_provenance_release` requires digest-pinned source and
  materials for release-mode provenance.
- Unaudited. Review before relying on it for release integrity.

## Fail-closed input rules (breaking)

Inputs that used to slip through are now refused:

- Checksum artifact names contain no spaces or shell/glob
  characters (`*evil`, `a b.txt`, `a;b.txt`), no
  invisible/format characters (BOM, zero-width, bidi, exotic
  spaces), and duplicate names are detected case-insensitively
  (`A.txt` vs `a.txt`). A BOM before the first manifest digest
  is refused.
- SBOM purls must match the component name and version exactly
  (`pkg:generic/alpha@2.0.1` for alpha 2.0.1); percent-escapes
  must be valid and must not encode separators or traversal
  (`%zz`, `%2e%2e`); purl qualifiers (`?...`) and subpaths
  (`#...`) are not supported. Component duplicates and root
  collisions are case-insensitive. Suppliers are plain
  organization names — no `Organization:`/`Person:` prefixes,
  emails, or URLs; the SPDX renderer adds the prefix. License
  `WITH` takes only a known SPDX exception id after a simple
  license id; `NOASSERTION`/`NONE` may not appear inside an
  expression, take `+`/`WITH`, or be parenthesized; degenerate
  `LicenseRef-` idstrings are refused (`DocumentRef-x:LicenseRef-y`
  is the legal external form); redundant parentheses and
  nesting deeper than 16 are refused.
- The default SPDX document namespace is a content address over
  canonically ordered components and every component field
  (including supplier and kind), so reordering components does
  not change it and changing any field does.
- Provenance URIs use a scheme allowlist (`https`, `http`,
  `git+https`, `git+ssh`, `urn`, `pkg`); `javascript:` and
  friends, URL userinfo, and sensitive query parameters
  (`?token=...`) are refused. Builder and build-type ids must
  be query-free `https` URIs. Secret-looking external
  parameters (by name or credential-shaped value) never render
  into the statement. The credential scan normalizes first
  (percent/unicode/entity decoding, zero-width stripping,
  homoglyph folding, separator-split prefixes, base64/hex
  unwrapping, sensitive query/assignment pairs,
  `Authorization: Basic`), so encoded parameter values,
  invocation ids, and encoded sensitive query keys are refused
  too; builder/build-type ids also refuse encoded `?`/`#`. The
  scan is byte-based, does not trap on non-ASCII values, and is
  a heuristic, not a proof.
- Changelog insertion ignores headings inside code fences,
  requires existing versions in descending order and the new
  version newer than the latest release, and refuses Unreleased
  draft content that is not among the release entries instead
  of deleting or splicing it. Entries refuse any raw HTML tag
  (not a denylist), unsafe link schemes in any spacing, angle,
  entity, or backslash form (`javascript:`, `data:`, `file:`),
  reference-style and shortcut links (`[text][label]`,
  `[guide]` — bracketed prose must be escaped or in a code
  span, where it renders literally), and link-definition
  entries; insertion refuses pre-planted definitions for the
  new version or `Unreleased` (even over https), duplicate
  definitions, and unsafe-scheme definitions. Ordinary compare
  links for old releases stay legal.
- Prerelease bumping increments numeric identifiers of any
  magnitude exactly (no overflow downgrade).
- `package_version` / `set_package_version` ignore `version:`
  fields inside string literals, comments, and nested blocks
  (such as a `Dep { ... }`); only the top-level `Package`
  version counts, in one-line and comment-prefixed forms too.
  Rewriting preserves the manifest byte for byte except the
  version string. Unterminated strings/comments, string
  interpolation, and unbalanced braces are errors.
- DSSE envelopes accept only the
  `application/vnd.in-toto+json` payload type and payloads up
  to 16 MiB; use the verified-envelope entry point when the
  envelope will be treated as an attestation. Fetch refuses
  algorithm/type substitution (extra `alg` fields, substituted
  or parameterized `payloadType`), duplicate JSON keys in any
  spelling, non-canonical base64, and trailing data; statement
  fetch refuses sequences below the caller's minimum even when
  validly signed, and walk refuses traversal paths, symlinks,
  and any file-set or digest divergence from the signed
  subjects.
- Artifact names refuse percent-encoding and Unicode path
  lookalikes (fullwidth/division slash, dot leaders); duplicate
  detection folds Greek, Cyrillic, fullwidth, and Latin case.
- Provenance URIs refuse single-label, internal, and reserved
  hosts, private/reserved IP addresses, malformed IPv6
  literals, and unstructured `urn:`/`pkg:` suffixes.

## Development

```bash
blood test --release    # 73 tests
cd examples && blood run     # miniature release pipeline demo
scripts/release-gate.sh --with-tests
```

Tested with Blood toolchain 0.0.29. The demo manifest was verified
externally with GNU `sha256sum -c`, and the generated CycloneDX,
SPDX, provenance, and DSSE documents parse as JSON with the DSSE
payload decoding back to the provenance statement.

## License

MIT. See [LICENSE](LICENSE).
