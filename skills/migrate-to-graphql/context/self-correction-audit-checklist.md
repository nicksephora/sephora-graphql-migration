# Stage 9 Phase 2: Final Self-Correction & Quality Gate

**CRITICAL:** Before completing, perform a physical audit of all generated artifacts using tools. Do not rely on memory.

## 1. Physical Directory Audit (Use Glob or Bash)

- Verify ALL generated files are inside `{service}-graphql-migration/`, not floating in workspace root
- For Java/Spring Boot: verify `schema.graphqls` and `application.yml` are inside the migration folder's `implementation/src/main/resources/`. NEVER modify the repo's root `src/`.
- Move misplaced files with `Bash(mv)`
- For Java: ensure exactly ONE schema file in migration resources. Delete duplicates.
- **Empty Directory Fallback:** Check `__tests__/`, `cost-performance/`, and `implementation/.../dataloaders/`. If ANY are empty, manually write the missing code with the Write tool. Do NOT re-execute failing CLI tools or leave empty placeholders.
- **Unit Test Audit:** Check for tests in `implementation/src/test/` (Java) or `implementation/src/__tests__/` (TypeScript). If missing, generate them now.

## 2. Dynamic Anti-Hallucination Schema Audit (Use Read)

Read the final `schema.graphql` and verify:

### Domain Bleed Check
- Cross-reference `type Query` and `type Mutation` against actual REST endpoints from Stage 2 analysis
- If ANY operation was invented from a nested JSON array (e.g., `payments` query in cart service), delete it immediately
- If deleting leaves `type Query` empty, either delete the block entirely (valid in Fed 2) or add `_health: String`
- **CRITICAL:** If you delete a query/mutation from schema, also delete the corresponding resolver code from Stage 5 implementation

### Anti-Monolith Check
- Look for prefixed wrapper types (`CartCustomerProfile`, `CartItemProduct`) — replace with `@key` references
- Check edge types (e.g., `CartItem`) only contain relationship data, delegating details to entity references
- Find flattened entity properties (`customerName`, `customerEmail` on `Cart`) — delete and use entity references

### Supergraph Field Duplication Check
For EVERY referenced entity with more than key fields:
```bash
sed -n '/^type EntityName$/,/^}/p' $SKILL_ROOT/.cache/supergraph-schema.graphql
```
If another subgraph already provides a field via `@join__field`, delete it. Common violations: loyalty points (loyalty-service), payment methods (payment-service), profile data (profile-service).

### Cross-Domain Snapshot Type Check
Scan for types aggregating fields from multiple external domains. Delete entirely and replace with federation entity references.

### Strict Typing Check
Scan for `status`, `category`, `code`, `country`, `price`, `date`, `time` typed as `String`. Fix as follows:
- `status` / `category` / `code` / `type` → Enum (check `standard-components.md` first)
- `country` → `StandardCountry` enum, REDECLARED locally and matching the canonical definition VERBATIM (byte-for-byte identical: name, value set, value order, descriptions, casing, whitespace). Do NOT `@link` import; do NOT paraphrase descriptions; do NOT add values not in the canonical enum. See standard-components.md "How to integrate standard components".
- `price` / `amount` / `total` / `tax` / `discount` / `subtotal` → `Money` (`@shareable` value object)
- `*At` / `timestamp` / `*DateTime` (any field needing time-of-day or timezone) → `ZonedDateTime`
- Plain calendar-day fields (`birthDate`, `effectiveDate`, `expirationDate`) → custom `scalar Date` is acceptable; do NOT force `ZonedDateTime` if time-of-day semantics aren't actually needed (see `standard-components.md` `scalar ZonedDateTime` scope note)

### Documentation Check
Verify 100% of properties have `"""` descriptions. Add any missing ones.

### Authorization Check
- Mutations and sensitive queries must have `@authenticated` or `@policy`
- Verify these are in the `@link` import array
- Verify `@pii` is declared as custom directive, NOT in `@link`
- Scan `input` types: remove any `@authenticated`/`@policy` (use `@pii` instead)

### Cross-Domain Doc Block Check
Verify snapshot types have `"""TEMPORARY:..."""` at the type level, not as inline comments.

