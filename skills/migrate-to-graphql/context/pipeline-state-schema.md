# `pipeline-state.json` — Authoritative Schema

The migration pipeline persists its progress to `<OUT_DIR>/pipeline-state.json` so it can be paused and resumed across Claude Code sessions. This file is the single source of truth for "what stage are we on" — agents and the orchestrator both read and write it via the rules below.

## Location

```
<cwd>/<repo-name>-graphql-migration/pipeline-state.json
```

The file is created by the orchestrator at the START of Stage 1 (or at restart-from-beginning) and updated at the END of every stage and at every gate decision.

## Schema (version 1)

```jsonc
{
  // ── Identity & versioning ────────────────────────────────────────
  "version": 1,                                  // schema version of THIS file (bump on breaking changes)
  "skill_version": "3.x",                        // value from $SKILL_ROOT/SKILL.md frontmatter — used for drift warnings on resume
  "repo": "Sephora-US-Digital/<repo-name>",      // canonical org/repo identifier
  "subgraph_name": "cart-checkout-service",      // chosen subgraph name (set after Stage 2.5 if topology decision made; null until then)
  "out_dir": "/abs/path/to/<repo>-graphql-migration",  // absolute path to the migration package root

  // ── Lifecycle timestamps (all ISO-8601 UTC) ──────────────────────
  "started_at": "2026-05-07T18:00:00Z",
  "last_updated_at": "2026-05-07T19:30:00Z",     // updated on every state-file write
  "current_stage": 5,                            // the stage about to run OR currently in progress

  // ── Per-stage state (always all 9 stages keyed as strings) ──────
  "stages": {
    "1": {
      "status": "completed",                     // "pending" | "in_progress" | "completed" | "failed" | "paused"
      "agent": "sephora-gql-repo-discovery",
      "started_at": "2026-05-07T18:00:00Z",
      "completed_at": "2026-05-07T18:05:00Z",
      "gate_decision": "auto-continued"          // "pending" | "approved" | "rejected" | "paused" | "auto-continued" | "no-gate"
    },
    "2": {
      "status": "completed",
      "agent": "sephora-gql-codebase-analyzer",
      "started_at": "2026-05-07T18:05:00Z",
      "completed_at": "2026-05-07T18:25:00Z",
      "gate_decision": "approved",
      "approved_at": "2026-05-07T18:30:00Z",     // when the human reviewer clicked Approve
      "iteration_count": 1                        // number of doer-reviewer rounds (1 = no rejection)
    },
    "2.5": {
      "status": "completed",                     // skipped if topology decision wasn't required
      "subgraph_decision": "MONOLITH",           // or "SPLIT" with chosen subgraph names
      "approved_at": "2026-05-07T18:32:00Z",
      "gate_decision": "approved"
    },
    "3": {
      "status": "completed",
      "agent": "sephora-gql-schema-generator",
      "started_at": "2026-05-07T18:32:00Z",
      "completed_at": "2026-05-07T19:05:00Z",
      "gate_decision": "approved",
      "approved_at": "2026-05-07T19:10:00Z",
      "iteration_count": 2,                       // human rejected once, agent re-ran with feedback
      "feedback_history": [                       // each entry corresponds to one rejection
        "Order ownership should be in order-service, not cart"
      ]
    },
    "4": {
      "status": "completed",
      "agent": "sephora-gql-schema-validator",
      "started_at": "2026-05-07T19:10:00Z",
      "completed_at": "2026-05-07T19:25:00Z",
      "gate_decision": "auto-continued",
      "validation_status": "PASS-WITH-CROSS-TEAM-CAVEAT",
      "quality_score": 82,
      "auto_fix_count": 7,
      "composition_retries": 5
    },
    "5": {
      "status": "in_progress",
      "agent": "sephora-gql-code-generator",
      "started_at": "2026-05-07T19:25:00Z"
      // no completed_at while in_progress
    },
    "6": { "status": "pending" },
    "7": { "status": "pending" },
    "8": { "status": "pending" },
    "9": { "status": "pending" }
  },

  // ── Cross-team blockers carried forward from Stages 4 + 8 ───────
  "cross_team_blockers": [
    {
      "type": "shareable_value_object_conflict",
      "entity": "Address",
      "owner": "profile-service",
      "required_action": "profile-service must adopt @shareable + canonical shape per standard-components.md",
      "deploy_blocking": true,
      "discovered_at_stage": 4,
      "discovered_at": "2026-05-07T19:20:00Z"
    }
  ],

  // ── Pause metadata (only populated when status: "paused") ───────
  "paused_at_stage": null,                       // integer 1-9 OR null
  "paused_reason": null                          // free-text from user OR auto-generated
}
```

## Field semantics

### `status` values per stage

| Value | Meaning | Set by |
|---|---|---|
| `pending` | Stage has not started; no work done | Initial creation; resume detection |
| `in_progress` | Agent is currently running | Orchestrator at agent spawn |
| `completed` | Agent returned successfully; outputs on disk; gate (if any) resolved | Orchestrator after gate decision |
| `failed` | Agent returned an error OR a `[GATE]` stage hard-failed | Orchestrator on agent error |
| `paused` | User selected "Pause — resume later" at this stage's gate | Orchestrator on Pause selection |

