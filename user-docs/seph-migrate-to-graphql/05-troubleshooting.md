# 05 — Troubleshooting

A running list of issues seen in real migrations and how to fix them.

## Pre-flight failures

### `SKILL_ROOT not resolved`

**Symptom:** Stage 1 dies immediately with a message about path resolution.

**Cause:** Claude Code couldn't find the skill installed under `~/.claude/skills/seph-migrate-to-graphql/`.

**Fix:**
```bash
ls -la ~/.claude/skills/seph-migrate-to-graphql/SKILL.md
```
If the file isn't there, run the sync hook from a clone of `sephora-enterprise-context`:
```bash
bash hooks/sync-enterprise-context.sh
```
Then restart Claude Code.

### `repo not found` or `gh: 404`

**Cause:** GitHub MCP isn't authenticated, OR the repo URL is private to an org you don't belong to.

**Fix:**
```bash
gh auth status
```
If not logged in: `gh auth login`. If you don't have access to the org, request access first.

### `rover: command not found`

**Cause:** `rover` (Apollo Federation CLI) is required for Stage 4 composition validation.

**Fix:** the skill's MCP setup hook installs rover automatically; if it didn't:
```bash
brew install apollo/tap/rover
# OR
npm install -g @apollo/rover
```

---

## Stage-specific issues

### Stage 1 — graph context refuses to sync

**Symptom:** "Graph context older than 24h, sync failed."

**Cause:** GraphOS env vars not set or token expired.