### Schema Sync After Fixes
If you edit `schema.graphql`, re-run the 5.2 schema copy to sync to framework-specific directory. Do NOT use manual `cp`.

## 3. Standard Components & Proposals Audit (Use Read/Edit)

- Re-read `~/.claude/agents/_reference/_shared/graphql/standards/standard-components.md`
- **Schema Validation:** Verify standard components used for temporal, geographic, bounded-value fields. Fix any generic `String` or hallucinated custom types.
- **Proposal Validation:** Check `standards_proposals/` against existing standards. Delete proposals that are semantic variations of existing standards.
- **Proposal Generation Audit:** Read `CANDIDATE-STANDARDS.txt`. If candidates exist, verify proposal files exist. If missing, generate the best candidate.
- **JSON Governance Audit:** If `scalar JSON` exists in schema, verify `JSON-FIELDS-PLATFORM-REVIEW.md` was generated. If missing, create it documenting why JSON was necessary.

## 4. Implementation Sanity Check

- Verify DataLoader classes exist for all entity relationships and list fields. Generate if skipped.
- **Security:** Verify `x-subgraph-shared-secret` middleware exists in server config. Generate if missing.
- **Telemetry YAML (Java Only):** If `application.yml` contains `apollo.federation.tracing.studio`, delete it. Router handles Studio.
- **Scalar Implementation Parity:** Each `scalar` declaration needs a corresponding implementation file. For Java/DGS: `@DgsRuntimeWiring` class per scalar. Generate missing ones.
- **Cross-Domain Query Deprecation:** Root queries returning data from another domain must be `@deprecated` with migration path.
- **Duplicate Enum Detection:** Scan for enums with 80%+ value overlap. Merge duplicates. Compare against supergraph enums and document differences.

## 5. Bootability & Config Coherence Audit (Rules 31–48)

- **Entry point present (Rule 31):** Java grep for `@SpringBootApplication`; TS grep for `.listen(`; Python grep for ASGI `app =`/`create_app`; Rust grep for `async fn main`. Exactly one match expected. If missing, generate the entry-point class/file before delivery.
- **Config-code coherence (Rule 32):** For Java, run `grep -rE '@Value\("\$\{[^}]+\}"\)'` over `implementation/src/main/java`; for each placeholder key, confirm it exists in `application.yml` AND `.env.example`. Conversely, every yml key under the service's config root MUST be referenced by code OR explicitly removed. Fix mismatches in-place — code, yml, and env in the same edit.
- **No stub upstream clients (Rule 33):** `grep -nE 'TODO: ?Replace placeholder|throw new UnsupportedOperationException|// *TODO: *endpoint'` over client classes. Any hit blocks delivery — implement against the REST inventory or delete the unused client.
- **Typed resolver returns (Rule 34):** Inspect each `@DgsData`/`@DgsQuery`/`@DgsMutation`/`@DgsEntityFetcher` (and framework equivalents). Owned entity fetchers MUST return concrete model types, not `Map<String,Object>`. Verify either `dgs-codegen-maven-plugin` is wired in `pom.xml` OR a model class exists for every owned entity. Reference-only entity fetchers (`Customer`, `Sku`, `MDMLocation` per registry) ARE allowed to return `{__typename, key}` maps.
- **Schema file parity (Rule 35):** `diff schema.graphql implementation/src/main/resources/schema/schema.graphqls` (or framework path) — must be byte-identical. If they differ, regenerate from a single source.
- **Removed-entity doc hygiene (Rule 36):** If this iteration removed any `@key` entity (compare to previous iteration or supergraph), grep the new schema for orphaned references in `"""..."""` docstrings. Update or remove.
- **Version & coordinate discipline (Rule 37):** If a previous iteration manifest exists, compare dependency versions and flag downgrades. Verify Maven `groupId` matches the Java package root (or npm `name` matches TS module path).
- **Test glob coverage (Rule 38):** Enumerate `implementation/src/test/**/*.java` (or framework equivalent). Confirm each file is matched by either the unit-test or integration-test phase glob in `pom.xml`/`package.json`. Add globs for any orphaned directories (`federation/`, `security/`, etc.).
- **Coverage plugin present (Rule 39):** Java grep `pom.xml` for `jacoco-maven-plugin` with `prepare-agent` + `report` executions. TS grep `package.json`/`jest.config.*` for `collectCoverage: true` or `c8`. Python grep `pyproject.toml`/`pytest.ini` for `--cov`. Rust grep `Cargo.toml` for `tarpaulin`/`llvm-cov`. Missing plugin = FAIL — Stage 9 test-validator can't evaluate coverage without it.
- **Resolver-schema shape resync (Rule 40):** For each `@DgsQuery` / `@DgsMutation` / `@DgsData` / `@DgsEntityFetcher` (or framework equivalent), parse the method signature's return type and confirm it maps to the current schema's declared return type for that operation. Common drift: schema collapsed N per-mutation payloads into one (e.g., `CartMutationPayload`) but resolvers still return the old `AddCartLineItemPayload`/`UpdateCartLineItemsPayload`/etc. types — these compile but fail GraphQL coercion at runtime. If using DGS codegen, regenerate types first, then re-verify.

