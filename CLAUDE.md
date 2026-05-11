# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What This Repository Is

This is **sephora-graphql-migration** — Sephora's specialized tooling for REST→GraphQL service migrations and federated schema generation. It contains the `seph-migrate-to-graphql` skill (a 9-stage pipeline that produces a migration package: schema, roadmap, deprecation plan, client impact, security analysis) and 9 supporting `sephora-gql-*` agents.

**This repo is the toolchain. It is NOT enterprise governance.** GraphQL governance — federation rules, entity registry, schema standards (R1–R48), standard components (Money, Address, country/locale enums) — lives in [`sephora-enterprise-context`](https://github.com/Sephora-US-SharedServices/sephora-enterprise-context) under `agents/_reference/_shared/graphql/` and `architecture-principles/graphql-*.md`. This repo's agents and skill **read** that material at runtime; they never duplicate or fork it.

### When to Work in This Repository

**DO work here when:**
- Improving the `seph-migrate-to-graphql` skill (commands, prompts, framework templates)
- Updating the 9 `sephora-gql-*` migration agents (codebase analysis, schema generation, validation, etc.)
- Adding new framework templates for the migration's code-generation step
- Updating the migration pipeline's stage registry or output contract

**DO NOT work here when:**
- Editing federation rules, entity registry, or standard components — those belong in `sephora-enterprise-context`
- Adding or modifying `architecture-principles/graphql-*.md` files — same
- Adding general-purpose GraphQL skills (e.g., schema documentation, MCP-readiness) that aren't migration-specific — those go in `sephora-enterprise-context/skills/enterprise-skills/`

## Repository Structure

```
sephora-graphql-migration/
├── CLAUDE.md                                # This file
├── README.md                                # Public-facing overview
├── setup.sh / setup.ps1                     # Thin wrappers → hooks/sync-*
├── hooks/
│   ├── sync-graphql-migration.sh            # Main sync (Bash)
│   └── sync-graphql-migration.ps1           # Main sync (PowerShell)
├── .github/
│   └── CODEOWNERS
├── skills/
│   └── seph-migrate-to-graphql/                  # The skill: SKILL.md + commands/ + context/ + templates/
└── agents/
    ├── sephora-gql-codebase-analyzer.md     # 9 agents at agents/ root
    ├── sephora-gql-migration-planner.md
    ├── sephora-gql-quality-gate.md
    ├── sephora-gql-repo-discovery.md
    ├── sephora-gql-schema-generator.md
    ├── sephora-gql-schema-validator.md
    ├── sephora-gql-security-analyzer.md
    ├── sephora-gql-test-generator.md
    ├── sephora-gql-code-generator.md
    └── _reference/sephora-gql-*/            # Per-agent schemas, examples, configs
```

## Hard Dependency: sephora-enterprise-context

The migration skill and all 9 agents read GraphQL governance from a synced checkout of `sephora-enterprise-context` at runtime. The hook script verifies this dependency is satisfied before declaring the sync successful.

**Required**: a synced `sephora-enterprise-context` checkout at `$SEPHORA_WORKSPACE_ROOT/sephora-enterprise-context/` (default `~/workspace/sephora-enterprise-context/`). The session-start hook in that repo also syncs governance files into `~/.claude/agents/_reference/_shared/graphql/` — that synced location is the canonical path the skill and agents `Read` from.

**If the dependency is missing or stale**, the migration skill's commands will fail with a clear error message pointing the user at `sephora-enterprise-context`'s setup instructions.

### Hook Scripts

The `hooks/` directory contains a single sync script in both Bash (`.sh`) and PowerShell (`.ps1`). **When modifying any hook script, always apply the same change to both versions.** They must stay in sync. Hook errors are logged to `~/.claude/hooks/hook-errors.log`.

The hook does NOT register MCP servers, configure environment variables, or set up `SEPHORA_PROJECT_DOCS` — those are sephora-enterprise-context's responsibility. This hook only:
1. Verifies sephora-enterprise-context is checked out and current
2. Syncs `agents/` → `~/.claude/agents/` (additive — does not touch `_reference/_shared/`)
3. Syncs `skills/seph-migrate-to-graphql/` → `~/.claude/skills/seph-migrate-to-graphql/`
4. Verifies Apollo Rover CLI is installed (used by the migration pipeline)

## Content Rules

- **agents/**: Each agent is a flat `.md` file with YAML frontmatter at the `agents/` root. Reference material (schemas, examples, configs) lives in `_reference/sephora-gql-<agent>/`. Changes are treated as production changes.
- **skills/seph-migrate-to-graphql/**: The skill is a self-contained directory with `SKILL.md`, `commands/`, `context/`, `templates/`, `docs/`. Path references inside the skill point at `~/.claude/agents/_reference/_shared/graphql/...` for governance content (NOT at any local `graph_context/` or `context/` copy).

**File naming**: lower-case hyphenated for all files except where existing conventions mandate otherwise (`.github/CODEOWNERS`, etc.).

## The 9 Migration Agents

Each agent owns one phase of the REST→GraphQL migration pipeline. The skill's orchestrator (`SKILL.md`) coordinates them.

| Agent | Phase |
|-------|-------|
| `sephora-gql-repo-discovery` | Discover target repo, sync graph context from GraphOS/Confluence, load entity registry |
| `sephora-gql-codebase-analyzer` | Extract REST endpoints, GraphQL schemas, OpenAPI specs, entity candidates |
| `sephora-gql-schema-generator` | Generate federation-compliant GraphQL schema with anti-hallucination guards |
| `sephora-gql-schema-validator` | Validate schema against 16 enterprise rules + supergraph composition |
| `sephora-gql-migration-planner` | Roadmap, REST→GraphQL mapping, deprecation plan, client impact analysis |
| `sephora-gql-code-generator` | Resolvers, DataLoaders, error formatting, federation tracing per framework |
| `sephora-gql-test-generator` | Federation integration tests, performance tests, executable test infra |
| `sephora-gql-security-analyzer` | PII / CCPA / PCI-DSS validation, N+1 detection, caching strategy |
| `sephora-gql-quality-gate` | Final validation checklist, self-correction audit |

## Setup

```bash
# macOS/Linux — clones repo (if not already cloned), syncs agents/skill, installs auto-sync hook
bash setup.sh

# Windows
powershell -ExecutionPolicy Bypass -File setup.ps1
```

**Prerequisite**: sephora-enterprise-context must be set up first. The migration skill won't function without its governance content.

## Git Workflow

- Branch naming:
  - `agent/<agent-name>/<description>` — single agent changes
  - `skill/<area>/<description>` — migration skill changes (commands, templates, prompts)
  - `feature/<description>` — cross-cutting changes
  - `fix/<description>` — bug fixes
- PR title format: `feat(agent/<name>): <what changed>` or `feat(skill/<area>): <what changed>`
- Conventional commits: `feat`, `fix`, `docs`, `chore`, etc.
- One agent or one skill area per PR; include test evidence (before/after sample outputs) for behavior changes
- Keep `Last updated` dates current in agent files and skill `SKILL.md`

**Breaking changes** (artifact paths, agent I/O contracts, skill command names):
- Mark commit with `BREAKING CHANGE:` in commit message footer
- Coordinate with active migration projects using affected agents

## Source-of-Truth Hierarchy

```
sephora-enterprise-context     ← Layer 1: governance (federation rules, entity registry, standards)
         ↓
sephora-graphql-migration      ← THIS REPO: REST→GraphQL migration toolchain
         ↓
Per-migration package          ← Output: schema.graphql, roadmap, deprecation plan, client impact
         ↓
sephora-project-docs           ← Engineer wraps the migration package in a project intent doc
         ↓
sephora-enterprise-context     ← /seph-sdlc consumes the project doc, runs the SDLC pipeline
```

The migration toolchain produces a **document package**, not running code. Engineers feed that package into the SDLC pipeline (in sephora-enterprise-context) as Stage 0/1 input.

## Key References

- `skills/seph-migrate-to-graphql/SKILL.md` — main entry point for the migration skill
- `skills/seph-migrate-to-graphql/QUICKSTART.md` — fast path for first-time users
- `skills/seph-migrate-to-graphql/commands/graphql/` — sub-commands the skill orchestrator calls
- `agents/_reference/sephora-gql-<agent>/` — per-agent schemas, examples, config docs
- **In `sephora-enterprise-context` (dependency)**:
  - `architecture-principles/graphql-federation.md` — Federation 2 rules, scalars, composition gate
  - `architecture-principles/graphql-entity-ownership.md` — entity ownership, `@key`, registry
  - `agents/_reference/_shared/graphql/entity-registry.json` — authoritative ownership map
  - `agents/_reference/_shared/graphql/standards/standard-components.md` — Money, Address, country/locale enums