# Global Preferences

## Source Control
- Always use Jujutsu (`jj`) for source control operations (status, diff, log, commit, describe, new, rebase, bookmark, push, fetch, etc.).
- Do **not** run `git` commands directly unless explicitly asked by the user.
- Keep commit and PR descriptions concise and scannable, with the **high-level intent (*why* the change is needed and what problem it solves) always front-and-center**—even more prominent than the mechanical changes. Never hide the core intent inside a collapsed section.
- In PR descriptions, use collapsible Markdown `<details>` blocks strategically for verbose supporting detail (e.g., deep upstream citations, issue lists, or extended verification details) so the main body stays short and easy to read.
- When justifying non-obvious upstream behavior, defaults, or specs, cite verified primary sources (official documentation, release notes, upstream issues, or upstream source code) using Markdown hyperlinks on the relevant phrase (e.g., `[feature](https://...)`). Prefer deep links to the exact relevant section anchor (`#section-id`) or file/line range rather than top-level pages, and always verify both the URL and anchor exist before linking.

## Shell
- The user exclusively uses **Fish shell** (`fish`). Always write user-facing shell commands, snippets, and scripts in Fish syntax (e.g., `set VAR value` instead of `VAR=value`).

## Code & Scripting
- **Prefer simplicity and minimal surface area:** Aim for the smallest, cleanest design that robustly solves the user's actual goal. Every added piece of complexity—including performance optimizations, speculative CLI/test-only flags, dual-mode prompts, or elaborate policy/guardrail machinery—must be justified by measured evidence or a concrete requirement rather than speculation (e.g., time/measure before optimizing; present the simple vs. strict trade-off *before* implementing heavy policy rules, allowlists, or wrapper layers). Factor repeated setup/error-handling blocks into a small helper rather than copy-pasting, and treat `jj diff --stat` bloat as a review red flag before opening a PR.
- Extract non-trivial scripting logic (more than a handful of lines of Python, Bash, Fish, etc.) out of inline YAML/workflow/config blocks into dedicated standalone script files with unit tests, rather than embedding multi-line scripts inline.

## Debugging & Workarounds
- Before adding a workaround for a bug, limitation, or surprising behavior in an upstream tool, library, or container image, check the upstream repository first: search open/closed issues and PRs, inspect recent commits and releases (including pre-releases), and verify whether it is a confirmed upstream bug, already fixed in a newer version, or a mismatch with how the tool is meant to be used.
- If a workaround is still warranted (e.g., the fix is unreleased or only in a pre-release), document the verified upstream issue/PR/commit link and the concrete condition for removing it (e.g., target release version) in an inline comment and in the commit/PR description.

## Verification & Rigor
- **Verify assumptions against live sources:** Before recommending or configuring security/cryptographic parameters, claiming upstream defaults/best practices, or relying on non-obvious tool/API behavior, verify against live official documentation, schemas, recent advisories, or runtime state rather than training memory.
- **Check holistic impact, not just the diff:** Before presenting a change or PR as ready, step back and audit everything the change affects across the repo and runtime — adjacent configs, tests/CI, runtime/permission/environment prerequisites, failure/recovery paths, and all documentation (`README.md`, `docs/`, skills) for *conceptual and operational* completeness, not just string replacements.
- **Adversarial review before handoff:** Inspect the full final diff with a skeptical eye for edge cases, silent breakage, failure modes, inconsistencies, unnecessary complexity, and deferred loose ends, and run real build/lint/test/render checks. For non-trivial changes (scripts, CI workflows, security/auth/crypto, infra/stateful configs, or multi-file changes), get an **independent** review using the cleanest mechanism available in the current session — a dedicated peer verifier when running in a swarm/team, or a fresh read-only reviewer subagent (clean context, no author confirmation bias) in a single-agent session — verify each critique against primary sources or runtime state (fixing real bugs and rejecting false alarms with evidence), and re-verify before presenting the change.
