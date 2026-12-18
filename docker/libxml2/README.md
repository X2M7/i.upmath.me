# Local Debian libxml2 backports

CI fetches the exact authenticated Debian 13 source and matching original Debian
binary. The recorded source and patch checksums are checked before the offline
build. Ubuntu binary packages are not used. If Debian supersedes these sources,
review the new official package before changing pins or removing the backports.

- CVE-2026-6653: runtime-only Canonical backport, imported from Noble,
  upstream 463bbeeca1805b5c4828f50d0fefc4eebaf620df.
- CVE-2026-86140, CVE-2026-74860, CVE-2026-86138, CVE-2026-86142, CVE-2026-86143
  and CVE-2026-86144: exact patches from signed Noble source
  `2.9.14+dfsg-1.3ubuntu3.10`. See [USN-8787-1](https://ubuntu.com/security/notices/USN-8787-1)
  and [USN-8910-1](https://ubuntu.com/security/notices/USN-8910-1).
- The runtime does not build or ship the Python bindings affected by CVE-2026-74860.
- Debian's advisory scanner may still report these CVEs for this local build.
  No advisory is suppressed. Passing functional checks is not a release approval.

## SVG dependency note

SVGO 4.1.0 still requests css-what 7 directly and through css-select. On Node
24 the application pins css-what 8.1.0 for those paths, which makes Yarn Classic
print an explicit range warning. The audit is not suppressed. Normal selector,
SVG viewBox, and native rendering regressions cover the adapter while upstream
does not yet declare the patched range. Remove the override once a compatible
SVGO release resolves css-what to a fixed version without it.
