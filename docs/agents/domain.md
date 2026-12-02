# Domain docs

This is a single-context repository: `GLOSSARY.md` at the root and ADRs under `docs\adr\`.

## Before exploring

Read `GLOSSARY.md` and the ADRs relevant to the area being explored. Use the glossary's terms in issues, hypotheses, test names and design discussions.

If a domain document is absent, continue without creating an empty placeholder. Domain modeling creates documents when terms or decisions are actually resolved.

## Changes and conflicts

Use domain modeling to resolve genuine vocabulary gaps. Keep glossary definitions free of implementation details.

Surface conflicts with accepted ADRs rather than silently overriding them. Add an ADR only for a consequential, non-obvious trade-off that is costly to reverse.

## Project checks

The existing automated project-check command is `pwsh -NoProfile -File .\scripts\test-all.ps1`. It runs the PowerShell and Node test files; no separate build command is configured.

Historical automated evidence: on 2026-12-01, all 16 test files passed. This does not establish live SDK/CLI behavior, native model selectability or company permission enforcement.
