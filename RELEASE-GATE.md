# Release gate — bloodstack-release

Status: **local gate prepared; not tagged, not published, not approved.**
Nothing in this repository has been pushed, committed, tagged, or
released by the gate work. The root package is a **library**
(`package.blood` has no `entry`, declares `caps: []`); the only
program shape is the demo under `examples/`.

Publish path (after the owner's single final approval):
**git tag → bloodbank → blood.supply**.

## Local gate (prepared, runnable now)

```bash
scripts/release-gate.sh              # verify tag/checksum/library gate
scripts/release-gate.sh v0.1.3 --with-tests
scripts/release-gate.sh --write-checksums   # regenerate SHA256SUMS locally
```

The gate fails closed on: root package gaining an `entry` or losing
`caps: []`; tag != `package.blood` version; examples version drift;
a non-empty Unreleased changelog section (any bullet style or
prose, not just "- "); top changelog release
heading != manifest version; toolchain 0.0.29 pin missing from
`workspace.blood`, CI, README, or CHANGELOG; README install pin
!= `@v<version>` (including `@v0.1`-style and branch pins);
duplicate manifest fields or block comments the gate parse
could diverge on; symlinks, FIFOs, and other special files;
`SHA256SUMS` missing, incomplete (file-list comparison, not
just content), stale, or failing fd-pinned digest verification.
With `--with-tests` it also runs `blood check`,
`blood test --release`, the `examples/` demo, and a clean consumer
that vendors this library as a workspace member. Note: a path
dependency outside the consumer checkout is refused by the
toolchain, so the true consumer install proof is the tagged
`blood pkg add` below — that is a final-gate item, not claimed here.

`SHA256SUMS` covers every file in the package except itself,
`.git/`, `.blood/` caches, and `.github/workflows/ci.yml`.
The workflow is excluded because workflow files cannot be
updated by the snapshot push path used for this repo: a sums
entry for the local (pinned) `ci.yml` could never verify
against the pushed tree, whose `ci.yml` predates the pinning.
The gate pin-checks `ci.yml` directly instead, and will fail
on the pushed tree until the pinned workflow is applied by a
push with workflow scope — that failure is honest, not waived.
Any other file change after generation must regenerate
`SHA256SUMS` or the gate (and tag CI) goes red.

## Final gate — Luna closing criteria (recorded, NOT executed here)

All of these need the owner's final approval batch first; none was
run by the local gate work:

1. Public commit with its SHA recorded.
2. Finding → hunk + named negative test mapping for every closed
   finding (the `negative: ...` tests in `tests.blood` are the
   named tests; the mapping table is produced at final review).
3. Public CI green on that exact SHA (test job + tag release-gate
   job running `scripts/release-gate.sh <tag> --with-tests`).
4. Differential review of the final diff.
5. Only then: create the `v<version>` git tag, let it flow to
   bloodbank / blood.supply, and prove a clean consumer install
   from the tag (`blood pkg add github:0xLulzSec/bloodstack-release@v<version>`).

## Honest remaining limits

- The credential scan (provenance parameters, invocation ids,
  URIs) is a normalization-aware heuristic — decoding,
  unwrapping, query/assignment and Basic-auth detection — not
  a proof that a value carries no secret.

- This package packages DSSE envelopes and can verify Ed25519
  signatures over the PAE (`dsse_verify_ed25519`,
  `dsse_envelope_json_verified_ed25519`); it does not sign.
  Plain `dsse_envelope_json` packaging is not verification.
  The signing identity choice (OIDC keyless vs builder key)
  is a final-gate decision. The example envelope uses a
  clearly-labelled demo signature that is not a real signature.
- SBOMs carry the transitive graph (`Component.depends_on`, root
  edges to direct components only, cycles refused); CycloneDX
  document `version` stays 1 per generated document, with
  content-addressed SPDX namespaces.
- CI supply chain is pinned: `actions/checkout` by full commit SHA
  (v4.4.0), the Blood installer downloaded to a file and verified
  against a pinned SHA-256 (`BLOOD_INSTALLER_SHA256`, fetched
  2026-12-31) before it runs, runner `ubuntu-24.04`.
  The gate fails on a mutable action tag, a missing installer
  checksum, curl-pipe-sh, or `ubuntu-latest`. Updating a pin is a
  deliberate, reviewed change.
- No GitHub Release job exists yet; creating one (with SBOM,
  provenance, and checksums as assets) is part of the approved
  publish step, not this local gate.
