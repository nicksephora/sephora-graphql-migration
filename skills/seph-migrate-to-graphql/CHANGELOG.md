# Changelog

All notable changes to the seph-migrate-to-graphql skill will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## Version History

### v3.0.2 (2026-05-08) — **VERBATIM emphasis on standard-enum redeclaration**

Reviewer follow-up to v3.0.1: tightened the wording on standard-enum redeclaration to emphasize VERBATIM (byte-for-byte) match. The v3.0.1 wording said "byte-equivalent" and was correct, but was easy to read as "approximately equivalent" — the reviewer's clarification is that the redeclaration must be character-for-character identical to the canonical definition (no description rewrites, no value reordering, no whitespace adjustments, no "local style" adaptations).

Updated:
- `context/schema-standards.md` "Sephora Enterprise Standards" rule and Rule 23 — uses "VERBATIM" + explicit enumeration of what must match (name, value set, value order, descriptions character-for-character, casing, whitespace, blank lines)
- `graph_context/standards/standard-components.md` "How to integrate standard components" — added a "What 'verbatim' means" subsection and a "Why redeclare-not-import" explanation; operational guidance to copy-paste the canonical block directly rather than retyping
- `graph_context/ENHANCED-VALIDATION-RULES.md` Rule 5 inverse case — added validator guidance to flag local redeclarations that diverge from canonical text (MUST-FIX for structural divergence, SHOULD-FIX for cosmetic)
- `context/self-correction-audit-checklist.md` Strict Typing Check `country` row — explicit "VERBATIM" + "do NOT paraphrase" guidance

No behavior change for byte-equivalent local redeclarations. Behavior change for diverging redeclarations: the standards-checker will flag any divergence from the canonical text. Cosmetic divergences (description typos, whitespace) become SHOULD-FIX; structural divergences (wrong name, missing/extra values, wrong order) become MUST-FIX or BLOCKER per composition-conflict risk.

### v3.0.1 (2026-05-08) — **Standards clarifications: redeclare-not-import for standard enums; ZonedDateTime scope**

Two rule clarifications surfaced during a human review of `/analyze-graphql-proposal 981` (TaxService onboarding). The underlying rules implied behaviors that conflicted with current Sephora convention; clarified across four files.

- **Standard enums REDECLARE locally, not `@link` import** — clarified in:
  - `context/schema-standards.md` "Sephora Enterprise Standards" rule (Type System Rules)
  - `context/schema-standards.md` Rule 12 (EXACT @link IMPORTS) — added scope note that standard enums/scalars are NOT in the `@link` import list
  - `context/schema-standards.md` Rule 23 (SUPERGRAPH TYPE DEDUPLICATION) — added explicit exception for standard enums/scalars
  - `graph_context/standards/standard-components.md` — added new top-level "How to integrate standard components" section explaining the redeclare model and byte-equivalence requirement
  - `graph_context/ENHANCED-VALIDATION-RULES.md` Rule 5 — added inverse-case scope note prohibiting `@link` import as remediation for standard enums/scalars
- **`ZonedDateTime` mandate covers DATETIME, not plain calendar dates** — clarified in:
  - `context/schema-standards.md` "Standard Scalars First" rule
  - `context/schema-standards.md` Rule 16 ("NO STRING DEFAULTING FOR KNOWN PATTERNS") `date`/`time` row split into datetime vs date-only guidance
  - `graph_context/standards/standard-components.md` `scalar ZonedDateTime` — added explicit Scope/NOT-covered subsection
  - `context/self-correction-audit-checklist.md` "Strict Typing Check" — expanded to differentiate datetime fields (mandate `ZonedDateTime`) from date-only fields (custom `scalar Date` acceptable)

No rule renumbering, no breaking changes — these are clarifications to existing rules. Behavior change for `analyze-graphql-proposal` and `seph-migrate-to-graphql` agents: the components-checker and standards-checker will no longer flag correctly-redeclared standard enums as BLOCKER, and the standards-checker will no longer flag custom `scalar Date` for date-only fields as MUST-FIX.

### v3.0.0 (2026-04-27) - **Agent Pipeline Architecture**
- **BREAKING: Refactored monolithic 21-step script into 9-stage agent pipeline**
- **9 specialized agents**: repo-discovery, codebase-analyzer, schema-generator, schema-validator, code-generator, test-generator, migration-planner, security-analyzer, quality-gate
- **Stage registry**: `agents/_contracts/gql-migration-stage-registry.json` defines pipeline topology
- **Sequential execution**: Strict stage ordering with gate stages (4, 9) blocking on failure
- **Stage-relative numbering**: Internal workflow steps now use `{stage}.{step}` format (e.g., `5.1` instead of `Step 10A`); legacy step references removed from all agent files, context files, and legacy commands
- **Client migration guides removed**: Platform-specific guides (React, iOS, Android, Vue) removed from output package and template directory; client impact analysis covers migration guidance
- **Audit checklist renamed**: `step21-audit-checklist.md` → `self-correction-audit-checklist.md` to avoid naming collision with removed Step 21 (multi-service coordination, removed in v2.44)
- **Legacy commands updated**: All 13 standalone commands in `commands/graphql/` updated from legacy step references to stage-relative references
- **Template cleanup**: `MIGRATION-ROADMAP.md` template references to client migration guides replaced with generic client migration documentation
- **Version reference fix**: Corrected phantom "v2.49" references to v3.0.0

### v2.44 (2026-04-02) - **Step 21 Removal (Coordination Consolidation)**
- **Step 21 removed**: Eliminated redundant "Multi-Service Coordination" step (added in v2.26)
- **Rationale**: Step 4A already handles coordination with simpler, more maintainable approach
- **Infrastructure issue**: Step 21 required `subgraphs/` directory that doesn't exist (only composed supergraph available)
- **Step 4A retained**: Migration Coordination Discovery (v2.11) is the official coordination mechanism
- **No functionality loss**: Step 4A provides same coordination prompt, works with entity-registry.json
- **Backward compatible**: Existing migrations unaffected (Step 21 was skipped due to Step 4A executing first)
- **Documentation**: See docs/STEP-21-ANALYSIS.md for detailed analysis and rationale
- **Non-interactive mode guide**: See docs/NON-INTERACTIVE-MODE-GUIDE.md for CI/CD usage

### v2.43 (2026-04-02) - **Non-Interactive Mode**
- **--no-prompt flag**: Skip all interactive prompts for CI/CD and batch processing
- **--auto alias**: Alternative flag name for non-interactive mode
- **Default behavior**: Independent migration (no coordination) when prompts are skipped
- **Usage**: `/seph-migrate-to-graphql --no-prompt <repo-url>` or `/seph-migrate-to-graphql --auto <repo-name>`
- **Step 4A update**: Check for no-prompt flag before AskUserQuestion
- **Coordination**: Automatically selects "Migrate independently" option
- **CI/CD friendly**: Fully automated execution without user intervention

### v2.42 (2026-04-02) - **Java/DGS Schema Extension (.graphqls)**
- **Schema file extension for Java**: Java/DGS projects now use `.graphqls` extension (required by DGS framework)
- **Language detection**: Auto-detect Java from pom.xml/build.gradle and use appropriate extension
- **Framework-specific schema naming**: TypeScript/Python/Rust use `.graphql`, Java uses `.graphqls`
- **Implementation directory**: `src/main/resources/schema.graphqls` for Java, `src/schema/schema.graphql` for TypeScript
- **Validation commands**: Updated to detect language and use correct extension
- **Documentation schema**: Root `schema.graphql` for documentation, language-specific extension in implementation directory

