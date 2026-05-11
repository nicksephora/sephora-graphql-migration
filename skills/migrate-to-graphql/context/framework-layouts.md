# Framework Detection & File Layouts

## Framework Detection

```bash
# Detect framework from project files
if [ -n "$(find . -maxdepth 3 -not -path '*/node_modules/*' -not -path '*/venv/*' -not -path '*/.git/*' \( -name 'pom.xml' -o -name 'build.gradle' -o -name 'build.gradle.kts' \) 2>/dev/null | head -1)" ]; then
  FRAMEWORK="Netflix DGS"; FRAMEWORK_LOWER="java"
elif [ -n "$(find . -maxdepth 3 -not -path '*/node_modules/*' -not -path '*/venv/*' -not -path '*/.git/*' \( -name 'requirements.txt' -o -name 'pyproject.toml' \) 2>/dev/null | head -1)" ]; then
  FRAMEWORK="Strawberry GraphQL"; FRAMEWORK_LOWER="python"
elif [ -n "$(find . -maxdepth 3 -name 'Cargo.toml' 2>/dev/null | head -1)" ]; then
  FRAMEWORK="async-graphql"; FRAMEWORK_LOWER="rust"
else
  FRAMEWORK="Apollo Server 4.x"; FRAMEWORK_LOWER="typescript"
fi
```

## Schema File Placement

| Framework | Schema Path | Extension |
|-----------|-------------|-----------|
| Java/DGS | `implementation/src/main/resources/schema/schema.graphqls` | `.graphqls` **(REQUIRED by DGS)** |
| TypeScript/Node | `implementation/src/schema/schema.graphql` | `.graphql` |
| Python/Strawberry | `implementation/app/schema/schema.graphql` | `.graphql` |
| Rust/async-graphql | `implementation/schema/schema.graphql` | `.graphql` |
| Documentation (root) | `schema.graphql` | `.graphql` |

## Framework Selection Priority

1. **Match existing stack** — Use Java if service already uses Spring Boot
2. **TypeScript (Apollo Server)** — Default for new Node.js services
3. **Python (Strawberry)** — Default for new Python services
4. **Netflix DGS** — Default for new Java services

## Implementation File Structure

### TypeScript/Apollo Server

```
implementation/
├── src/
│   ├── index.ts                    # Apollo Server setup
│   ├── context.ts                  # GraphQL context type
│   ├── schema/schema.graphql       # Schema copy
│   ├── resolvers/
│   │   ├── index.ts                # Resolver exports
│   │   ├── query.resolvers.ts
│   │   ├── mutation.resolvers.ts
│   │   ├── field.resolvers.ts
│   │   └── entity.resolvers.ts
│   ├── dataloaders/*.dataloader.ts
│   ├── datasources/*.api.ts / *.db.ts
│   ├── models/*.ts
│   └── __tests__/*.test.ts
├── package.json
├── tsconfig.json
├── codegen.yml
└── .env.example
```

### Netflix DGS (Java/Spring Boot)

Canonical Maven + DGS layout — see **Rule 47** in `schema-standards.md` for the full enforcement pattern. Do NOT emit flat / capitalized directories like `DataFetchers/`, `EntityResolvers/`, `DataLoaders/` at module root — those don't compile under Maven and quality-gate FAILs on them.