## 6. Federation Hygiene Audit (Rules 41–47)

- **Single federation `@link` (Rule 41):** `grep -c '^  @link(url: "https://specs.apollo.dev/' schema.graphql` (or framework equivalent). For each schema, count federation-spec `@link` directives. Expect EXACTLY ONE for the federation namespace. FAIL if you find separate `@link(url: ".../authenticated/v0.1", ...)`, `.../requiresScopes/v0.1`, `.../policy/v0.1` blocks — these are pre-v2.5 patterns. Auto-merge into one federation `@link` with all directives in the import list.

- **Cross-subgraph relationship ownership (Rule 42):** For every field of type `[OtherSubgraphEntity!]!` or `OtherSubgraphEntity!` (where the type is `@key`-owned by another subgraph), verify the declaring subgraph owns the JOIN SEMANTICS. Heuristic: if the relationship is "this aggregate contains those items" (e.g., `ShippingGroup.lineItems`, `Cart.appliedPromotions`), the subgraph owning the ITEMS contributes the field to the aggregate. FAIL if a subgraph declares a `[OtherEntity!]!` field whose data it doesn't have access to without calling back to another subgraph. Suggest the federation extension pattern (declare `type OtherEntity @key(...) { existingKey: ID! newField: [LocalEntity!]! }` in this subgraph).

- **`@shareable` discipline (Rule 43):** Scan for `@shareable` on every type. For each, verify: (a) NO `@key` (entities cannot be shareable); (b) ALL fields are scalar / enum / `@shareable` value object / referenced federated entity (no domain types); (c) the type appears in `standard-components.md` OR is an obvious value object candidate (no identity, recurs cross-subgraph). FAIL on any `@shareable` domain aggregate (`CostSummary`, `OrderTotals`, `Customer`, `Cart`, `LineItem`) with a recommendation to either pick an owner OR rename one to acknowledge they're conceptually different aggregates. A `@shareable` added by a previous validator iteration to fix `INVALID_FIELD_SHARING` is the classic anti-pattern — re-evaluate ownership instead of paving over it.