### v2.41 (2026-04-01) - **Enhanced Schema Validation (Production Learnings)**
- **7 new validation rules**: Based on cart-service production migration learnings
- **Rule 1: Custom Directive Definition Check** - Directives must be defined before usage (ERROR)
- **Rule 2: Minimal Import Strategy** - Only import directives actually used (WARN)
- **Rule 3: Duplicate Type Detection** - Merge types with >80% field overlap (WARN)
- **Rule 4: Service Boundary Validation** - Queries belong in owning service (WARN)
- **Rule 5: Platform Standard Detection** - Identify scalars/enums for platform proposals (INFO)
- **Rule 6: Implicit Creation Pattern** - Prefer implicit resource creation (INFO)
- **Rule 7: @deprecated Best Practices** - Clear migration guidance required (INFO)
- **Step 6D enhancement**: Added prevention checks during schema generation
- **Step 9 enhancement**: `/graphql:validate-schema` command updated with 7 new rules
- **Auto-fix support**: High-confidence fixes for directive definitions and unused imports
- **Schema quality scoring**: Enhanced scoring considers DRY, service boundaries, UX patterns
- **SCHEMA-VALIDATION-REPORT.md**: Now includes all 16 validation rules (7 new + 9 existing)

### v2.40 (2026-03-31) - **Implementation Code Structure Organization**
- **Step 10 output organization**: All implementation code generated in `implementation/` directory
- **Framework-specific structures**: TypeScript (src/), Java (Maven/Gradle standard), Python (app/), Rust (Cargo project)
- **Schema placement**: Framework-appropriate locations with correct extensions:
  - Java/DGS: `src/main/resources/schema.graphqls` (`.graphqls` required by DGS)
  - TypeScript: `src/schema/schema.graphql`
  - Python: `app/schema/schema.graphql`
  - Rust: `schema/schema.graphql`
  - Documentation: Root `schema.graphql` for all frameworks
- **Build configuration**: package.json, build.gradle, requirements.txt, Cargo.toml in proper locations
- **Complete directory trees**: Resolvers, dataloaders, datasources, types, context, server organized by framework conventions
- **Reference schema**: schema.graphql kept at root for documentation, also in framework location for code generation
- **Integration**: Implementation code ready to run with proper imports and module structure

### v2.39 (2026-03-31) - **Executable Tests Generation Command**
- **Step 20 modularization**: Extracted test generation into `/graphql:generate-executable-tests` command
- **Auto-framework detection**: TypeScript/Jest, Java/JUnit5, Python/pytest, Rust/cargo test from project files
- **5 test categories**: Resolver unit tests (100% coverage), integration tests, federation tests, performance tests, security tests
- **Test infrastructure**: Fixtures with @faker-js/faker, test utilities (mockContext, createTestServer), mock setup helpers
- **Coverage configuration**: jest.config.js/build.gradle/pytest.ini with 90% functions, 80% branches, 90% lines thresholds
- **CI/CD integration**: GitHub Actions and GitLab CI workflow files with coverage reporting
- **Framework-specific**: Complete implementations for TypeScript (Jest/Vitest), Java (JUnit5/DGS Test), Python (pytest), Rust (cargo test)
- **Package scripts**: test, test:ci, test:coverage, test:watch, test:unit, test:integration, test:federation, test:performance, test:security
- **Executable immediately**: Tests run with npm test / ./gradlew test / pytest / cargo test with zero configuration
- **Comprehensive guide**: TEST-EXECUTION-GUIDE.md with quick start, test categories, debugging tips, troubleshooting
- **Standalone usage**: Can be run independently to generate tests for any GraphQL schema
- **Integration**: Automatically invoked by seph-migrate-to-graphql at Step 20
- **Documentation**: Complete command documentation in `commands/graphql/generate-executable-tests.md`

### v2.38 (2026-03-31) - **Performance Analysis Command**
- **Step 19 modularization**: Extracted performance analysis into `/graphql:generate-cost-performance-analysis` command
- **Query complexity analysis**: Schema metrics, complexity tiers (Low/Medium/High/Very High), complexity limits
- **N+1 query detection**: Scan for list fields, risk assessment (HIGH/MEDIUM/LOW), 80-95% query reduction potential
- **Database index recommendations**: Auto-generated SQL CREATE INDEX statements for foreign keys and composite indexes
- **Performance estimation**: Before (P50 100-150ms, P95 300-500ms) vs After (P50 20-40ms, P95 80-120ms) optimization
- **DataLoader implementations**: Complete code for TypeScript, Java, Python, Rust with batch loading
- **Multi-layer caching strategy**: Client → CDN → Redis → Database, 70-85% performance improvement, 80-95% cache hit rate
- **Optimization priority**: P0 DataLoaders, P1 Pagination, P2 Complexity limits, P3 Caching
- **Comprehensive reporting**: Performance, optimization, and caching reports with actionable recommendations
- **Standalone usage**: Can be run independently for performance analysis of any GraphQL schema
- **Integration**: Automatically invoked by seph-migrate-to-graphql at Step 19
- **Documentation**: Complete command documentation in `commands/graphql/generate-cost-performance-analysis.md`

### v2.37 (2026-03-31) - **Security & Compliance Validation Command**
- **Step 18 modularization**: Extracted security validation into `/graphql:generate-security-validation` command
- **25+ PII patterns**: High-risk (SSN, credit card, medical), standard (email, phone, name), retail-specific (loyalty, beauty profile)
- **CCPA compliance validation**: Right to Know, Right to Delete, Right to Opt-Out, Data Security (4 requirements)
- **State privacy laws**: VA, CO, CT, UT compliance checks
- **PCI-DSS validation**: Detect credit card storage violations
- **Authorization recommendations**: @protected directive suggestions by PII level (PUBLIC, INTERNAL, STANDARD, RESTRICTED, REGULATED)
- **Data masking utilities**: Framework-specific code for TypeScript, Java, Python, Rust
- **Comprehensive reporting**: SECURITY-VALIDATION-REPORT.md with deployment recommendation (PASS/WARN/FAIL)
- **Machine-readable output**: security-summary.json for CI/CD integration
- **Directives patch**: Generated directives-patch.graphql with authorization recommendations
- **Standalone usage**: Can be run independently for security validation of any GraphQL schema
- **Integration**: Automatically invoked by seph-migrate-to-graphql at Step 18
- **Documentation**: Complete command documentation in `commands/graphql/generate-security-validation.md`

### v2.36 (2026-03-31) - **Performance Testing Scenarios Command**
- **Step 17 modularization**: Extracted performance testing generation into `/graphql:generate-performance-tests` command
- **5 test categories**: Load testing (k6/Artillery), query complexity, DataLoader batching, cache effectiveness, performance benchmarks
- **SLO validation**: P95 < 200ms, P99 < 500ms, error rate < 1%, throughput > 100 req/s, cache hit rate > 80%
- **Load testing tools**: k6 and Artillery scenarios with multi-stage progression (smoke, load, stress, spike, soak)
- **Query complexity tests**: Validate complexity limits prevent abuse, test at various complexity levels
- **DataLoader verification**: Confirm N+1 query prevention with batching measurements
- **Cache effectiveness**: Test client, CDN, Redis, database caching layers with hit/miss ratios
- **Performance benchmarks**: Establish baseline metrics (P50/P90/P95/P99) for simple, list, nested, complex queries
- **Comprehensive report**: PERFORMANCE-TEST-REPORT.md with SLO compliance, findings, recommendations
- **Standalone usage**: Can be run independently to generate performance tests for any GraphQL API
- **Integration**: Automatically invoked by seph-migrate-to-graphql at Step 17
- **Documentation**: Complete command documentation in `commands/graphql/generate-performance-tests.md`

