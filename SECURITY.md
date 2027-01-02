# Security Policy

`bloodstack-release` (`bloodstack_release`) — Supply-chain release tooling in pure Blood: SHA-256 checksums manifests, CycloneDX and SPDX SBOM JSON, SLSA-style provenance statements with DSSE envelopes, and semantic-version / changelog tooling.

This package follows the
[Bloodstack umbrella security policy](https://github.com/0xLulzSec/bloodstack/blob/main/SECURITY.md).
Where this file is stricter, this file wins for this package.

Blood is early pre-alpha, and this package inherits that reality.
This package uses Blood's `std.crypto` SHA-256 for checksums, and
no TLS. That cryptography is unaudited upstream; nothing here is
audited or certified. Signing is the caller's job: this package
produces DSSE PAE bytes and envelopes, it holds no signing key and
performs no signature verification.
Do not treat a green test or lint result from this package as a
security audit of your own code.

## Reporting a vulnerability

**Do not open a public issue for a security vulnerability.**

Report it privately. If this repository's GitHub private
vulnerability reporting form is enabled (Security tab → Report a
vulnerability), use it. Otherwise use the private contact below.

> Private security contact: **anonymous@rebirth666.com**.

A useful report includes:

- the package name and exact version, and the Blood toolchain version
  (`blood --version`);
- the affected component and the security property that fails;
- a minimal reproduction: code, configuration, and steps;
- the impact you observed, and the conditions needed to trigger it.

Please do not include real credentials, tokens, or private data from
third parties. Redact secrets and use synthetic values.

## Responsible disclosure

- Coordinated-disclosure window: **90 days** from the private report,
  or until a fix is released, whichever comes first. If a fix needs
  longer, maintainers will say so in the private thread and agree a
  new date with the reporter.
- Do not access, modify, or exfiltrate data that is not yours while
  testing. Test against your own installation and your own data.
- Do not run denial-of-service tests against infrastructure you do
  not own.
- Good-faith reporters are credited in the advisory and changelog,
  unless they ask not to be named.
- There is currently **no paid bug-bounty program**.

## What to expect from maintainers

Targets for an independently maintained project, not an SLA:

| Step | Target |
|---|---|
| Acknowledge a private report | within 7 days |
| Confirm or dispute the issue, with reasoning | within 14 days |
| Fix released, or a dated plan shared with the reporter | within 90 days |
| Public advisory with the fix | together with the fixed release |

## Supported versions

| Scope | Supported |
|---|---|
| This package | The **latest released version**, on the Blood toolchain version stated in its release notes. |
| Older releases | **Not supported.** Security fixes land in a new release; upgrade to the latest. |
| Unreleased branches and forks | Not supported. |
| Before the first tag | Only the current `main`; no version is labeled shipped. |
| Blood itself | Upstream — report toolchain vulnerabilities to the Blood project. |

## Declared surface

- Capabilities (`caps`): none (`caps: []`)
- FFI / native bridges: none
- Dependencies: none (`deps: []`)
- External services / data leaving the machine: none — no I/O of its own; callers supply artifact bytes, component
  metadata, timestamps, and signatures

A checksums manifest, SBOM, or provenance statement generated here
proves only that these documents were produced from the inputs
supplied — not that the inputs were the real release artifacts.
Verify checksums/signatures against a trusted source before use and
fail closed on mismatch; never let artifact names or metadata from
an untrusted build inject entries into a manifest unchecked.

Anything beyond this declared surface is a defect; report it as above.

## Scope

In scope: this package's code and its published release artifacts.
Out of scope: the Blood toolchain itself (report upstream),
third-party services this package merely connects to, and
vulnerabilities that require an attacker to already control the
machine, the deployment environment, or the application's own
secrets. When in doubt, report privately and let maintainers triage.