```
implementation/{service-module}/
├── pom.xml                                            # Rule 46 — complete file, never additions
├── .env.example                                       # Rule 32 — every config key referenced by code
└── src/
    ├── main/
    │   ├── java/com/sephora/services/{domain}/
    │   │   ├── {Service}Application.java              # Rule 31 — @SpringBootApplication entry point
    │   │   ├── graphql/
    │   │   │   ├── fetcher/                           # @DgsComponent for Query/Mutation/field resolvers
    │   │   │   ├── entity/                            # @DgsEntityFetcher for OWNED entities ONLY (Rule 45)
    │   │   │   ├── dataloader/                        # @DgsDataLoader for OWN datastore batching ONLY (Rule 45)
    │   │   │   ├── scalar/                            # @DgsRuntimeWiring for custom scalars
    │   │   │   ├── instrumentation/                   # FederatedTracingInstrumentation, error handler
    │   │   │   └── config/                            # DGS config, secret interceptor, Spring beans
    │   │   ├── service/                               # business logic (often pre-existing in source repo)
    │   │   ├── client/                                # REST/gRPC upstream clients (Rule 33)
    │   │   └── model/                                 # DTOs / typed return models (Rule 34)
    │   └── resources/
    │       ├── schema/schema.graphqls                 # Rule 35 byte-identical to root schema.graphql
    │       └── application.yml                        # Rule 46 — complete config, not snippet
    └── test/java/com/sephora/services/{domain}/graphql/
        ├── fetcher/
        ├── entity/
        ├── dataloader/
        └── federation/
```

**Forbidden** (will FAIL the quality gate):
- Capitalized directory names: `DataFetchers/`, `EntityResolvers/`, `DataLoaders/`
- Schema files outside `src/main/resources/schema/` (e.g., `cart-subgraph/schema.graphqls` at module root)
- `pom-additions.xml` / `application-yml-additions.yml` snippets — Rule 46 requires complete files
- `*StubDataLoader.java` / `*StubEntityFetcher.java` for entities owned by another subgraph — Rule 45 forbids any resolution code for referenced entities

### Python/Strawberry

```
implementation/
├── app/
│   ├── main.py                     # FastAPI/Strawberry setup
│   ├── schema/schema.graphql
│   ├── schema.py
│   ├── resolvers/*.py
│   ├── dataloaders/*.py
│   ├── datasources/*.py
│   └── models/*.py
├── tests/**/*_test.py
├── requirements.txt (or pyproject.toml)
└── .env.example
```

### Rust/async-graphql

```
implementation/
├── src/
│   ├── main.rs
│   ├── schema.rs
│   ├── resolvers/*.rs
│   ├── dataloaders/*.rs
│   ├── datasources/*.rs
│   └── models/*.rs
├── schema/schema.graphql
├── tests/*.rs
├── Cargo.toml
└── .env.example
```

## Implementation Commands by Framework

| Task | TypeScript | Java/DGS | Python | Rust |
|------|-----------|----------|--------|------|
| Install | `npm install` | `mvn clean install` | `pip install -r requirements.txt` | `cargo build` |
| Run | `npm run dev` | `mvn spring-boot:run` | `uvicorn app.main:app` | `cargo run` |
| Test | `npm test` | `mvn test` | `pytest` | `cargo test` |
| Coverage | `npm run test:ci` | `mvn test jacoco:report` | `pytest --cov` | `cargo tarpaulin` |

## Key Components to Generate

1. **Resolver implementations** — one for EVERY query, mutation, field, and entity operation
2. **DataLoaders** — MANDATORY for all relationship fields and array types of OWNED/EXTENDED entities. BANNED for REFERENCED entities (Router handles batching).
3. **Data source adapters** — REST API clients, database adapters
4. **Server setup** — schema loading, context init, auth middleware
5. **Type definitions** — framework-native types matching schema
6. **Configuration files** — build files, env templates, codegen config
7. **Test implementations** — unit + integration tests

## Reference Resolver Patterns by Framework

| Framework | Pattern |
|-----------|---------|
| TypeScript | `__resolveReference` |
| Java/DGS | `@DgsEntityFetcher(name = "EntityName")` |
| Python/Strawberry | `resolve_reference` classmethod |
| Rust/async-graphql | `#[graphql(entity)]` method |

## Boilerplate Reference

Read `$SKILL_ROOT/templates/framework-examples/typescript-apollo-server-boilerplate.ts` (relative to skill root) for complete reference implementation. Adapt patterns to detected framework.