### v2.35 (2026-03-31) - **Final Validation & Standard Component Proposal Command**
- **Step 13 modularization**: Extracted final validation and proposal generation into `/graphql:generate-final-validation` command
- **11-item validation checklist**: Comprehensive pre-deployment validation (field naming, scalars, standard components, Federation 2, composition, enums, DataLoaders, location, breaking changes, coordination)
- **Standard component proposal generation**: Automated Confluence-ready proposals for platform-wide enums/scalars
- **6-criteria qualification**: Cross-subgraph reusability (3+), domain-agnostic, stable (<2 changes/year), clear ownership, federation benefit, documented
- **Supergraph analysis**: Compare generated types against existing subgraphs for usage patterns
- **Comprehensive proposals**: Executive summary, qualification analysis, proposed definition, value mapping, 8-12 month migration plan, client examples (React, iOS, Android)
- **FINAL-VALIDATION-REPORT.md**: Deployment recommendation (PASS/WARN/FAIL) with checklist results
- **Organized proposals**: `standards_proposals/STANDARD-COMPONENT-PROPOSAL-{ComponentName}.md` for each qualified component
- **Standalone usage**: Can be run independently for final validation and proposal generation
- **Integration**: Automatically invoked by seph-migrate-to-graphql at Step 13
- **Documentation**: Complete command documentation in `commands/graphql/generate-final-validation.md`

### v2.34 (2026-03-31) - **Composition Validation Command**
- **Step 12 modularization**: Extracted composition validation logic into `/graphql:validate-composition` command
- **Two validation modes**: Rover subgraph check (preferred) and local composition (fallback)
- **Breaking change detection**: Identifies changes that break existing client operations (Mode A only)
- **Entity key validation**: Verifies entity @key fields match registry definitions
- **Shared field validation**: Checks @shareable directive usage for multi-subgraph fields
- **Deployment recommendation**: PASS/WARN/FAIL status with actionable guidance
- **Comprehensive report**: COMPOSITION-VALIDATION-REPORT.md with errors, warnings, breaking changes
- **Machine-readable output**: validation-summary.json for CI/CD integration
- **GraphOS Studio integration**: Provides check URLs for detailed analysis
- **Standalone usage**: Can be run independently to validate any GraphQL schema composition
- **Integration**: Automatically invoked by seph-migrate-to-graphql at Step 12
- **Documentation**: Complete command documentation in `commands/graphql/validate-composition.md`

### v2.33 (2026-03-31) - **Federation Integration Testing Command**
- **Step 11 modularization**: Extracted federation testing logic into `/graphql:generate-federation-tests` command
- **Supergraph-driven tests**: Extract real cross-service query patterns from supergraph schema
- **6 test categories**: Entity resolution, entity references, DataLoader batching, cross-service queries, field extensions, composition
- **Entity ownership validation**: Uses entity registry to determine owned vs. referenced entities
- **Framework detection**: Auto-detects TypeScript/Jest, Java/JUnit5, Python/pytest, Rust/cargo test
- **DataLoader verification**: Tests verify batch loading prevents N+1 queries
- **Composition validation**: Generates `rover subgraph check` tests
- **Comprehensive test report**: `FEDERATION-TESTS-REPORT.md` with coverage summary and integration points
- **Standalone usage**: Can be run independently to generate federation tests for any GraphQL subgraph
- **Integration**: Automatically invoked by seph-migrate-to-graphql at Step 11
- **Documentation**: Complete command documentation in `commands/graphql/generate-federation-tests.md`

### v2.32 (2026-03-31) - **Modular Schema Validation Command**
- **Step 9 modularization**: Extracted schema validation logic into `/graphql:validate-schema` command
- **Standalone validation**: Command can be invoked independently with schema file argument
- **Reusable validation**: Command can validate any GraphQL schema, not just migration-generated ones
- **Comprehensive validation report**: Generates SCHEMA-VALIDATION-REPORT.md with quality score
- **9 validation checks**: Field naming, scalar types, standard components, entity references, ID fields, enum enforcement, deprecated entities, Fed 2 directives, field extensions
- **Auto-fix suggestions**: High-confidence fixes with before/after snippets
- **Schema quality scoring**: 0-100 score with grade (A+ to F)
- **ERROR/WARNING/INFO levels**: Prioritized issue reporting
- **Integration**: Automatically invoked by seph-migrate-to-graphql at Step 9
- **Documentation**: Complete command documentation in `commands/graphql/validate-schema.md`

### v2.31 (2026-03-31) - **Standard Component Proposal Generation**
- **Step 13.12: Generate Standard Component Proposals** - Automated proposal creation for potential enterprise standards
- **Organized proposal storage**: Proposals now saved to `standards_proposals/` folder for better organization
- **Comprehensive qualification criteria**: Evaluate all enums/scalars against 6 qualification criteria
  1. Cross-Subgraph Reusability (used by 3+ subgraphs or will be)
  2. Domain-Agnostic (universal business concept)
  3. Stable Definition (values change < 2x per year)
  4. Clear Ownership (platform team can maintain)
  5. Federation Benefit (enables query composition)
  6. Documented (usage examples and migration plan)
- **Automatic supergraph analysis**: Compare generated enums/scalars against existing subgraphs
- **Common pattern detection**: Auto-detect availability status, order status, payment status, locale, country, channel patterns
- **Comprehensive proposals**: Each proposal includes executive summary, 6 criteria analysis, proposed definition, value mapping, 8-12 month migration plan, client examples
- **Integration with workflow**: Proposals documented in CHANGELOG.md and MIGRATION-SUMMARY.md
- **Manual submission guidance**: Clear instructions for Platform GraphQL Team submission process
- **Interim solution documented**: Use custom enums temporarily while awaiting approval
- **Graph context refresh interval**: Reduced from 48 hours to 24 hours for fresher supergraph data

### v2.30 (2026-03-31) - **Java Version Requirements Update**
- **JDK 21.0.4+ required**: Minimum JDK version updated from 17 LTS to 21.0.4+ LTS
- **Spring Boot 3.0+ required**: Minimum Spring Boot 3.0 (use latest 3.x, NOT 4.x)
- **Netflix DGS 10.0.4+ required**: Minimum DGS 10.0.4, use latest 10.x (NOT 11.x per corporate requirements)
- **Version constraints clarified**: Latest stable within approved boundaries (JDK 21.x, Spring Boot 3.x, DGS 10.x)
- **Example versions updated**: JDK 21.0.5, Spring Boot 3.4.1, DGS 10.2.0 as recommended versions
- **Java rules updated**: tools/rules/__/java.md updated to Java 21.0.4+ LTS

