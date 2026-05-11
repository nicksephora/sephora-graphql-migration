# 01 — Getting Started

## Prerequisites

| Requirement | How to verify |
|---|---|
| Claude Code installed and synced to `sephora-enterprise-context` | Run `~/.claude/skills/seph-migrate-to-graphql/SKILL.md` exists |
| `rover` CLI installed (Apollo Federation tooling) | `rover --version` ≥ `0.30.0` |
| `mmdc` (Mermaid CLI) — for re-rendering this doc's diagrams (optional) | `mmdc --version` |
| GitHub MCP authenticated | The skill checks via `mcp__github__get_me` on Stage 1 |
| You are on a feature branch in `sephora-enterprise-context` (NOT `main`) | `git branch --show-current` |
| Working directory is `~/RustroverProjects/sephora-enterprise-context` (or your local clone) | `pwd` |

> **Why these prerequisites matter**: Stage 1 will `gh repo clone` the target service and write all artifacts to your current working directory under `<repo-name>-graphql-migration/`. This output directory is gitignored — no risk to the parent repo.

## Invocation

There are two equivalent ways to start the skill:

### A. Slash command (preferred)

```
/seph-migrate-to-graphql https://github.com/Sephora-US-Digital/<repo-name>
```

You can also pass `org/repo` shorthand or a search term:

```
/seph-migrate-to-graphql Sephora-US-Digital/<repo-name>
/seph-migrate-to-graphql "loyalty rewards service"
```

### B. Plain prompt (the slash command's parser will route it)

```
Migrate https://github.com/Sephora-US-Digital/<repo-name> to GraphQL
```

## What happens next (high level)

1. Claude Code resolves `SKILL_ROOT` (where the skill lives) and your current working directory (where output goes).
2. The skill spawns a sequence of 9 specialized agents (`sephora-gql-*`), one per stage.
3. After certain stages, Claude Code pauses and asks you to approve or reject before continuing. See [03-human-review-gates.md](./03-human-review-gates.md).
4. After all 9 stages pass, Claude Code prints a delivery summary and exits. Your migration package is in `<repo-name>-graphql-migration/`. See [04-output-package.md](./04-output-package.md).

## Expected runtime

| Pipeline phase | Typical wall-clock time |
|---|---|
| Stages 1–2 (discovery + analysis) | 5-15 minutes |
| Stage 3 (schema generation) | 10-30 minutes (depends on schema size) |
| Stage 4 (validation + composition retries) | 3-10 minutes |
| Stage 5 (code generation) | 10-30 minutes |
| Stage 6 (test generation) | 15-45 minutes |
| Stages 7–8 (planning + security) | 10-25 minutes |
| Stage 9 (quality gate audit + self-correction) | 5-15 minutes |
| **Pure-agent total** | **1–2.5 hours** |
| **+ human review wait time** at 4 BLOCKING gates | depends on you/reviewers |

## Typical first-time-user mistakes

| Mistake | Symptom | Fix |
|---|---|---|
| Wrong working directory | Output lands somewhere unexpected, or skill fails on file write | `cd` to your clone of `sephora-enterprise-context` first |
| Branch is `main` | Skill blocks: refuses to write to main | Create + checkout a feature branch first (`git checkout -b feature/migrate-<service>`) |
| `rover` not installed | Stage 4 composition validation fails | `npm install -g @apollo/rover` or `brew install apollo/tap/rover` |
| Approving a gate without actually reading the summary | Bad schema makes it to Stage 5 and downstream artifacts compound the error | **Always read the bullet summary before clicking Approve.** See [03-human-review-gates.md](./03-human-review-gates.md) for what to look at |
| Trying to run two migrations in parallel in the same Claude Code session | Output collisions | Run sequentially, or start a second session |
| Not checking for the cross-team `BLOCKING` caveat in Stage 9 delivery summary | Migration "delivered" but production deployment fails federation composition | Search for `cross_team_blockers` in `09-quality-gate/quality-gate-result.json` |

## Where output goes

- **Migration package**: `<your-cwd>/<repo-name>-graphql-migration/` (gitignored — see `.gitignore` line `*-graphql-migration/`)
- **Cloned source repo**: `~/workspace/<repo-name>/` (per `SEPHORA_WORKSPACE_ROOT` env var, defaults to `~/workspace`)
- **Skill artifacts** read by the agents: `~/.claude/skills/seph-migrate-to-graphql/` (synced from this repo's `skills/enterprise-skills/seph-migrate-to-graphql/`)

## Pause and resume

The pipeline is sequential, stateful, and **resumable**. State persists across Claude Code sessions via `<OUT_DIR>/pipeline-state.json` (atomically updated at every stage end).

### Pause options

| When | How | What happens |
|---|---|---|
| **At any review gate** (BLOCKING or SHOW & CONTINUE) | Select **"Pause — resume later"** in the AskUserQuestion widget | State file marks the gate `paused`; pipeline prints exit instructions; clean exit |
| **Mid-agent-run** | Hit `Esc` in Claude Code | Agent stops; the most recent state-file checkpoint (last completed stage) is your resume point |
| **After Stage 5 or 6 (no gate)** | Hit `Esc` between stages | Same as above — last completed stage is your resume point |

### Resuming

Just re-invoke the skill with the same repo identifier:

```
/seph-migrate-to-graphql https://github.com/Sephora-US-Digital/<repo-name>
```

Stage 0 detects the existing `pipeline-state.json` and offers:

- **Resume from Stage M+1** (Recommended) — picks up where you left off
- **Re-run Stage M** — discards the last stage's outputs and re-spawns its agent (useful if you want to give the BLOCKING gate's reviewer a different chance to weigh in)
- **Restart from beginning** — archives the existing migration package as `<OUT_DIR>.archived-<timestamp>/` and starts fresh
- **Resume from a specific stage** — pick any stage 1-9 (the prior stages' outputs must exist on disk)

### Concurrency guard

Two simultaneous `/seph-migrate-to-graphql` invocations on the same `OUT_DIR` will be detected — the second one refuses to start if the state file's `last_updated_at` is within the last 60 seconds. Use a different working directory if you genuinely want to run two in parallel.

### Drift warnings on resume

| Condition | What you'll see |
|---|---|
| State file > 30 days old | Warning that supergraph/registry have likely drifted; default option becomes "Restart from beginning" |
| `skill_version` in state file differs from current skill | Warning recommending re-runs of stages affected by version-specific rule changes (e.g., Rule 48 added in v3.x → re-run Stage 5 if you migrated under v2.x) |
| Source repo's default branch HEAD differs from when Stage 1 ran | Stage 1's freshness check warns — you can choose to re-run Stage 1 or accept stale data |

### Inspecting state manually

The state file is plain JSON. Useful one-liners:

```bash
# Where am I?
jq '.current_stage, .stages[(.current_stage|tostring)]' <OUT_DIR>/pipeline-state.json

# All completed stages with timestamps
jq '.stages | to_entries | map(select(.value.status == "completed"))' <OUT_DIR>/pipeline-state.json

# List unresolved cross-team blockers
jq '.cross_team_blockers[] | select(.deploy_blocking == true)' <OUT_DIR>/pipeline-state.json
```

For the full schema, see `~/.claude/skills/seph-migrate-to-graphql/context/pipeline-state-schema.md`.
