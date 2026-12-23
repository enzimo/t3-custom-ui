# Deferred Work and Decisions

Deferred technical work and unresolved technical decisions. Lessons from failures belong in `GOTCHAS.md`.

## Open decisions

None.

## Deferred work

- **Newer Captains.** This repository starts from Captains `b46a8c3`. Upstream has since added a one-line installer and captains that work together. Deferred because both touch files changed here. Revisit when those features are wanted.
- **Tests in CI.** The unit tests need a T3 Code checkout with its packages installed, so GitHub only runs the personal-details check. Revisit when outside pull requests arrive.
- **Dependency fixes for other versions.** `src/patches/0.1.17-dependencies.patch` applies to T3 Code 0.1.17 only. Check whether they are still needed when supporting a newer version.
- **Screenshots.** `media/` was shot from the real app on a separate demo server with made-up threads, by hand. A script would make them easy to refresh. Never take them from a real profile.
- **Translations.** The text Captains and this project add is English only.