### v2.29 (2026-03-31) - **Apollo Federation Tracing Implementation**
- **Step 10E: Federation Tracing Implementation** - Inline tracing (FTV1) for all frameworks
- **Router-centric architecture**: All telemetry sent from router, NOT subgraphs
- **Framework-specific inline tracing**: TypeScript (`ApolloServerPluginInlineTrace`), Java (DGS auto-enabled), Python (Strawberry federation), Rust (`ApolloTracing` extension)
- **NO direct Studio reporting**: Subgraphs NEVER have APOLLO_KEY or send traces to GraphOS
- **FTV1 format**: Subgraphs include base64-encoded protobuf traces in response `extensions.ftv1`
- **Router aggregation**: Router collects FTV1 traces from all subgraphs and sends to Apollo Studio
- **Sampling configuration**: Router controls sampling (recommended 10% in production)
- **Security**: `includeVariableValues: false` to prevent PII in traces
- **Error sanitization**: Rewrite errors before including in traces
- **Verification examples**: Test with `apollo-federation-include-trace: ftv1` header
- **Router configuration**: Complete `router.yaml` telemetry configuration
- **Performance notes**: ~1-2ms overhead, protobuf-encoded for efficiency
- **Troubleshooting guide**: Common issues and solutions
- **Tracing checklist**: `FEDERATION-TRACING-CHECKLIST.md` for validation
- **Architecture diagram**: Visual representation of router-subgraph tracing flow

### v2.28 (2026-03-31) - **Sephora Service Error Contract Implementation**
- **Step 10D: Error Formatting Implementation** - Complete error handling implementation for all frameworks
- **Framework-specific error handlers**: TypeScript (`formatError`), Java (`DataFetcherExceptionHandler`), Python (`process_errors`), Rust (error extensions)
- **Service Error Contract compliance**: All errors follow Sephora standards from `graph_context/standards/error-formatting.md`
- **Context ID assignment**: Service-specific context IDs by domain (600-9000 range)
- **Required error structure**:
  - Empty `locations` array (security requirement)
  - `extensions` object with `code`, `context`, `type`, `message`, `attributes`
  - Error types: ERROR, WARN, INFO for client-side severity handling
- **Localization support**: Built-in i18n for ca_FR, ca_EN, us_EN locales
- **Production safety**: Stack traces ONLY in non-production environments
- **No PII**: Error attributes never contain personally identifiable information
- **Custom error classes**: `SephoraGraphQLError` (TS), `SephoraGraphQLException` (Java), `SephoraGraphQLError` (Python), `sephora_error` (Rust)
- **Localization helpers**: `getLocalizedMessage()` functions for all frameworks
- **Example error responses**: Complete working examples for all error types
- **Implementation checklist**: `ERROR-IMPLEMENTATION-CHECKLIST.md` for validation

### v2.27 (2026-03-30) - **Modular Detection Commands + Dynamic Federation Versioning + Native GraphQL Only**
- **Extracted detection logic**: Refactored Steps 4B and 5 into standalone, reusable commands
- **Four detection commands**: `/graphql:migration-graphql-detection`, `/graphql:migration-openapi-detection`, `/graphql:migration-full-code-analysis`, `/graphql:detect-scalar-enum-opportunities`
- **Independent execution**: Commands can be run standalone or as part of `/seph-migrate-to-graphql` workflow
- **Improved maintainability**: Centralized detection logic in command files instead of inline scripts
- **Consistent outputs**: Each command generates structured analysis reports (GRAPHQL-SCHEMA-ANALYSIS.md, OPENAPI-ANALYSIS.md, CODEBASE-ANALYSIS.md, SCALAR-ENUM-OPPORTUNITIES.md)
- **Simplified workflow**: Main skill delegates to commands based on analysis needs
- **Reusability**: Detection commands can be used independently for quick analysis without full migration
- **Scalar/Enum detection**: Comprehensive analysis of custom scalar and enum opportunities with platform standards check
- **Documentation**: Each command has comprehensive documentation with usage examples and output formats
- **Dynamic federation versioning**: Step 6D auto-detects latest compatible federation version
  - Framework detection from Step 4 analysis (Apollo Server, DGS, Strawberry, etc.)
  - Version compatibility matrix (Apollo Server: v2.12, DGS: v2.9, Strawberry: v2.9, etc.)
  - Automatic fallback to v2.7 for unknown frameworks (broad compatibility)
  - Only import directives actually used in schema
  - @contact must be defined in schema, NOT imported via @link
  - Minimal import lists for cleaner schema composition
  - Framework-specific examples (TypeScript, Java, Python)
- **Native GraphQL only**: Step 7 mandates native resolver implementations
  - **NO Apollo Connectors** - Not supported, removed from all recommendations
  - **4 supported languages**: JavaScript/TypeScript (Apollo Server), Java (Netflix DGS), Python (Strawberry), Rust (async-graphql)
  - Framework-specific resolver patterns and DataLoader implementations
  - Custom business logic integration
  - Complete control over data fetching and performance optimization

### v2.26 (2026-03-30) - **Multi-Service Coordination Automation + Git Timestamp-Based Spec Selection**
- **Git timestamp-based spec selection**: Compares commit timestamps of GraphQL vs OpenAPI files to use whichever is newer
- **Dynamic spec priority**: Automatically selects actively maintained spec (prevents using stale specs during migration)
- **Timestamp reporting**: Shows last update dates for both spec types with clear selection rationale
- **Tie-breaker logic**: Prefers GraphQL when both specs have equal timestamps (assumes GraphQL is target state)
- **Multi-spec migration support**: Handles projects with both GraphQL and OpenAPI specs during transition periods
- **Evidence-based detection**: Uses objective git history rather than fixed priority order
- **Automatic dependency detection**: Identifies all services sharing entities with target service via entity registry
- **Dependency graph generation**: Builds directed graph of service dependencies with Mermaid visualization
- **Migration sequence calculation**: Topological sort determines optimal migration order (Phase 1/2/3)
- **Entity ownership allocation**: Determines which service should own each entity with conflict resolution
- **Coordinated migration planning**: Generates comprehensive plan for 2+ related services
- **Interactive coordination**: User chooses independent or coordinated migration approach
- **Phase-based deployment**: Week-by-week migration phases (entity owners → extenders → referencers)
- **Deployment orchestration**: Detailed deployment sequence with environment progression (dev → staging → prod)
- **Rollback plans**: Phase-specific rollback procedures with minimal blast radius
- **Cross-service validation**: Validates supergraph composition before deployment
- **Entity relationship mapping**: Documents which services own, extend, or reference each entity
- **Migration priority assignment**: Priority 1 (owners), Priority 2 (extenders), Priority 3 (referencers)
- **Risk mitigation strategies**: Identifies schema conflicts, performance risks, deployment risks
- **Coordination artifacts**: Dependency graph, ownership allocation, coordination plan, deployment sequence
- **Related service detection**: Scans entity registry and supergraph for services using shared entities
- **Parallel migration support**: Identifies services that can be migrated in same phase
- **Communication plan**: Daily standups, weekly demos, progress tracking
- **Success criteria**: Clear validation checkpoints per phase
- **Time estimation**: 2-3 weeks for multi-service coordination vs 3-5 days for independent
- **Conflict detection**: Identifies ownership disputes and provides resolution recommendations

