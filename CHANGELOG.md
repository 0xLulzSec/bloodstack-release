# Changelog

All notable changes to this package are documented in this file.
The format follows Keep a Changelog, and versions follow semantic versioning.

## [Unreleased]

## [0.1.3] - 2027-01-01

### Added

- Real DSSE sign/fetch/walk, fail-closed, on Blood toolchain 0.0.29:
  `dsse_sign_ed25519` / `dsse_sign_provenance_ed25519` sign the PAE
  with a caller-supplied Ed25519 seed and self-verify (provenance
  signing requires a monotonic `sequence` parameter);
  `dsse_fetch_verified_ed25519` strictly parses envelopes (duplicate
  keys, injected `alg` fields, payload-type substitution,
  non-canonical base64, and trailing data refused) and releases the
  payload only on verification; statement fetch pins the
  in-toto/SLSA shape and refuses sequence rollback;
  `dsse_walk_verify` compares signed subjects against a
  caller-collected tree exactly (traversal paths, symlinks,
  extra/missing files, and digest mismatches refused). The package
  keeps `caps: []` — transport and tree collection stay with the
  caller. CI pins actions/checkout by full SHA on ubuntu-24.04 and
  verifies the Blood 0.0.29 installer checksum.

## [0.1.2] - 2027-01-01

### Changed

- Workspace toolchain pin moved from Blood 0.0.28 to Blood 0.0.29; package patch version bumped for the 0.0.29 retest. SHA256SUMS regenerated (workflow file excluded; it is landed separately).

## [0.1.1] - 2027-01-01

### Added

- NOTICE file with copyright and license attribution, added after the v0.1.0 tag; patch release so the tagged tree carries it.


## [0.1.0] - 2026-12-31

### Security

- Audit 2026-12-31 hardening (BLOODSTACK-RELEASE-01..11),
  fail-closed: changelog entries refuse any raw HTML tag
  (code spans stay literal), entity/backslash/spacing forms of
  unsafe link schemes including `file:`, and shortcut
  references; changelog insertion honors fence length and
  indented code, validates heading dates, setext underlines of
  any length, Unreleased draft subsection/multiset/order, and
  a document size cap; manifest parsing byte-checks the digest
  before slicing (no mid-UTF-8 trap), refuses comment/blank
  lines, and caps artifact count before hashing; artifact
  names refuse percent-encoding and Unicode path lookalikes
  with Greek/Cyrillic/fullwidth duplicate folding; SBOM graph
  edges are case-canonical with a total edge cap, root
  collision cannot hide behind a purl, `NOASSERTION` is not a
  CycloneDX expression, the SPDX namespace carries the full
  SHA-256, and the license allowlist is wider; provenance URIs
  refuse internal/single-label hosts, private IPs, malformed
  IPv6, and unstructured `urn:`/`pkg:`; material duplicates
  use canonical URI keys; DSSE payloads are capped and
  Ed25519-verified envelopes refuse forged signatures;
  `format_semver` drops invalid identifier lists instead of
  injecting them, quoted/fenced `BREAKING CHANGE` mentions are
  not footers, and `package_version` parses one-line and
  comment-prefixed manifests with byte-for-byte rewrites.
  CI is pinned (checkout by SHA, `ubuntu-24.04`, installer
  SHA-256) and the release gate is green, with stricter
  Unreleased/README-pin/manifest/special-file checks and
  fd-pinned `SHA256SUMS` verification.

- Audit fixes: invalid UTF-8 escapes (`\uD800`, `%C0%AF`,
  `%F4%90%80%80`, `&#55296;`) no longer void the whole scanned
  value and blind the credential scanner — `cred_sanitize`
  now validates strict UTF-8; changelog entry links with a
  leading space/tab or angle form (`[x]( //host)`,
  `[x]( javascript:...)`, `[x](<//host>)`) are refused
  instead of yielding an empty destination that skipped the
  scheme checks; `SHA256SUMS` regenerated and no longer
  lists `.github/workflows/ci.yml` (see RELEASE-GATE.md).

- Differential-probe hardening, fail-closed (breaking for inputs
  that previously slipped through): checksum artifact names
  refuse shell/glob characters and spaces (`*evil`, `a b.txt`)
  and duplicates are case-insensitive; SBOM purls must match the
  component name and version exactly, with valid percent-escapes
  only (no `%zz`, `%2e%2e` traversal, qualifiers, or subpaths),
  component duplicates and root collisions are case-insensitive,
  suppliers must be plain organization names (no
  `Organization:`/`Person:` spoofing), and license `WITH` takes
  only known SPDX exception ids after a simple license; the
  default SPDX namespace hashes components in canonical order
  over every field including supplier and kind; provenance URIs
  use a scheme allowlist (no `javascript:` builder ids), refuse
  userinfo and sensitive query parameters, builder/build-type
  ids must be query-free https, and secret-looking parameters
  never render into the statement; changelog insertion ignores
  headings inside code fences, requires descending version
  order and a newer-than-latest version, refuses unmatched
  Unreleased draft content instead of deleting/splicing it, and
  entries refuse HTML and `javascript:` links; prerelease
  bumping increments numeric identifiers of any magnitude
  without overflow downgrade; `package_version` ignores version
  lines inside string literals, comments, and nested blocks;
  DSSE envelopes accept only the in-toto payload type.
