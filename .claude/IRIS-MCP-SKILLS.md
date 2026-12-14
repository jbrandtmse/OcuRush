# IRIS MCP skills in this project

Copied on 2026-12-01 from the skills pack of the IRIS MCP Server Suite, version 1.3.0 (`@iris-mcp/client-config`, MIT), as written by `iris-mcp-clients skills install --client claude-code`. These are plain copies: the installer does not track them here, and an update means copying a newer version by hand.

## What is here

- `.claude/rules/iris-mcp-objectscript-pre-write.md`: the always-on ObjectScript checklist, read before writing ObjectScript.
- Six knowledge skills in `.claude/skills/`: `iris-mcp-objectscript-gotchas`, `iris-mcp-objectscript-error-handling`, `iris-mcp-objectscript-sql`, `iris-mcp-objectscript-unit-tests`, `iris-mcp-system-classes` and `iris-mcp-interoperability`. They are reference material on the language and the system classes; none of them calls a tool or names a server.
- `.claude/skills/iris-mcp-objectscript-sql/IRIS-MCP-THIRD-PARTY-NOTICES.md`: the licence notice for the adapted SQL skill. Keep it with that skill.

## What was left out, and why

The pack's 12 workflow skills are not installed: `edit-and-test-class`, `deploy-and-test-class`, `provision-project-environment`, `promote-environment-change`, `recover-stuck-production`, `resend-failed-messages`, `run-external-backup`, `audit-security-posture`, `check-system-health`, `diagnose-slow-query`, `trace-message-flow` and `find-patient-messages`. Their steps call the MCP tools without naming a target, so they would act on the MCP servers' default instance, and some run tests or operations on a live instance. In this project, Rule 21 of `_bmad/custom/skill-rules.md` decides which instance an agent may use and where tests run, and these skills would compete with it.