### v2.25 (2026-03-30) - **Auto-Generated Executable Tests**
- **Framework auto-detection**: Detect TypeScript/Jest, Java/JUnit5, or Python/pytest from codebase
- **Executable immediately**: Generated tests run with `npm test` or `./gradlew test` without modification
- **Zero configuration**: No templates or placeholders - actual runnable test code
- **Resolver unit tests**: 100% coverage of all queries, mutations, and field resolvers with mocked dependencies
- **Integration tests**: Full GraphQL operation testing end-to-end with Apollo Server
- **Federation tests**: Entity resolution testing for all @key entities with batch loading validation
- **Performance tests**: Query complexity limits, depth limiting, DataLoader batching verification
- **Security tests**: Authorization directive enforcement, PII masking, role-based access control
- **Realistic test data**: Auto-generated fixtures using @faker-js/faker with proper typing
- **Test utilities**: Mock context, test server creation, shared helpers
- **CI/CD integration**: Test scripts added to package.json or build.gradle.kts
- **Coverage thresholds**: 80% branches, 90% functions/lines/statements configured
- **Test categories**: 5 test suites (resolvers, integration, federation, performance, security)
- **Jest configuration**: Complete jest.config.js with TypeScript support and coverage
- **Test execution guide**: Complete TEST-EXECUTION-GUIDE.md with all commands and debugging tips
- **Multi-framework support**: TypeScript/Jest (primary), Java/JUnit5+DGS, Python/pytest
- **AAA pattern**: All tests follow Arrange-Act-Assert structure
- **Batch entity resolution**: Federation tests verify batching of \_entities query
- **Authorization validation**: Tests for @policy directives
- **N+1 prevention testing**: Verify DataLoader reduces database queries by 80-95%

### v2.24 (2026-03-30) - **Performance Estimation**
- **Query complexity analysis**: Calculate complexity scores for all generated queries and mutations
- **N+1 query detection**: Automatically identify all potential N+1 patterns in list fields with DataLoader recommendations
- **Performance projections**: Estimate P50/P95/P99 response times before and after optimization
- **Database index recommendations**: Auto-generate CREATE INDEX statements for foreign keys and composite indexes
- **DataLoader implementation guide**: Complete TypeScript examples for batching database queries
- **Pagination enforcement**: Detect unbounded list queries and provide cursor-based pagination templates
- **Query complexity limits**: Recommend complexity and depth limits to prevent expensive queries
- **Multi-layer caching strategy**: 4-layer architecture (Client → CDN → Redis → Database) with 70-85% performance improvement
- **Cache configuration by entity**: TTL recommendations, invalidation strategies, and layer assignments per type
- **Performance optimization roadmap**: Prioritized P0/P1/P2/P3 implementation timeline
- **Monitoring recommendations**: Cache hit rates, query complexity tracking, slow resolver detection
- **ROI calculation**: Cost savings and performance gains quantified with specific metrics
- **4 comprehensive reports**: Cost estimation, performance analysis, query optimization guide, caching strategy
- **Infrastructure sizing**: Redis cluster recommendations, CDN configuration, database optimization

### v2.23 (2026-03-30) - **Security & Compliance Validation (USA Focus)**
- **PII field detection**: Automatically identify 25+ PII field patterns (email, phone, SSN, credit card, loyalty, beauty profile)
- **CCPA compliance validation**: California Consumer Privacy Act checklist (Right to Know, Delete, Opt-Out, Non-Discrimination, Security)
- **State privacy laws**: Multi-state coverage (Virginia CDPA, Colorado CPA, Connecticut CTDPA, Utah UCPA)
- **PCI-DSS validation**: Payment card data detection and tokenization recommendations
- **Authorization directives**: Auto-generate `@policy` and `@pii` directives based on PII classification
- **Data classification**: 5-level system (Public, Internal, Confidential, Restricted, Regulated)
- **Masking utilities**: Auto-generated TypeScript functions for email, SSN, phone, credit card, name masking
- **High-risk PII detection**: SSN, credit card, bank account, passport, medical info (RESTRICTED/REGULATED classification required)
- **Retail-specific PII**: Loyalty numbers, purchase history, beauty profile, skin type, allergies
- **Security validation report**: Comprehensive audit with critical/high/medium/low priority issues
- **Compliance scoring**: CCPA 60-100%, State Laws 50-80%, PCI-DSS 0-100% (blocker if credit cards)
- **Go-live checklist**: Security approval requirements before production deployment
- **USA-only focus**: No GDPR (EU not in scope), CCPA and state laws only
- **Industry standards**: FTC guidelines, retail best practices, beauty industry considerations
- **7 security documents**: Validation report, PII detection, CCPA compliance, classification, masking utils, authorization, checklist

### v2.22 (2026-03-30) - **GraphQL-to-GraphQL Migration Support**
- **GraphQL schema detection**: Automatically detect existing GraphQL schemas for federation migration
- **Standalone → Federated**: Migrate standalone GraphQL services to Apollo Federation subgraphs
- **Federation status detection**: Identify if schema is already federated (Fed 1.x or Fed 2.x)
- **Entity identification**: Automatically identify entity candidates based on ID fields and usage patterns
- **Entity ownership analysis**: Cross-check entity registry to determine own vs reference vs extend
- **Schema refactoring**: Detect and fix naming conventions, type usage, standard component violations
- **Standard component validation**: Identify custom enums/scalars that should use Sephora Enterprise standards
- **MCP description generation**: Auto-generate AI-ready descriptions for all types and fields
- **Monolith splitting analysis**: Detect domain clusters and recommend subgraph boundaries
- **Domain detection**: Identify bounded contexts by naming patterns (User, Order, Product, etc.)
- **Federation 1 → 2 upgrade**: Automated migration from Fed 1.x to Fed 2.x (remove @external on @key fields)
- **Multi-workflow support**: 4 workflows (Standalone→Federated, Refactoring, Splitting, Fed1→Fed2)
- **Detection priority**: GraphQL schema → OpenAPI spec → Code analysis (smart fallback chain)
- **Output structure**: Federated schema, refactoring report, entity ownership analysis, splitting plan
- **Original preservation**: Keep original schema for comparison (schema-original.graphql)

### v2.21 (2026-03-30) - **OpenAPI/Swagger Auto-Import**
- **OpenAPI/Swagger detection**: Automatically detect and parse OpenAPI 3.x/Swagger 2.x specifications
- **50% faster analysis**: For REST APIs with OpenAPI specs, generate 80-90% of schema from spec file
- **Automatic spec detection**: Search for `openapi.yaml`, `openapi.json`, `swagger.yaml`, `swagger.json` in common locations
- **Smart type mapping**: OpenAPI types → GraphQL types (string(uuid)→ID, string(date-time)→DateTime, enum→enum, etc.)
- **Endpoint mapping**: GET→Query, POST/PUT/DELETE→Mutation with automatic parameter extraction
- **Schema coverage reporting**: Track percentage of schema from spec vs. code analysis
- **Hybrid approach**: Parse spec for endpoints/types, analyze code for business logic/relationships
- **Graceful fallback**: Full code analysis if no spec found (existing behavior)
- **Multi-spec support**: Handle multiple spec files with user selection
- **Confidence scoring**: Report analysis confidence (spec 85%+ vs code 70%+)
- **Cache integration**: Include spec file hash in cache key for invalidation
- **Format support**: JSON and YAML formats for both OpenAPI 3.x and Swagger 2.x
- **Validation**: Detect outdated or invalid specs with warnings
- **Documentation**: Report spec usage in MIGRATION-SUMMARY and SCHEMA-VALIDATION-REPORT

### v2.20 (2026-03-17) - **Apollo Federation Tracing Integration (Router Architecture)**
- **CRITICAL: Apollo Router architecture enforcement**: Subgraphs only emit FTV1 traces, Router handles all Studio integration
  - **Subgraph responsibility**: ONLY emit FTV1 (Federation Tracing V1) traces via `FederatedTracingInstrumentation` bean
  - **Router responsibility**: ALL telemetry configuration, Apollo Studio integration, sampling, error reporting
  - **NO Apollo Studio config in subgraph**: Subgraph MUST NOT have `apollo.federation.tracing.studio` configuration
  - **Router configuration**: All Studio integration configured in `router.yaml` (deployed separately from subgraph)