- Differential r2 hardening, fail-closed (breaking for inputs
  that previously slipped through): checksum artifact names
  refuse invisible/format characters (BOM, zero-width, word
  joiner, bidi overrides, exotic spaces); SBOM licenses refuse
  `NOASSERTION`/`NONE` inside expressions (standalone only),
  degenerate `LicenseRef-` idstrings, redundant parentheses,
  and nesting deeper than 16; changelog entries refuse
  reference-style links and link-definition entries, and
  insertion refuses pre-planted definitions for the new
  version/`Unreleased`, duplicate or unsafe-scheme definitions,
  and shortcut references through pre-existing definitions;
  the provenance credential scan normalizes before judging
  (percent/unicode/entity decoding, zero-width stripping,
  homoglyph folding, separator-split prefixes, base64/hex
  unwrapping, query/assignment pairs, `Authorization: Basic`),
  covering encoded parameter values, invocation ids, encoded
  sensitive query keys, and encoded builder-id query/fragment,
  and no longer traps on non-ASCII values. Provenance material
  sorting was probed at every size/order and renders each
  material exactly once (regression test added; no duplication
  reproduced).

- Differential r3 hardening, fail-closed (breaking for inputs
  that previously slipped through): provenance URIs refuse any
  fragment, raw or percent-encoded (`#token`, `#/cb?token=...`,
  `%23token=...`), on materials and source as well as builder
  ids, while the bare `git` user of `git+ssh://git@host/...`
  is legal again (username, not credential; the rest of the
  URI is still scanned); SBOM purl percent-encoding must be
  canonical (no `%61lpha` duplicate identity, no `%25`
  double-encoding such as `%252f`/`%252e%252e`); changelog
  insertion refuses unicode heading spoofs (NBSP/ZWSP/BOM/
  fullwidth/tab/multi-space `## [x.y.z]`, setext release
  headings) and entry text carrying unicode line separators,
  and `changelog_versions` reports skeleton headings;
  checksum duplicates are normalization-insensitive (NFC vs
  NFD spellings collide) and artifact names refuse tar/zip
  member hazards (colon drive/ADS, trailing dot, Windows
  reserved device names, >255-byte components).
  `scripts/release-gate.sh` takes one strict semver tag only
  (duplicate tag/flag and newline/ESC-bearing arguments are
  usage errors with sanitized echo), validates the package
  version format, uses `mktemp` instead of predictable temp
  paths, and refuses symlinks, whitespace/leading-dash
  filenames, duplicate `SHA256SUMS` entries, and a symlinked
  `SHA256SUMS`.

### Added

- Library shape for registry listing (bloodbank): the root manifest has
  no `entry`, declares `caps: []` (smallest true set), the example
  program lives in the `examples/` workspace member, and the toolchain
  is pinned in `workspace.blood`.
- Local tag+checksum release gate (`scripts/release-gate.sh`,
  `RELEASE-GATE.md`, `SHA256SUMS` with file-list completeness).
- Hardening with named negative tests: DSSE envelopes refuse empty or
  duplicate key ids and implausibly short signatures,
  `validate_provenance_release` requires digest-pinned source and
  materials, SBOMs refuse root-colliding components and nonsense SPDX
  license expressions with content-addressed SPDX namespaces and a
  single `TOOL_VERSION`, breaking-change footers count in
  non-conventional commits, and changelog duplicate detection
  normalizes `v` prefixes and build metadata. SBOMs carry the
  transitive dependency graph (`Component.depends_on`; root edges
  to direct components, per-component edges in CycloneDX and SPDX,
  unknown/self/duplicate/cyclic edges refused); sorting,
  duplicate checks, and checksum verification are O(n log n)
  (merge sort / merge-join) instead of pairwise O(n^2);
  `set_package_version` preserves tab indent and trailing
  comments. CI pins `actions/checkout` by full SHA, the Blood
  installer by SHA-256, and the runner image, enforced by the
  release gate.

- SHA-256 checksums manifests in GNU coreutils `sha256sum` format, with strict parsing (binary-mode marker, CRLF) and a matched / mismatched / missing / extra verification report.
- SBOM generation from one component list as CycloneDX 1.5 JSON and SPDX 2.3 JSON, with purls, SPDX license expressions, suppliers, and SHA-256 hashes.
- SLSA Provenance v1 statements (in-toto Statement v1) with subjects, external parameters, resolved dependencies including source git commit, and builder/invocation metadata; DSSE pre-authentication encoding and envelope packaging for caller-held signing keys.
- Strict SemVer 2.0.0 parsing, precedence comparison, and version bumping with prerelease labels and release-in-place semantics.
- Conventional commit parsing and next-version derivation, Keep a Changelog section generation and insertion, and `package.blood` version reading, rewriting, and bumping.

- `compare_semver_total` / `compare_semver_total_values`: an
  additive total order that breaks SemVer precedence ties by
  build metadata (no build first, then identifier-wise) for
  deterministic sorting/deduplication. `compare_semver`
  precedence is unchanged.

Tested with Blood toolchain 0.0.28.
