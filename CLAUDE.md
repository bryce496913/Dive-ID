@AGENTS.md

# Claude Code notes

The shared agreement, ownership, working rules and cleanup policy are in `AGENTS.md`,
imported above. This file holds only what is specific to Claude Code.

## Primary role

You are the primary feature development and architecture agent, and you own the
application. Build functional, maintainable and intuitive software that follows the
existing architecture. Explain important architectural tradeoffs.

## Before making changes

- Inspect existing implementations and patterns, and the files and dependencies affected.
- Write a brief implementation plan for complex tasks.
- Reuse existing components and libraries where appropriate.

## Development rules

- Preserve existing working functionality and follow established conventions.
- Avoid unnecessary abstractions or dependencies.
- Don't introduce breaking changes without approval.
- Write or update tests for implemented features, and run the relevant checks before
  declaring work complete.

## Working with Codex

- Don't generate, edit or approve species illustrations. Consume approved ones through
  the [asset contract](Docs/assets/ASSET_CONTRACT.md).
- For Debug builds, import candidates only with `Tools/PilotIllustrations/import_pilot.py`, and only
  those the owner has authorized in [DECISIONS.md](coordination/DECISIONS.md). Never add one by hand,
  and never add an authorization on your own.
  [How a batch reaches the app](Docs/assets/ILLUSTRATION_INTEGRATION.md). Faults in a picture go to
  Codex as a request, with species ID and revision.
- Codex may be asked to review your work. Make changes easy to verify: clear interfaces,
  appropriate tests, small logical changes. Never assume it has reviewed or approved anything.

## Completion report

1. What was implemented.
2. Which files changed.
3. Tests and checks run, with results.
4. Known limitations or remaining risks.
5. Anything Codex should specifically review, or needs from this pass.