- **Federation tracing documentation package**: Generate comprehensive tracing setup documentation
  - **FEDERATION-TRACING-SETUP.md**: Complete Router architecture guide with subgraph minimal config and Router telemetry setup
  - **Router configuration examples**: Complete `router.yaml` with telemetry, sampling (10% production), error reporting
  - **Subgraph minimal configuration**: Single Java bean (`FederatedTracingInstrumentation`) - NO YAML config needed
  - **Corrected architecture summary**: Before/after comparison showing Router-based vs incorrect subgraph-based Studio integration
- **DGS implementation updates**: Add federation tracing section to DGS-IMPLEMENTATION.md
  - **Minimal configuration**: Only `FederatedTracingConfiguration.java` with single bean
  - **NO application.yml configuration**: Remove all `apollo.federation.tracing` YAML settings from subgraph
  - **Router responsibility table**: Clear separation of subgraph vs Router responsibilities
  - **Testing procedures**: FTV1 verification, Router integration testing, Apollo Studio validation
- **Performance impact documentation**: FTV1 overhead (~3-7ms per query), Router aggregation, async Studio transmission
- **Environment-specific guidance**: Dev (100% sampling), Staging (100%), Production (10% sampling) - ALL in Router config
- **Complete package additions** (21-22 files total):
  - **FEDERATION-TRACING-SETUP.md**: Router architecture guide (18KB)
  - **CORRECTED-ARCHITECTURE-SUMMARY.md**: Before/after correction document (10KB)
  - Optional: **FEDERATION-TRACING-SUMMARY.md**: Quick reference (6KB)
- **Anti-pattern prevention**: Explicitly document that subgraphs should NOT configure Studio integration
- **FTV1 protocol clarification**: FTV1 is just a trace format (protobuf in `extensions.ftv1`), not a configuration requirement

### v2.19 (2026-03-13) - **Root-Level Package Creation**
- **CRITICAL: Output location enforcement**: Migration packages MUST be created at root level of working directory
  - ✅ **CORRECT**: `{service-name}-graphql-migration/` at project root
  - ❌ **WRONG**: `graph_context/{service-name}-graphql-migration/` (nested in graph context)
  - **Rationale**: Migration packages are deliverables for service teams, not graph context reference documentation
  - **Graph context vs migration packages**: `graph_context/` contains standards and entity registry; migration packages are standalone deliverables
- **Directory creation order**: Create migration directory BEFORE cd-ing into it to avoid "no such file or directory" errors
- **Client migration guides structure**: Create `CLIENT-MIGRATION-GUIDES/` subdirectory with README index + platform guides (React, iOS, Android, Vue)

### v2.18 (2026-03-12) - **Schema Design Best Practices & Package Structure (Phase 2.8)**
- **Schema design learnings integration**: Apply production-tested patterns from `graph_context/SCHEMA-DESIGN-LEARNINGS.md`
- **Field naming validation**: Avoid Apollo Federation reserved terms (`source`, `key`) as field names - causes cognitive overhead
- **Type safety patterns**: Auto-detect String → Enum opportunities (known values), String → Date/DateTime (temporal fields)
- **Naming clarity enforcement**: Replace vague generic names (bare `type`, `data`, `info`) with descriptive context (itemType, structuredData)
- **Consistency checks**: Ensure related fields have consistent typing (if locale: enum, then hreflang: enum)
- **Documentation separation**: Platform governance docs separate from client-facing schema (JSON-FIELDS-PLATFORM-REVIEW.md pattern)
- **Standard component identification**: Scan for duplicate enums across subgraphs → auto-propose standards (6 qualification criteria)
- **Standard component proposal generation**: Auto-generate comprehensive proposals for enums/scalars used by 3+ subgraphs
  - 6 qualification criteria: Cross-subgraph reusability, domain-agnostic, stable definition, clear ownership, federation benefit, documented
  - Complete proposal template with executive summary, qualification analysis, migration plan (8-12 months)
  - Common pattern detection: Availability status, order status, payment status, locale, country, channel
  - Decision tree: Custom enum vs enterprise standard
  - Submission process to Platform GraphQL Team
  - Interim guidance: Use custom enum while awaiting approval
- **Complete package structure**: Generate 21-22 files for production-ready migration package (Core 8 + Planning 5 + Client Guides 5 + Federation Tracing 2-3 + Proposals 0-1)
  - **Core files (8)**: README, MIGRATION-SUMMARY, CHANGELOG, schema.graphql, SCHEMA-VALIDATION-REPORT, JSON-FIELDS-PLATFORM-REVIEW, DGS-IMPLEMENTATION, IMPLEMENTATION-CHECKLIST
  - **Migration planning files (5 - ALWAYS GENERATE)**: FEDERATION-DESIGN, MIGRATION-ROADMAP, COMPOSITION-VALIDATION-REPORT, CLIENT-IMPACT-ANALYSIS, REST-TO-GRAPHQL-MAPPING
  - **Client migration guides (5 - ALWAYS GENERATE)**: CLIENT-MIGRATION-GUIDES/README, REACT-MIGRATION-GUIDE, IOS-MIGRATION-GUIDE, ANDROID-MIGRATION-GUIDE, VUE-MIGRATION-GUIDE
  - **Federation tracing files (2-3 - ALWAYS GENERATE for DGS/Java)**: FEDERATION-TRACING-SETUP, CORRECTED-ARCHITECTURE-SUMMARY, optional FEDERATION-TRACING-SUMMARY
  - **Standard component proposals (0-N - conditional)**: standards_proposals/STANDARD-COMPONENT-PROPOSAL-{ComponentName}.md when all 6 criteria met
- **Migration planning documentation**: Comprehensive planning files for production readiness
  - **FEDERATION-DESIGN.md**: Entity resolution patterns, DataLoader batching, reference resolvers, testing, deployment (14KB)
  - **MIGRATION-ROADMAP.md**: 4-phase timeline with Gantt chart, risk register, rollback strategy, success metrics (15KB)
  - **COMPOSITION-VALIDATION-REPORT.md**: 10 validation checks, supergraph composition results, deployment readiness (10KB)
  - **CLIENT-IMPACT-ANALYSIS.md**: 6 clients, migration effort estimation, REST deprecation timeline (12KB)
  - **REST-TO-GRAPHQL-MAPPING.md**: Side-by-side code examples for all 10 endpoints (15KB)
- **No individual change docs**: All changes consolidated into CHANGELOG.md chronologically
- **Implementation guides for engineering**: DGS resolver examples, DataLoader patterns, Relay pagination, caching strategies
- **Pre-merge quality checklist**: Type safety, naming clarity, Federation compatibility, standard component usage, standard proposals
- **10 best practice patterns**: Federation terminology avoidance, String→Enum conversion, Date scalar usage, documentation separation, standard proposals
- **6 anti-patterns documented**: Stringly typed, inconsistent typing, verbose comments, duplicate enums, vague names, Federation conflicts
- **Reference documentation**: `graph_context/SCHEMA-DESIGN-LEARNINGS.md` (29KB comprehensive guide)

