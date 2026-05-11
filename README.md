# sephora-graphql-migration

Specialized tooling for REST→GraphQL service migrations and federated schema generation at Sephora.

This repo contains:
- The **`seph-migrate-to-graphql` skill** — a 9-stage pipeline that produces a migration package (schema, roadmap, deprecation plan, client impact, security analysis) from a REST service.
- **9 `sephora-gql-*` agents** that implement the pipeline phases (codebase analysis, schema generation, validation, migration planning, code generation, test generation, security analysis, quality gate, repo discovery).

## What this repo is NOT

It is not the source of GraphQL governance. Federation rules, the entity registry, schema standards (R1–R48), and standard components (`Money`, `Address`, country/locale enums, `ZonedDateTime`) live in [`sephora-enterprise-context`](https://github.com/Sephora-US-SharedServices/sephora-enterprise-context). This repo's skill and agents **read** that material at runtime; they never duplicate or fork it.

## Setup

**Prerequisite**: `sephora-enterprise-context` must be set up first. The migration skill won't function without its governance content.

```bash
# Install sephora-enterprise-context first (one-time)
git clone git@github.com:Sephora-US-SharedServices/sephora-enterprise-context.git ~/workspace/sephora-enterprise-context
bash ~/workspace/sephora-enterprise-context/setup.sh

# Then install this repo
git clone git@github.com:Sephora-US-SharedServices/sephora-graphql-migration.git ~/workspace/sephora-graphql-migration
bash ~/workspace/sephora-graphql-migration/setup.sh
```

Windows:

```powershell
powershell -ExecutionPolicy Bypass -File setup.ps1
```

After both are set up, restart Claude Code. Both repos auto-sync on session start.

## How to use

In Claude Code, invoke the migration skill:

```
/seph-migrate-to-graphql
```

The skill walks the 9-stage pipeline and produces a migration package under your project's working directory. Engineers then take that package, write a one-pager around it, and feed it into the SDLC pipeline (in `sephora-enterprise-context`) as Stage 0/1 input.

See `skills/seph-migrate-to-graphql/QUICKSTART.md` for the fast path and `skills/seph-migrate-to-graphql/SKILL.md` for full reference.

## Layout

```
.
├── CLAUDE.md                                # Repo-scoped Claude Code instructions
├── README.md                                # This file
├── setup.sh / setup.ps1                     # Thin wrappers
├── hooks/
│   ├── sync-graphql-migration.sh            # Main sync (Bash)
│   └── sync-graphql-migration.ps1           # Main sync (PowerShell)
├── .github/CODEOWNERS
├── skills/seph-migrate-to-graphql/               # The skill
└── agents/                                  # 9 sephora-gql-* agents + _reference/
```

## Dependency contract with sephora-enterprise-context

The migration skill and all 9 agents `Read` GraphQL governance from `~/.claude/agents/_reference/_shared/graphql/` — the path where `sephora-enterprise-context`'s session-start hook syncs the governance files. Specifically:

| Reference path | Purpose |
|---|---|
| `~/.claude/agents/_reference/_shared/graphql/entity-registry.json` | Authoritative entity ownership map (used by schema-generator and -validator) |
| `~/.claude/agents/_reference/_shared/graphql/standards/standard-components.md` | Money, Address, country/locale enums, ZonedDateTime — reused verbatim, never redefined |
| `~/.claude/agents/_reference/_shared/graphql/standards/error-formatting.md` | Service Error Contract wire format |
| `~/.claude/agents/_reference/_shared/graphql/standards/authorization-policies.md` | Production scopes & policies for `@requiresScopes` / `@policy` |
| `~/.claude/agents/_reference/_shared/graphql/federation-rules.md` | Federation 2 patterns and entity classifications |
| `~/.claude/agents/_reference/_shared/graphql/schema-standards.md` | Rules R1–R48 |

If `sephora-enterprise-context` is not synced, the migration skill commands will fail with a clear error pointing the user at setup.

## Contributing

See `CLAUDE.md` for content rules, agent file structure, and PR conventions.