- **Auth directive correctness (Rule 44):**
  - `grep -nE '@requiresScopes\(scopes: \[\[.*"client".*\]\]\)' schema.graphql` — FAIL on any match. `client` scope for session presence is an anti-pattern; replace with `@authenticated`.
  - `grep -nE '^  [a-z]+\(.*\): [A-Z][a-zA-Z]+!? *$' schema.graphql | grep -v '@authenticated\|@policy\|@requiresScopes'` over Mutation block — FAIL on any unprotected mutation on cart/checkout/profile/payment/order types.
  - For every `@policy(policies: [["loggedIn"]])` operation, verify the input contains a `clientId: ID!` field (loggedIn requires a clientId variable to perform the ID match). FAIL on `loggedIn` applied to operations without clientId — degrade-suggest `@authenticated` OR add the clientId arg.
  - **Bare recognized2/recognized3 lock out higher-trust users (Rule 44b):** `recognized2`, `recognized3`, and `loggedIn` are EXACT matches on `profileSecurityStatus` (2, 3, 4 respectively), not floors. A status-4 (`loggedIn`) user does NOT pass a `recognized2` check. FAIL any `@policy(policies: [["recognized2"]])` or `@policy(policies: [["recognized3"]])` written WITHOUT the upper-inclusive OR set — auto-suggest expansion to `@policy(policies: [["recognized2"], ["recognized3"], ["loggedIn"]])` (the canonical pattern for "any non-guest user with clientId-match"). Same fix for owner-or-agent variants: `@policy(policies: [["recognized2"], ["loggedIn"]])` (missing recognized3) or `@policy(policies: [["loggedIn"], ["callCenterAgent"]])` (missing recognized2/recognized3 owners) → expand to include all three trust levels on the owner side. **Bare `[["loggedIn"]]` is allowed ONLY** for ops that specifically require freshly-authenticated BI status: saved-card lifecycle (`selectPaymentCard`, `editPaymentCard`, `deletePaymentCard`, reads of saved-card lists) and sensitive profile identity fields (`User.email`, `User.phoneNumber`). For everything else (cart line-item edits, shipping address updates, promo apply/remove, init-checkout, BI-reward redemption, cart merge, profile-bound order history, generic `addPayment` of new instruments), use the OR set. **Why:** writing `[["recognized2"]]` on a cart-modify operation locks out the very status-3/4 users you most expect to be transacting; this was a systemic generator failure mode in v3.0.0-era schemas.
  - **Agent-flow misclassification (name + description heuristic):** FAIL `@policy(policies: [["loggedIn"]])`, `@policy(policies: [["recognized2"]])`, or `@policy(policies: [["recognized3"]])` on any operation whose name matches `^agent[A-Z]` (e.g., `agentAddCartPayment`) OR whose schema description matches `/csr agent|call.?center agent|on behalf of|agent flow|agent\/csr/i` (e.g., NCR mutations described as "CSR agent creates a replacement order"). Auto-suggest `@requiresScopes(scopes: [["callCenterAgent"]])`. **Why:** `loggedIn`/`recognized2`/`recognized3` enforce `JWT.clientId == variables.clientId`, but in agent flows the JWT belongs to the agent and the `clientId` variable holds the CUSTOMER's id — the match fails every call, locking the agent out at runtime while passing the input-shape audit above.
  - **Agent-flow misclassification (dual-id input shape):** FAIL when an operation uses any `@policy(policies: [["loggedIn"]])` / `[["recognized2"]]` / `[["recognized3"]]` AND its input contains BOTH a customer `clientId` AND an agent-identifier field (`csrId`, `agentId`, `staffId`, `associateId`). The dual-id input is the dead-giveaway signature of an agent-on-behalf-of-customer flow. Auto-suggest `@requiresScopes(scopes: [["callCenterAgent"]])`. If the operation is genuinely "owner OR agent" (not agent-only), suggest `@policy(policies: [["loggedIn"], ["callCenterAgent"]])` instead.
  - For every `@requiresScopes` directive, verify all identifiers are STAFF role claims (`callCenterAgent`, `storeAssociate`, `admin`, etc.). FAIL on `client` (handled above) or any non-staff identifier — re-classify as `@authenticated` or `@policy`.
  - NEVER apply auth directives to `input` types.