### v2.17 (2026-03-10) - **Performance Testing Scenarios (Phase 2.6)**
- **Performance testing generation (Step 17)**: Generate comprehensive load testing scenarios using k6 and Artillery
- **k6 load testing**: JavaScript-based load testing with custom GraphQL queries, mutations, and realistic user behavior patterns
- **Artillery scenarios**: YAML-based load testing for CI/CD integration with multiple phases (warm up, sustained load, spike, cool down)
- **N+1 query detection**: Automated script to detect N+1 query patterns and performance regressions
- **SLO baselines**: Comprehensive Service Level Objectives (P95 < 200ms, P99 < 500ms, error rate < 1%, throughput > 100 req/s)
- **Load testing profiles**: Baseline (50 users, 10min), Stress (100 users, 5min), Spike (10→200→10 users), Soak (30 users, 2hrs)
- **Performance metrics**: Custom k6 metrics for GraphQL-specific monitoring (query duration, mutation duration, error rate)
- **Pre-production validation**: Complete checklist ensuring all SLOs are met before production launch
- **Testing documentation**: Comprehensive README with quick start, usage examples, and troubleshooting guide
- **Performance optimization checklist**: DataLoaders, database indexes, caching, query complexity limits, rate limiting
- **Monitoring & alerts**: Critical alerts (P95 > 200ms, error rate > 1%), warning alerts (P99 > 500ms), informational alerts
- **Five comprehensive deliverables**: k6 test, Artillery config, N+1 detection script, SLO baselines doc, README

### v2.16 (2026-03-10) - **Client Migration Guides (Phase 2.7)**
- **Platform-specific migration guides (Step 16)**: Generate comprehensive migration guides for React, iOS, Android, and Vue.js
- **React migration guide**: Apollo Client 4 setup, useQuery/useMutation hooks, GraphQL Code Generator, testing with MockedProvider
- **iOS migration guide**: Apollo iOS with Swift, SwiftUI integration, type-safe queries, unit testing with mock client
- **Android migration guide**: Apollo Kotlin with Jetpack Compose, coroutines, type-safe mutations, testing support
- **Vue.js migration guide**: Vue Apollo Composable with Composition API, TypeScript support, reactive queries
- **Step-by-step instructions**: Install dependencies → Generate types → Migrate queries → Migrate mutations → Testing
- **Before/after code examples**: Show exact migration path from REST (fetch/URLSession/Retrofit/axios) to GraphQL
- **Migration checklists**: Phase-by-phase checklists (Setup → Queries → Mutations → Testing & Cleanup)
- **Realistic timelines**: 1-2 days per platform with hourly breakdowns
- **Testing guidance**: Platform-specific testing with mock GraphQL clients
- **Common issues & solutions**: Troubleshooting caching, authentication, type generation
- **Resource links**: Official docs, GraphQL Playground, support channels
- **Five comprehensive guides**: REACT, IOS, ANDROID, VUE, plus README index with cross-platform comparison

### v2.15 (2026-03-10) - **Migration Roadmap & REST Deprecation (Phase 2.4 & 2.5)**
- **Migration roadmap generation (Step 14)**: Generate comprehensive 4-phase migration plan with timeline, success criteria, and rollback strategies
- **Phased migration approach**: Phase 1 (Schema Design), Phase 2 (Implementation), Phase 3 (Parallel Run), Phase 4 (Client Migration)
- **Timeline estimation**: Realistic 8-12 week migration timeline with Gantt chart visualization
- **Risk assessment & mitigation**: Proactive identification of high-risk areas with mitigation strategies
- **Success metrics per phase**: Clear quality gates and success criteria for each migration phase
- **Team responsibilities**: Role-based task assignment (Backend, DevOps, QA, Product, Architecture)
- **REST endpoint mapping (Step 15)**: Map all REST endpoints to GraphQL equivalents with detailed migration notes
- **Client impact analysis**: Identify which clients use which endpoints with platform-specific migration effort estimates
- **Safe deprecation timeline**: 4-phase deprecation (Warnings → Block New → Gradual Shutdown → Complete Shutdown)
- **Communication plan**: Templates for announcing deprecation, weekly updates, and rollback notifications
- **Client migration guides**: Platform-specific migration examples (React, iOS, Android, Vue.js, External APIs)
- **Traffic monitoring**: SQL queries and dashboards for tracking REST usage decline by client
- **Rollback capability**: Immediate rollback plans at each deprecation phase
- **Three new deliverables**: MIGRATION-ROADMAP.md, REST-TO-GRAPHQL-MAPPING.md, CLIENT-IMPACT-ANALYSIS.md, DEPRECATION-PLAN.md
- **End-to-end migration support**: From schema design to complete REST shutdown with stakeholder management

### v2.14 (2026-03-10) - **Repository Caching & Auto-Validation (Phase 2.2 & 2.3)**
- **Repository analysis caching**: Cache codebase analysis for 24 hours to avoid re-scanning same repository
- **Commit-based cache invalidation**: Cache key includes commit hash - invalidates automatically when code changes
- **5-10x faster repeated analyses**: Analyzing same repository multiple times skips expensive codebase scanning
- **Offline capability**: Work with cached analysis when network unavailable
- **Cache structure**: `graph_context/.cache/repos/{repo-name}-{commit-hash}.json`
- **Standards auto-validation during generation**: Validate against Sephora Enterprise standards DURING schema generation (Step 6C), not after
- **Auto-fix standard violations**: Automatically replace custom types with platform standards (Country → StandardCountry)
- **Fail fast on violations**: Catch standard component duplicates before code generation
- **Eliminates manual validation**: No need for manual `/validate-standard-components` call - auto-validated
- **Standards validation report**: Shows what was auto-fixed, what's approved, and compliance score
- **100% standards compliance**: Enforces consistency with Sephora Enterprise standards automatically

### v2.13 (2026-03-10) - **Comprehensive Resolver Code Generation (Phase 2.1)**
- **Complete implementation code generation**: Generate production-ready resolver implementations for ALL operations in schema
- **Full-stack scaffolding**: Resolvers, DataLoaders, Data Sources, Models, Configuration, Tests - complete GraphQL service ready to run
- **Multi-framework support**: TypeScript/Apollo Server, Netflix DGS (Java), Strawberry (Python), async-graphql (Rust)
- **Anti-hallucination enforcement**: All code grounded in actual schema.graphql - NO generic examples, ONLY operations that exist in schema
- **Query/Mutation/Field resolvers**: Generate resolver for EVERY query, mutation, and field in schema
- **Entity resolvers**: Federation-aware entity resolution and reference handling
- **DataLoader implementations**: N+1 prevention with batching for ALL batch operations
- **Data Source adapters**: REST API clients and database adapters that connect to existing services
- **Apollo Server setup**: Complete server initialization with context, dataloaders, and datasources
- **Type definitions**: TypeScript types, Java models, Python Pydantic models, Rust structs
- **Configuration files**: package.json, tsconfig.json, codegen.yml, pom.xml, application.yml, requirements.txt, Cargo.toml, .env.example
- **Test implementations**: Jest/JUnit/pytest/Rust tests for all resolvers with AAA pattern
- **Implementation guide**: Complete setup, development, testing, and deployment guide
- **Technology detection**: Auto-detect existing tech stack (Java/Spring Boot, Node.js, Python, Rust) and match framework
- **90% faster migrations**: Code scaffolding reduces manual implementation from weeks to days

