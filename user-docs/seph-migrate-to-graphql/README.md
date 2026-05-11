# `/seph-migrate-to-graphql` — User Documentation

A Sephora-internal Claude Code skill that takes a service repository and produces a complete, federation-ready GraphQL migration package: schema, DGS implementation code, tests, migration plan, security analysis, and quality-gate audit.

This documentation set is for engineers, architects, EMs, and security reviewers who will run, review, or consume the output of this skill.

---

## Documentation index

| # | Document | Audience | When to read |
|---|---|---|---|
| 1 | [01-getting-started.md](./01-getting-started.md) | Anyone running the skill | Before first invocation |
| 2 | [02-stage-by-stage.md](./02-stage-by-stage.md) | Subgraph owners, architects | During the run, to know what each stage does |
| 3 | [03-human-review-gates.md](./03-human-review-gates.md) | Reviewers (tech leads, architects, EMs, security) | When you're paged for a review |
| 4 | [04-output-package.md](./04-output-package.md) | Implementation team | After the skill finishes, to navigate the output |
| 5 | [05-troubleshooting.md](./05-troubleshooting.md) | Anyone hitting an error | When something goes wrong |
| 6 | [06-cross-team-coordination.md](./06-cross-team-coordination.md) | EMs, Architecture Council | When the skill surfaces a `cross_team_blocker` |

## Diagrams

PNG diagrams are at [`diagrams/png/`](./diagrams/png/) (Mermaid sources at [`diagrams/src/`](./diagrams/src/) for editing).

- [Pipeline overview](./diagrams/png/01-pipeline-overview.png) — All 9 stages with the 7 review checkpoints
- [Review gate flow](./diagrams/png/02-review-gate-flow.png) — Approve / reject loop pattern
- [Output package tree](./diagrams/png/03-output-package-tree.png) — Final deliverable structure
- [Cross-team coordination](./diagrams/png/04-cross-team-coordination.png) — How blockers propagate through the pipeline
- [Stage 3 schema review](./diagrams/png/05-stage3-schema-review.png) — Detail view of the highest-leverage human gate

---

## Quick reference: the 9 stages

```
Stage 1  sephora-gql-repo-discovery       👁  show & continue
Stage 2  sephora-gql-codebase-analyzer    ⏸  BLOCKING — tech lead + domain owner
Stage 3  sephora-gql-schema-generator     ⏸  BLOCKING — GraphQL architect + consuming-team lead
Stage 4  sephora-gql-schema-validator     [GATE] + 👁 auto-fix diff to architect
Stage 5  sephora-gql-code-generator       (no gate)
Stage 6  sephora-gql-test-generator       (no gate)
Stage 7  sephora-gql-migration-planner    ⏸  BLOCKING — EM + client teams
Stage 8  sephora-gql-security-analyzer    ⏸  BLOCKING — security / privacy
Stage 9  sephora-gql-quality-gate         [GATE] + 👁 stakeholders, delivery summary
```

Symbols: `⏸` = blocking (pipeline halts until you Approve in Claude Code) · `👁` = informational (pipeline continues, but you can interrupt) · `[GATE]` = automated pass/fail check that can also fail and stop the pipeline.

---

## Uploading this documentation to Confluence

These docs are written in **GitHub-flavored Markdown** with PNG image references. Confluence Cloud supports importing this content cleanly.

### Option A — Markdown macro (recommended for living docs)

1. Create a new Confluence page.
2. Type `/markdown` and select the **Markdown** macro.
3. Paste the `.md` file contents into the macro body.
4. Upload the referenced PNGs as page **Attachments** (Page tools → Attachments).
5. In the Markdown macro, the `![alt](./diagrams/png/X.png)` references won't auto-resolve — replace each with a Confluence image reference: type `/image` after publishing the macro and select the attached PNG, OR keep them inline as Confluence-rendered images by uploading first and editing the macro to use the attachment URL.

### Option B — Bulk import via Confluence "Import" (one-time migration)

1. From any Confluence space, click **Space settings → Content tools → Import**.
2. Select **Markdown** as the source format. (If your Confluence Cloud instance does not show this option, install the [Markdown for Confluence](https://marketplace.atlassian.com/) marketplace app.)
3. Zip the entire `user-docs/seph-migrate-to-graphql/` folder (including `diagrams/png/`) and upload.
4. The import preserves the directory structure as nested pages and attaches the PNGs automatically.

### Option C — One-page HTML export (for read-only sharing)

1. From a terminal: `pandoc 02-stage-by-stage.md -o stage-by-stage.html --standalone --self-contained` (embeds images inline).
2. Paste the HTML into a Confluence page using the **HTML** macro (requires the macro to be enabled by your Confluence admin).

### Image conventions used here

- All PNGs are rendered at **2400px wide** so they remain crisp on Confluence retina displays and don't pixelate when zoomed.
- Source `.mmd` files are checked alongside each PNG so future contributors can edit + re-render without guessing intent.
- Re-render command: `mmdc -i diagrams/src/<name>.mmd -o diagrams/png/<name>.png -b white -w 2400`.

---

## Versioning

This documentation tracks the skill version pinned in `~/.claude/skills/seph-migrate-to-graphql/SKILL.md`. When you bump the skill (new stages, new rules, new agents), update:

1. The relevant per-stage page in `02-stage-by-stage.md`
2. Any affected diagram in `diagrams/src/*.mmd` and re-render
3. The quick-reference summary above
4. The "Last reviewed" date below

**Last reviewed:** 2026-05-07
**Skill version:** 3.x (Federation 2.12, Rule 48 enforced, Claude Code velocity calibration applied)