- **No DataLoaders/fetchers/resolvers for referenced entities (Rule 45):** Cross-check every generated resolver class against the entity registry.
  - For each `@DgsEntityFetcher(name = "X")` / `__resolveReference` for `X` / `resolve_reference` in class `X`: verify `X` is OWNED or EXTENDED by this subgraph per `entity-registry.json`. FAIL if `X` is REFERENCED — delete the file.
  - For each `@DgsDataLoader(name = "X*")`: verify the batch loader returns OWNED data. A loader keyed by `skuId` or `productId` or `clientId` that returns only `{__typename, key}` stubs is dead code (router doesn't call it) — delete. A loader for an extended field (e.g., `CartByClientIdDataLoader` powering the `Customer.activeCart` extension) is correct.
  - For each `@DgsData(parentType = "X")` field resolver: verify `X` is OWNED or EXTENDED, and if EXTENDED, verify the field name is one this subgraph contributes. FAIL if `X` is REFERENCED — the field belongs on the owning subgraph.
  - **Already-loaded child collections (eager-load shadow):** For every generated DataLoader on a child collection of an OWNED parent type (e.g., `<ChildCollection>By<ParentId>DataLoader` powering `<Parent>.<childField>`), trace the parent's primary loader (`<Parent>ServiceImpl.get<Parent>(...)` or equivalent in the legacy service code). FAIL the DataLoader if the parent's loader already populates that child collection on the returned aggregate (look for `<service>.process(context)` calls, `<delegate>.set<ChildField>(...)`, or DTO fields populated inline). Two telltales: (a) the legacy parent DTO has the child field as a populated `private List<…>` (not lazy-loaded); (b) the DataLoader's TODO references a service method (e.g., `list<Children>By<ParentId>(id)`) that does not exist on the cited service class — the generator hallucinated it because the real load path is `process()`-style aggregate population, not per-id query. Suggested fix: delete the DataLoader, delete the corresponding `@DgsData` resolver, and let DGS auto-resolve via the parent's getter. Keep the DataLoader ONLY when the legacy code genuinely makes a separate per-id call (rare on aggregates). **Why:** generators infer DataLoader patterns from schema shape (list-typed child of an entity → "looks expensive, needs batching"), but child collections of an aggregate are usually loaded eagerly by the aggregate's primary loader, making the DataLoader at best dead code (zero-batch overhead) and at worst a 500 (unwirable TODO).
  - Common past failure: stub DataLoaders (`SkuStubBy*`, `ProductStubBy*`, `CustomerStubBy*`, `MdmLocationStubBy*`) generated under a "for completeness" rationale. Delete all of them.

- **Complete files, no snippets (Rule 46):**
  - `find implementation -name '*-additions.*' -o -name 'pom-additions.xml' -o -name 'application-yml-additions.yml'` — FAIL on any match.
  - `grep -rE '# *ADD THIS TO YOUR EXISTING|# *MERGE INTO YOUR' implementation/` — FAIL on any match.
  - Verify every module has a complete `pom.xml` (or `package.json` / `Cargo.toml` / `pyproject.toml`) that a human can `mvn package` / `npm install` / `cargo build` directly.
  - Verify every module's `application.yml` is complete (server.port, DGS config, federation tracing, actuator, datasource, resilience4j) — not a snippet.

- **Canonical framework layout (Rule 47):** For Java/DGS, the per-module tree MUST match `framework-layouts.md` exactly. FAIL on:
  - Capitalized directory names at module root (`DataFetchers/`, `EntityResolvers/`, `DataLoaders/`)
  - Schema files outside `src/main/resources/schema/`
  - Source files outside `src/main/java/<reverse-dns-package>/`
  - Missing `pom.xml` at module root
  Auto-relocate misplaced files where unambiguous; FAIL if the structure can't be auto-fixed.

- **Version Floor Compliance (Rule 48):** Parse the generated build manifest and verify EVERY version pin is at-or-above the "Sephora Version Constraints" floor in `schema-standards.md`. This is the most common downstream-defect of the code-generator agent — inheriting source-repo legacy versions instead of upgrading. For Java:
  - `<java.version>` and `<maven.compiler.release>` ≥ 21 (and ≥ 21.0.4 if patch-pinned)
  - `<spring-boot-starter-parent>` version ≥ 3.3.0 (NOT 3.1.x even when source repo uses it)
  - `<dgs.version>` ≥ 10.0.4 AND < 11.0.0 (standards explicitly carve out 11.x)
  - `<federation.support.version>` (federation-graphql-java-support) ≥ 5.2.0, explicitly declared (don't rely on DGS BOM transitive)
  - Maven enforcer `requireMavenVersion` ≥ 3.9.9
  For TypeScript/Node, Rust, Python: per "Sephora Version Constraints" section in `schema-standards.md` (when added).
  FAIL on ANY below-floor pin. The error MUST identify which version is below floor, what the floor is, and link to Rule 48 in `schema-standards.md`. Auto-fix is to bump the pin to the floor (or the latest stable patch within the major-version boundary if known).
  **Common failure pattern**: agent reads source repo's `pom.xml` (Java 17 + Spring Boot 3.1.5 + DGS 8.0.1) and copies those values into the generated pom — that's a hard FAIL, even if the agent claims "matches source repo". The migration's job is to UPGRADE.

## Completion Gate

Do NOT conclude the migration until all checks above are actively verified and corrected.