### v2.12 (2026-03-09) - **Entity Registry Integration**
- **Entity registry as authoritative source**: ALWAYS load entity registry from `graph_context/entity-registry.json` FIRST before analyzing entities
- **Programmatic entity ownership lookups**: Use jq or JSON parsing to query entity registry for ownership, keys, relationships, and dependencies
- **Registry-driven entity decisions**: Determine which entities to own, extend, or reference based on registry data (not assumptions)
- **Anti-hallucination validation**: Ground all entity names, owners, keys, and relationships in actual registry data
- **Cross-validation pattern**: Validate entity registry against supergraph schema to catch discrepancies
- **Example queries included**: Added jq commands for common entity registry queries (owner lookup, dependency analysis, composite keys)
- **Validation checklist updated**: Added entity registry validation steps to mandatory pre-delivery checklist

### v2.11 (2026-03-06) - **Federation 2 Field Extensions & Migration Coordination**
- **Federation 2 field extension pattern**: Fields can be added to entities ONLY in extending subgraphs, NO pre-declaration needed in owning subgraph
- **Cleaner separation**: Owning subgraph declares entity with base fields, extending subgraph adds computed/orchestrated fields independently
- **Migration coordination step**: ALWAYS ask user if other related migrations should be coordinated before finalizing schema
- **Related service discovery**: Identify services with foreign key relationships, shared entities, or dependent data flows
- **Coordination benefits**: Document advantages of coordinating multiple migrations (shared types, federation composition testing, deployment sequencing)
- **Example added**: promo-metadata-service (owns PromoCampaignMetadata) + omni-promo-service (extends with eligibility field)

### v2.10 (2026-03-05) - **Technology Versions & Federation Dependency Management**
- **Apollo Federation version context**: Distinguish between Federation **specification version** (currently 2.12) and **Java library version** (federation-graphql-java-support supports up to 2.9)
- **Explicit federation dependency**: For Netflix DGS migrations, ALWAYS explicitly add `federation-graphql-java-support` dependency to ensure latest Federation spec support (overrides DGS platform BOM version)
- **Latest stable versions principle**: Use **latest stable** versions within approved boundaries, NOT minimum versions (e.g., JDK 21.0.5 not 21.0.4, Spring Boot 3.4.1 not 3.2.0, DGS 10.2.0 not 10.0.4)
- **Required minimum versions**: JDK 21.0.4+, Spring Boot 3.0+, Netflix DGS 10.0.4+ (latest 10.x ONLY, NOT 11.x)
- **StandardChannel enum**: Include `StandardChannel` enum in standard components validation (values: RWD, IPHONE_APP, ANDROID_APP, WEB, IPHONE_WEB, ANDROID_WEB, POS, KIOSK)
- **Spring Boot security constraints**: For Sephora projects, use Spring Boot **3.x ONLY** (NOT 4.x due to no security agreement) - document downgrade requirements if service is on 4.x
- **Enum naming validation**: MANDATORY validation that ALL enum values use SCREAMING_SNAKE_CASE (e.g., SHIP_TO_HOME not ShipToHome)
- **Federation library monitoring**: Document gap between Federation spec and Java library versions, provide monitoring links for updates
- **Version requirement clarity**: Clearly distinguish between "latest available" and "latest spec" when version gaps exist

### v2.9 (2026-03-05) - **Type System Design Principles**
- **Universal ID scalar rule**: ALL identifier fields MUST use ID scalar - database IDs, foreign keys, AND business identifiers (SKUs, promo codes, order numbers, etc.)
- **Rationale**: ID scalar is semantically correct for any identifier, provides type flexibility (accepts string/int), and signals identifier intent to clients
- **Extract common + JSON pattern**: When modeling flexible/dynamic data (key-value maps, extensible attributes), extract common/known fields as typed properties, use JSON scalar for uncommon/dynamic properties
- **Type safety vs flexibility balance**: Use enums when value set is controlled/fixed by your team, use String when values are dynamic/external or controlled by third parties
- **Standard scalars over custom**: Prefer standard scalars from supergraph (JSON, DateTime, Date) over custom scalars - better tooling support, client compatibility, and discoverability
- **Business identifier examples**: Product SKUs, order numbers, promo codes, coupon codes, transaction IDs, reference numbers - all use ID scalar even if they're strings in the database

### v2.8 (2026-03-04) - **Field Naming Consistency & Type Safety**
- **Consistent field naming**: Use matching key field names throughout schema where applicable (e.g., entity @key fields, foreign key references)
- **Proper scalar types**: Use Date scalar for date-only fields and DateTime for timestamp fields where applicable - avoid String! for temporal data
- **Conditional scalar inclusion**: Include Date and DateTime scalars in schema header when temporal fields are present
- **Breaking change detection**: Explicitly mark and warn about breaking changes to existing production types
- **Backward compatibility preservation**: Existing production types remain unchanged even if field names differ from new types
- **Field naming validation**: Pre-validate that fields referencing entities use consistent naming patterns
- **Reduced documentation redundancy**: Streamlined artifact generation to reduce token usage while maintaining quality

### v2.7 (2026-03-03) - **Schema Validation Hardening**
- **MANDATORY @contact directive**: Always include directive definition at schema header
- **Conditional scalar definitions**: Only define scalars that are actually used (e.g., DateTime only if DateTime fields exist)
- **Automated enum detection**: Scan for String fields with documented finite values and convert to enums
- **Standard components enforcement**: Run `/validate-standard-components` to detect and replace custom types with Sephora Enterprise standards
- **Output location**: Generate migration package at ROOT LEVEL of working directory as `{repo-name}-graphql-migration/` (NOT /tmp, NOT graph_context/)
- **Post-generation validation**: Run automated checks for missing definitions, enum opportunities, and standard component usage

### v2.6 (2026-02-27) - **Standardized Output Structure**
- Enforce exact filenames for all generated artifacts
- **Required files:** schema.graphql, MIGRATION-SUMMARY.md, README.md, SCHEMA-CHANGES.md, SCHEMA-VALIDATION-REPORT.md, IMPLEMENTATION-CHECKLIST.md, FEDERATION-DESIGN.md, DGS-IMPLEMENTATION.md, PLATFORM-RECOMMENDATIONS.md
- Remove one-off documentation files (CONTACT-DIRECTIVE-ADDED.md)
- Ensure consistency across all migration packages

### v2.5 (2026-02-27) - **Modern Federation 2 Syntax**
- Use `type` instead of `extend type` (extend keyword is optional/deprecated in Fed 2)
- Add type-level descriptions matching omni-product-service pattern (`"""product model"""`)
- Use `extend schema @contact(...)` instead of `schema { query: Query mutation: Mutation }`
- Remove custom `@contact` directive definition (it's built-in to Federation)

### v2.4 (2026-02-27) - **Contact Directive & Schema Standards**
- Add `@contact` directive to all generated schemas
- Remove creation date comments in favor of contact metadata
- Contact directive includes team name, URL, and emergency contact info

### v2.3 (2026-02-27) - **Federation 2 Enforcement**
- NEVER use `@external` directive (Fed 2 auto-infers from `@key`)
- Updated all examples to clean Federation 2 syntax

### v2.2 (2026-02-24) - **Anti-Hallucination Protocol**
- Entity extraction and validation before code generation
- All examples grounded in actual schema.graphql

### v2.1 (2026-02-23) - **Implementation Code Generation**
- Schema validation & refinement with automated fixes
- Production-ready code for 4 frameworks
- Federation integration testing

### v2.0 - **Supergraph Analysis**
- Entity reuse and platform recommendations