### `gate_decision` values per stage

| Value | Meaning | Applies to |
|---|---|---|
| `pending` | Agent finished but the human hasn't decided yet | All stages with gates |
| `approved` | Human reviewer clicked Approve on a BLOCKING gate | Stages 2, 2.5, 3, 7, 8 |
| `rejected` | Human clicked Reject; will be overwritten when next iteration's gate fires | Stages 2, 2.5, 3, 7, 8 (transient) |
| `paused` | Human clicked Pause; pipeline exited cleanly | Any stage with a gate |
| `auto-continued` | Human clicked Continue at a SHOW & CONTINUE gate, OR the orchestrator auto-advanced (60-second-window exception) | Stages 1, 4, 9 |
| `no-gate` | Stage has no human-review widget | Stages 5, 6 |

## Atomic-write requirement

The orchestrator MUST update this file using the write-then-rename pattern so a crash or interrupt mid-update does NOT corrupt the resume state:

```
1. Read current state into memory
2. Apply update
3. Write to <OUT_DIR>/pipeline-state.json.tmp
4. fsync
5. Rename <OUT_DIR>/pipeline-state.json.tmp → <OUT_DIR>/pipeline-state.json
```

If the rename step is interrupted, the user is left with EITHER the old file OR the new file — never a partial write. Resume detection treats a missing/corrupt file as "no state" and offers Restart from beginning.

## When the orchestrator writes the file

| Trigger | What changes |
|---|---|
| Stage 0 starts a fresh run | Create file with all stages `pending`, `current_stage: 1`, `started_at` populated |
| Stage 0 resumes an existing run | No write; only reads |
| Stage 0 archives an existing run (Restart from beginning) | Old file moved to `<OUT_DIR>.archived-<ts>/pipeline-state.json`; new file created |
| Agent for stage N is about to spawn | `stages.N.status: "in_progress"`, `stages.N.started_at`, `stages.N.agent`; bump `current_stage: N`; update `last_updated_at` |
| Agent for stage N returns successfully | `stages.N.status: "completed"`, `stages.N.completed_at`; gate-specific fields (validation_status, quality_score, etc.); `gate_decision: "pending"` if gate is BLOCKING, `"auto-continued"` if SHOW & CONTINUE auto-advances, `"no-gate"` for stages 5/6 |
| Human clicks Approve at a BLOCKING gate | `gate_decision: "approved"`, `approved_at`; bump `iteration_count` if applicable |
| Human clicks Reject at a BLOCKING gate | `gate_decision: "rejected"` (transient — will be overwritten when re-spawn completes); append feedback to `feedback_history`; bump `iteration_count` |
| Human clicks Pause at any gate | `gate_decision: "paused"`, `paused_at`, `paused_at_stage: N`, `paused_reason` (optional); pipeline exits |
| Human clicks Continue at a SHOW & CONTINUE gate | `gate_decision: "auto-continued"` |
| Stage 4 detects a cross-team blocker | Append to `cross_team_blockers[]` |
| Stage 9 quality-gate audit modifies a prior stage's status (e.g., self-correction) | Update that stage's fields; preserve all timestamps |

## Drift handling on resume

When Stage 0 detects an existing state file, it checks:

| Condition | Action |
|---|---|
| `last_updated_at` is within 60 seconds | Refuse to start — concurrent run suspected |
| `last_updated_at` is within 30 days | Normal resume options |
| `last_updated_at` is > 30 days old | WARN about supergraph/registry drift; default option becomes "Restart from beginning" |
| `skill_version` mismatches current skill | WARN; recommend re-running stages affected by version-specific rule changes (e.g., Rule 48 added in v3.x → re-run Stage 5 if skill_version < 3.x) |
| `version` (schema version) mismatches current schema | If forward-compatible (current > file), upgrade in place. If backward-incompatible, refuse and instruct user to start fresh or hand-migrate |
| Source repo's default-branch HEAD differs from when Stage 1 ran | Stage 1's freshness check warns; user can choose to re-run Stage 1 or accept stale data |

## Inspecting the state manually

The file is plain JSON. Useful one-liners:

```bash
# Where am I?
jq '.current_stage, .stages[(.current_stage|tostring)]' <OUT_DIR>/pipeline-state.json

# Show all completed stages with timestamps
jq '.stages | to_entries | map(select(.value.status == "completed")) | map({stage: .key, completed_at: .value.completed_at, decision: .value.gate_decision})' <OUT_DIR>/pipeline-state.json

# List unresolved cross-team blockers
jq '.cross_team_blockers[] | select(.deploy_blocking == true)' <OUT_DIR>/pipeline-state.json

# How long since last update?
jq -r '.last_updated_at' <OUT_DIR>/pipeline-state.json
```

## Forward compatibility

When this schema needs breaking changes (new required fields, restructured `stages`), bump `version` and document the migration path here. Past schemas remain readable by their original skill version.
