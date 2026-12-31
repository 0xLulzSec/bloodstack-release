# Changelog

All notable changes to this package are documented in this file.
The format follows Keep a Changelog, and versions follow semantic versioning.

## [Unreleased]

- Library shape for registry listing (bloodbank): removed `entry` from the
  library manifest, declared `caps: []` (smallest true set; see manifest),
  moved the example program to the `examples/` workspace member, and pinned
  the toolchain in `workspace.blood`.

## [0.1.0] - 2026-12-31

### Added

- SHA-256 checksums manifests in GNU coreutils `sha256sum` format, with strict parsing (binary-mode marker, comments, CRLF) and a matched / mismatched / missing / extra verification report.
- SBOM generation from one component list as CycloneDX 1.5 JSON and SPDX 2.3 JSON, with purls, SPDX license expressions, suppliers, and SHA-256 hashes.
- SLSA Provenance v1 statements (in-toto Statement v1) with subjects, external parameters, resolved dependencies including source git commit, and builder/invocation metadata; DSSE pre-authentication encoding and envelope packaging for caller-held signing keys.
- Strict SemVer 2.0.0 parsing, precedence comparison, and version bumping with prerelease labels and release-in-place semantics.
- Conventional commit parsing and next-version derivation, Keep a Changelog section generation and insertion, and `package.blood` version reading, rewriting, and bumping.

Tested with Blood toolchain 0.0.28.
