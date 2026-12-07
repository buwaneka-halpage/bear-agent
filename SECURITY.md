# Security policy

## Reporting a vulnerability

Please don't open a public issue for security problems. Report them privately through
[GitHub's private vulnerability reporting](https://github.com/buwaneka-halpage/bear-agent/security/advisories/new).

Include what you found, how to reproduce it, and what an attacker could do with it.
You should get a first reply within a week.

## Scope

Things we especially want to hear about:

- a way for the agent to change, trash or attach to notes without the approval card when the policy is "Ask before changes" or "Read only"
- a way around the "Only tags" / "Exclude tags" privacy scope
- a `bearagent://` link that does something harmful without user action
- files read from outside the staging folder by the `attach_file` MCP server

Problems in Bear, `bearcli` or Claude Code themselves should go to Shiny Frog or Anthropic.