**Fix:**
```bash
echo "$APOLLO_KEY"
echo "$APOLLO_GRAPH_REF"   # OR: APOLLO_GRAPH_REF_PROD
```
If empty or stale, regenerate the API key in GraphOS Studio and source it via your shell profile. Then either re-run the skill (it'll auto-sync) or manually:
```bash
rover supergraph fetch "$APOLLO_GRAPH_REF" > ~/.claude/skills/seph-migrate-to-graphql/graph_context/supergraph-schema.graphql
```

### Stage 2 — analyzer over-counts entities

**Symptom:** Stage 2 reports "47 owned entities" but you know your service has 5.

**Cause:** The analyzer inferred internal DTOs as candidates instead of true federated entities. Java `@Entity`-annotated JPA classes are particularly noisy.

**Fix:** Reject Stage 2 with feedback like:
> "Filter entity candidates to types returned by `@DgsQuery` / `@DgsMutation` resolvers OR exposed via REST controllers. JPA `@Entity` classes that are private to the service should NOT be candidates."

### Stage 3 — schema generator hallucinates fields

**Symptom:** A field in the generated schema doesn't exist in the source repo.

**Cause:** The agent inferred a field from naming conventions or the supergraph context but didn't anchor to source code.

**Fix:** Reject Stage 3 with:
> "Field `Cart.foo` doesn't exist in the source — search `cart-service/src/main/java/com/sephora/services/cart/dto/CartResponse.java` and remove fields not present there."

The anti-hallucination report at `03-schema/anti-hallucination-report.md` should already flag this as an OQ — confirm it's listed; if it's not, the agent's anti-hallucination protocol has a gap (worth filing as a skill bug).

### Stage 4 — `INVALID_FIELD_SHARING` on `Address` (or similar value type)

**Symptom:** Composition fails with `INVALID_FIELD_SHARING: Address.addressLine1 resolved from this-subgraph AND other-subgraph (other-subgraph defines Address WITHOUT @shareable)`.

**Cause:** Another subgraph (often `profile-service`) owns a non-`@shareable` `Address` with a legacy field shape; this subgraph adopts the canonical `Address @shareable` from `standard-components.md`.

**Fix:** The validator already handles this. It will:
1. Apply Rule 43 namespace renames where appropriate (e.g., `ShippingMethod` → `CartShippingMethod`)
2. Document irreducible cross-team conflicts as `cross_team_blockers[]`
3. Set `status: PASS-WITH-CROSS-TEAM-CAVEAT`, `deploy_blocking: true`

**You then need to:** open a coordination ticket with the owning team (e.g., profile-service) per [06-cross-team-coordination.md](./06-cross-team-coordination.md).

**Do NOT** rename your subgraph's value type to `<Cart>Address` to "work around" — that propagates the legacy debt forever.

### Stage 4 — quality score < 70 / GATE FAIL

**Symptom:** `validation-result.json` → `status: FAIL`, `quality_score: 62`.

**Cause:** Multiple rule failures (often including federation-rule violations like `@external` use, `extend type` syntax, or generic `id: ID!` fields).

**Fix:** Read `04-validation/validation-report.md`. Each failed rule has a fix recommendation. Hand-edit `03-schema/schema.graphql` per the recommendations and rerun from Stage 4.

### Stage 5 — generated `pom.xml` fails to build with `Java 17 vs Java 21` errors

**Symptom:** `mvn install` in `05-implementation/` errors with `class file has wrong version 65.0, should be 61.0` or similar.

**Cause:** **Rule 48 violation.** The code-generator inherited the source repo's Java 17 instead of upgrading to Java 21.0.4+. This should have been caught by the code-generator's hard gate; if it wasn't, file a skill bug.

**Fix:** Edit `05-implementation/pom.xml`:
```xml
<properties>
    <java.version>21</java.version>
    <maven.compiler.release>21</maven.compiler.release>
    <dgs.version>10.0.4</dgs.version>           <!-- NOT 8.x -->
    <federation.support.version>5.2.0</federation.support.version>
</properties>
<parent>
    <artifactId>spring-boot-starter-parent</artifactId>
    <version>3.3.5</version>                    <!-- NOT 3.1.x -->
</parent>
```
Then verify your local JDK is 21:
```bash
java --version    # should print "openjdk 21.x.x" or similar
```

### Stage 5 — resolvers return `Object`

**Symptom:** Generated `@DgsEntityFetcher` methods return `Object` instead of typed model classes.

**Cause:** `dgs-codegen-maven-plugin` was not wired AND no hand-written model classes exist (Rule 34 partial compliance).

**Fix:** This is documented in `05-implementation/README.md` as a Phase 1 manual TODO. You have two options:
1. Wire `dgs-codegen-maven-plugin` in `pom.xml` to auto-generate types from the schema
2. Hand-write POJOs in `src/main/java/com/sephora/services/<domain>/model/` for every owned entity

### Stage 6 — performance tests can't connect

**Symptom:** k6 or Artillery scripts error with `connection refused`.

**Cause:** The performance tests assume a running subgraph instance. They need either:
- A locally-started DGS app (`mvn spring-boot:run` in `05-implementation/`)
- A federated router running on top (for `federation-traversal.js`)

**Fix:** See `06-tests/performance/README.md` — it has the exact env vars and startup commands.

### Stage 7 — roadmap shows 24-30 weeks

**Symptom:** Phase totals look like a traditional sprint plan.

**Cause:** **Velocity calibration didn't apply.** This was a skill bug fixed in 2026-05-07 — Rule 48 commit added the calibration enforcement. If you see this, you're on a stale skill version.

**Fix:**
```bash
bash ~/RustroverProjects/sephora-enterprise-context/hooks/sync-enterprise-context.sh
```
Restart Claude Code, then Reject Stage 7 with feedback:
> "Roadmap is using traditional sprint estimates — apply Claude Code velocity calibration per agent spec; total should be 8-14 weeks."

### Stage 8 — security analyzer reports zero PII

**Symptom:** `pii-report.md` shows 0 PII fields detected, but the schema clearly has `email`, `firstName`, etc.

**Cause:** The analyzer expects `@pii` directive declarations to exist in the schema. If Stage 3 omitted them, Stage 8 has no input.

**Fix:** Reject Stage 3 (not Stage 8) with:
> "Schema is missing `@pii` annotations on customer-data fields. Add `@pii(level: STANDARD)` to all PII fields per `standard-components.md`."

Then Stage 8 will surface the populated annotations correctly.

### Stage 9 — empty deliverable directory FAIL

**Symptom:** `quality-gate-result.json` shows `failed_checks: ["empty_dir: 02-analysis/"]`.

**Cause:** A previous stage ran but didn't write all expected files (often a partial `Esc` interrupt).

**Fix:** The Stage 9 agent attempts self-correction by writing placeholder READMEs to empty dirs. If it can't (because the directory is genuinely missing required content), re-run from the affected stage.

---

## Pipeline-level issues

### Pipeline silently advances past a `⏸ BLOCKING` gate

**Symptom:** You expected Stage 3 to ask for approval but Stage 4 already started.

**Cause:** Either Claude Code didn't render the `AskUserQuestion` widget (rare UI bug) or the orchestrator skipped it (orchestration bug — file an issue against `skills/enterprise-skills/seph-migrate-to-graphql/SKILL.md`).

**Fix:** Stop the pipeline (`Esc`), restart from the stage that should have prompted you.

### Stage outputs appear in `/tmp/` instead of the migration package

**Symptom:** Files are written to `/tmp/...` somewhere instead of `<cwd>/<repo-name>-graphql-migration/`.

**Cause:** An agent ignored `OUT_DIR`. This was a bug in early skill versions and is explicitly forbidden by the agent specs now.

**Fix:** Move the files manually:
```bash
mv /tmp/<files> <cwd>/<repo-name>-graphql-migration/<correct-stage-dir>/
```
File a skill bug citing which agent wrote to `/tmp/`.

### Two parallel migrations clobber each other

**Symptom:** Files from migration A appear in migration B's output dir.

**Cause:** You ran two `/seph-migrate-to-graphql` invocations in the same Claude Code session (or two sessions in the same `cwd`).

**Fix:** Run sequentially. If you must run in parallel, use separate working directories:
```bash
mkdir ~/migration-A && cd ~/migration-A && /seph-migrate-to-graphql <repo-A>
# in another terminal
mkdir ~/migration-B && cd ~/migration-B && /seph-migrate-to-graphql <repo-B>
```

---

## Filing a skill bug

If you hit something not covered here:

1. Capture the agent's full last message (the one that errored)
2. Capture the relevant artifact (e.g., `04-validation/validation-result.json`)
3. Note the skill version (`grep -A2 "Skill version" ~/.claude/skills/seph-migrate-to-graphql/SKILL.md`)
4. Open an issue against the `add-gql-migration-skill` branch (or the current dev branch) of `sephora-enterprise-context` with:
   - **Repository being migrated**
   - **Stage where the failure occurred**
   - **Expected vs actual behavior**
   - **Logs/artifacts attached**
