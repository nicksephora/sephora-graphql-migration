# Migrate to GraphQL Skill

> **Analyze any repository and generate a recommended GraphQL schema for migration**

## Overview

The `/seph-migrate-to-graphql` skill analyzes a GitHub repository (REST API, microservice, etc.) and generates a comprehensive GraphQL migration strategy, including:

- Complete GraphQL schema design
- Migration approach recommendation (Apollo Connectors vs. native)
- Implementation guide and checklists
- Federation patterns (if applicable)
- Performance and best practices recommendations

## Quick Start

```bash
# Analyze a repository by URL
/seph-migrate-to-graphql https://github.com/myorg/user-service

# Analyze by repo name
/seph-migrate-to-graphql myorg/user-service

# Search for a repository
/seph-migrate-to-graphql "authentication service"

# Interactive mode (will prompt for details)
/seph-migrate-to-graphql
```

## What It Does

### 1. Repository Discovery
- Accepts GitHub URL, repo name, or search term
- Uses GitHub MCP tools to find and access the repository
- For search terms, presents top matches for selection

### 2. OpenAPI/Swagger Detection (NEW in v2.21)
- **Automatically detects** OpenAPI 3.x and Swagger 2.x specifications
- **Parses spec files** to extract endpoints, models, and authentication
- **50% faster** analysis for REST APIs with specifications
- **85%+ schema coverage** directly from spec
- **Graceful fallback** to code analysis if no spec found

### 3. Codebase Analysis
- Identifies API endpoints (REST, gRPC, etc.)
- Extracts data models and entities
- Analyzes database schemas
- Detects authentication/authorization patterns
- Maps relationships between entities
- **Hybrid approach** when OpenAPI spec is available (spec + code analysis)

### 4. Security & Compliance Validation (NEW in v2.23)
- **PII Detection:** Automatically identifies 25+ PII field patterns
- **CCPA Compliance:** California Consumer Privacy Act validation
- **State Privacy Laws:** Multi-state coverage (VA, CO, CT, UT)
- **PCI-DSS:** Payment card data detection
- **Authorization:** Auto-generates `@policy` and `@pii` directives based on PII classification
- **Data Masking:** TypeScript utilities for logging
- **USA-focused:** CCPA and state laws (no GDPR)

### 3. Schema Generation
- Creates GraphQL types from data models
- Generates queries and mutations from API endpoints
- Designs input types for mutations
- Adds federation directives if needed
- Follows Apollo GraphQL best practices

### 4. Migration Strategy
- Recommends best approach (Connectors vs. native)
- Generates Apollo Connectors schema (if REST API)
- Provides resolver implementation patterns (if native)
- Includes batching and performance optimizations

### 5. Deliverables
- `schema.graphql` - Complete GraphQL schema
- `connectors.graphql` - Apollo Connectors schema (if applicable)
- `MIGRATION-GUIDE.md` - Step-by-step implementation plan
- `IMPLEMENTATION-CHECKLIST.md` - Developer tasks

## Standalone Detection Commands (NEW in v2.27)

The migration skill now includes three standalone commands that can be used independently for quick analysis:

### `/graphql:migration-graphql-detection`
Analyze existing GraphQL schemas for federation readiness and migration path.

**Use when:**
- You have a GraphQL schema and want to assess federation status
- Need to identify entity ownership conflicts
- Want to determine if schema needs refactoring
- Checking for Fed 1.x → Fed 2.x upgrade opportunities

**Outputs:** `GRAPHQL-SCHEMA-ANALYSIS.md`

```bash
# Auto-detect schema in current directory
/graphql:migration-graphql-detection

# Specify schema file
/graphql:migration-graphql-detection src/schema.graphql
```

### `/graphql:migration-openapi-detection`
Analyze OpenAPI/Swagger specifications for GraphQL migration planning.

**Use when:**
- You have an OpenAPI 3.x or Swagger 2.0 spec
- Need to map REST endpoints to GraphQL operations
- Want to estimate migration coverage from spec
- Evaluating Apollo Connectors approach

**Outputs:** `OPENAPI-ANALYSIS.md`

```bash
# Auto-detect OpenAPI spec
/graphql:migration-openapi-detection

# Specify spec file
/graphql:migration-openapi-detection openapi.yaml
```

### `/graphql:migration-full-code-analysis`
Full codebase analysis when no specification exists.

**Use when:**
- No GraphQL schema or OpenAPI spec available
- API defined only in code (controllers, handlers)
- Need to reverse-engineer API surface from implementation
- Existing spec is outdated (<50% coverage)

**Outputs:** `CODEBASE-ANALYSIS.md`

```bash
# Analyze current repository
/graphql:migration-full-code-analysis

# Analyze with framework hint
/graphql:migration-full-code-analysis --framework="Spring Boot"
```

### `/graphql:detect-scalar-enum-opportunities`
Detect custom scalar and standard enum opportunities from migration analysis.

**Use when:**
- After completing codebase analysis (Step 4)
- Want to identify type safety improvements
- Need to standardize status/category fields
- Looking for opportunities to use platform standards

**Outputs:** `SCALAR-ENUM-OPPORTUNITIES.md`

```bash
# Auto-detect from cached analysis
/graphql:detect-scalar-enum-opportunities

# Specify analysis file
/graphql:detect-scalar-enum-opportunities --analysis=analysis.json
```

**Detects:**
- Custom scalars: DateTime, SKU, Email, PhoneNumber, Money, Percentage, TrackingNumber
- Standard enums: OrderStatus, StandardChannel, InventoryStatus, Priority
- Platform standards check to avoid duplicates
- Prioritized recommendations (P0: Use existing, P1: High-value new)

**Note:** The main `/seph-migrate-to-graphql` skill automatically uses these commands based on what it finds in the repository (git timestamp-based detection).

## When to Use This Skill

Use `/seph-migrate-to-graphql` when:
- ✅ **GraphQL→GraphQL**: Migrating standalone GraphQL to federated subgraph (NEW v2.22)
- ✅ **GraphQL Refactoring**: Updating schema to follow Sephora standards (NEW v2.22)
- ✅ **Monolith Splitting**: Breaking large GraphQL service into subgraphs (NEW v2.22)
- ✅ **Federation Upgrade**: Migrating Federation 1.x to 2.x (NEW v2.22)
- ✅ **REST→GraphQL**: Migrating a REST API to GraphQL
- ✅ **OpenAPI→GraphQL**: Auto-generate from OpenAPI spec (50% faster)
- ✅ Adding GraphQL layer to existing service
- ✅ Understanding what GraphQL schema should look like
- ✅ Evaluating Apollo Connectors vs. native GraphQL
- ✅ Need schema design recommendations
- ✅ Want to see federation patterns for a service

## Prerequisites

- **GitHub access** - Repository must be accessible
- **MCP tools** - GitHub MCP tools must be available
- **Rover CLI** (optional) - For schema validation
- **Repository permissions** - Read access to target repo

## Migration Approaches

### Apollo Connectors (Recommended for REST APIs)

**Best for:**
- Existing stable REST APIs
- Quick time-to-market
- Teams preferring incremental migration
- APIs that will continue alongside GraphQL

**Generates:**
- Schema with `@source` and `@connect` directives
- REST endpoint to GraphQL field mappings
- Batching strategies to prevent N+1 queries
- Entity resolution patterns

**Example output:**
```graphql
@source(name: "users_api", http: { baseURL: "{$env.API_URL}" })

type Query {
  user(id: ID!): User
    @connect(
      source: "users_api"
      http: { GET: "/users/{$args.id}" }
      selection: "id email name"
    )
}
```

### Native GraphQL Server

**Best for:**
- Greenfield projects
- APIs needing redesign
- Advanced GraphQL features (subscriptions, custom directives)
- Long-term GraphQL-first strategy

**Generates:**
- Schema with types, queries, mutations
- Resolver implementation patterns
- DataLoader batching strategies
- Authentication middleware recommendations

## Output Structure

```
graphql-migration/
├── schema.graphql                   # Complete GraphQL schema
├── connectors.graphql              # Apollo Connectors schema (if REST)
├── MIGRATION-GUIDE.md              # Implementation guide
└── IMPLEMENTATION-CHECKLIST.md     # Developer tasks
```

## Examples

### Example 1: REST API Migration

```bash
$ /seph-migrate-to-graphql https://github.com/myorg/user-service

# Analyzes Express REST API with PostgreSQL
# Recommends: Apollo Connectors
# Generates: schema.graphql + connectors.graphql
# Output: 5 types, 8 queries, 6 mutations
```

### Example 2: Search and Select

```bash
$ /seph-migrate-to-graphql "product catalog"

# Shows search results:
# 1. myorg/product-catalog-api
# 2. myorg/product-service
# 3. myorg/catalog-gateway
#
# User selects #1
# Proceeds with analysis
```

### Example 3: Multi-Service Repository

```bash
$ /seph-migrate-to-graphql myorg/monorepo

# Detects multiple services
# Asks which service to analyze
# Suggests federation patterns
# Identifies shared entities
```

## Schema Design Principles

### Types
- `PascalCase` for type names (User, Order)
- `camelCase` for field names (createdAt, firstName)
- `UPPER_SNAKE_CASE` for enums (PENDING, APPROVED)
- `!` for non-null fields

### Nullability
```graphql
# Required field
email: String!

# Optional field
phone: String

# Non-null list with non-null items
orders: [Order!]!
```

### Input Types
```graphql
input CreateUserInput {
  email: String!
  name: String!
  age: Int
}

type Mutation {
  createUser(input: CreateUserInput!): User!
}
```

### Pagination
```graphql
# Simple pagination
users(limit: Int = 10, offset: Int = 0): [User!]!

# Cursor-based (recommended)
users(first: Int, after: String): UserConnection!

type UserConnection {
  edges: [UserEdge!]!
  pageInfo: PageInfo!
}
```

## Advanced Features

### GraphQL-to-GraphQL Migration (NEW in v2.22)

**Migrate existing GraphQL services to Apollo Federation or refactor to standards.**

#### Workflow 1: Standalone → Federated Subgraph

**Scenario:** You have a working GraphQL service that's not federated.

```bash
/seph-migrate-to-graphql https://github.com/myorg/graphql-user-service

# Detected: Standalone GraphQL schema
# ✅ Will add federation directives
# ✅ Identified 3 entity candidates
# ⚡ Instant federation setup
```

**Before (Standalone):**
```graphql
type Query {
  user(id: ID!): User
}

type User {
  id: ID!
  email: String!
  orders: [Order!]!
}
```

**After (Federated):**
```graphql
extend schema
  @link(url: "https://specs.apollo.dev/federation/v2.12")
  @contact(name: "User Team", url: "...")

"""User entity owned by this subgraph"""
type User @key(fields: "id") {
  id: ID!
  email: String!
  orders: [Order!]!
}

# Plus __resolveReference implementation guide
```

**Generated files:**
- `schema.graphql` - Federated schema
- `schema-original.graphql` - Original for comparison
- `FEDERATION-MIGRATION-GUIDE.md` - Step-by-step instructions
- `ENTITY-OWNERSHIP-ANALYSIS.md` - Own vs reference decisions

---

#### Workflow 2: Schema Refactoring

**Scenario:** Existing GraphQL schema doesn't follow standards.

**Issues detected:**
```
⚠️  3 types with lowercase names (should be PascalCase)
⚠️  5 ID fields using String (should use ID scalar)
⚠️  8 date fields using String (should use DateTime)
⚠️  2 status fields without enums
⚠️  10 types missing MCP descriptions
```

**Auto-fixes applied:**
- ✅ Rename `user` → `User`
- ✅ Change `userId: String` → `id: ID`
- ✅ Change `createdAt: String` → `createdAt: DateTime`
- ✅ Create `UserStatus` enum
- ✅ Add MCP-ready descriptions

**Output:** `SCHEMA-REFACTORING-REPORT.md` with before/after comparison

---

#### Workflow 3: Monolith Splitting

**Scenario:** Large GraphQL service needs domain separation.

```bash
# Detected large schema:
📊 Types: 85
📊 Queries: 45
📊 Mutations: 32

🎯 Recommended split into 3 subgraphs:
   1. user-service (18 types)
   2. order-service (12 types)
   3. product-service (15 types)
```

**Generated:** `MONOLITH-SPLITTING-PLAN.md` with:
- Domain boundaries
- Entity ownership
- Migration sequence
- Deployment strategy

---

#### Workflow 4: Federation 1 → 2 Upgrade

**Before (Fed 1.x):**
```graphql
type User @key(fields: "id") {
  id: ID! @external
  orders: [Order!]! @requires(fields: "id")
}
```

**After (Fed 2.x):**
```graphql
extend schema
  @link(url: "https://specs.apollo.dev/federation/v2.12")

type User @key(fields: "id") {
  id: ID!  # @external auto-inferred
  orders: [Order!]!  # @requires not needed for keys
}
```

**Automated changes:**
- ✅ Add `@link` directive
- ✅ Remove `@external` from `@key` fields
- ✅ Clean up unnecessary `@requires`

---

### Security & Compliance Validation (NEW in v2.23)

**Automatically validate schemas against USA privacy laws and retail security standards.**

#### PII Detection & Classification

```bash
/seph-migrate-to-graphql myorg/user-service

# Security validation output:
📊 PII Detection Results:
   🔴 High-Risk PII: 2 fields (SSN, Credit Card)
   ⚠️  Standard PII: 6 fields (email, phone, name, address)
   🛍️  Retail-Specific PII: 3 fields (loyalty, purchase history, beauty profile)

🔐 Authorization Coverage: 60% (9/15 PII fields protected)
⚠️  CCPA Compliance: 60% (3/5 requirements met)
```

#### Generated Security Reports

**1. PII Detection Report:**
- High-risk PII identification (SSN, credit cards, medical)
- Standard PII (email, phone, name, address)
- Retail-specific PII (loyalty, beauty profile, purchases)
- Masking recommendations for each field type

**2. CCPA Compliance Report:**
```markdown
## CCPA Requirements Checklist

✅ Right to Know - `user(id)` query exists
⚠️  Right to Delete - Mutation exists, needs cascade verification
❌ Right to Opt-Out - Missing `ccpaOptOut` field
✅ Non-Discrimination - No premium tiers
⚠️  Data Security - Missing authorization directives

**Compliance Score:** 60% (3/5 met)
```

**3. Authorization Recommendations:**
```graphql
# Auto-generated directive suggestions

type User {
  # Standard PII - user access
  email: String!
    @policy(policies: [["loggedIn"]])
    @pii(level: STANDARD)

  # High-risk PII - restricted access
  ssn: String
    @policy(policies: [["loggedIn"]])
    @pii(level: RESTRICTED)

  # Retail PII
  loyaltyAccount: LoyaltyAccount
    @policy(policies: [["loggedIn"]])
    @pii(level: STANDARD)

  # CCPA compliance
  ccpaOptOut: Boolean!
    @policy(policies: [["loggedIn"]])
}
```

**4. Data Masking Utilities:**
```typescript
// Auto-generated masking functions

import { maskPII } from './MASKING-UTILITIES';

// Email: john.doe@example.com → jo***@example.com
maskPII.email('john.doe@example.com');

// SSN: 123-45-6789 → ***-**-6789
maskPII.ssn('123-45-6789');

// Phone: (555) 123-4567 → ***-***-4567
maskPII.phone('(555) 123-4567');

// Loyalty: BI123456789 → BI******789
maskPII.loyaltyNumber('BI123456789');
```

**5. Security Validation Report:**
```markdown
## Critical Issues (Production Blockers)

🔴 P0: Credit Card Data in Schema
   - Field: `creditCardNumber: String`
   - Issue: PCI-DSS violation
   - Fix: Remove field, use tokenization
   - Timeline: Immediate

🔴 P0: SSN Missing PII Classification
   - Field: `ssn: String`
   - Issue: High-risk PII without @pii directive
   - Fix: Add `@pii(level: RESTRICTED)` directive
   - Timeline: Before production

⚠️  P1: Missing Authorization on 6 PII Fields
   - Fix: Add `@policy(policies: [["loggedIn"]])` directives
   - Timeline: This sprint
```

#### Compliance Coverage

**CCPA (California Consumer Privacy Act):**
- Right to Know ✅
- Right to Delete ⚠️
- Right to Opt-Out ❌
- Non-Discrimination ✅
- Data Security ⚠️

**State Privacy Laws (VA, CO, CT, UT):**
- Consent Management
- Opt-Out Targeting
- Data Minimization ✅
- Purpose Limitation ✅

**PCI-DSS (Payment Cards):**
- Detects credit card storage violations
- Recommends tokenization
- Validates encryption requirements

#### Generated Files
```
service-graphql-migration/
├── PII-DETECTION-REPORT.md
├── CCPA-COMPLIANCE-REPORT.md
├── AUTHORIZATION-RECOMMENDATIONS.md
├── MASKING-UTILITIES.ts
├── SECURITY-VALIDATION-REPORT.md
└── DATA-CLASSIFICATION.md
```

---

### Multi-Service Coordination (NEW in v2.26)

**Automatically detect related services and generate coordinated migration plans for optimal entity ownership and deployment sequencing.**

#### Automatic Dependency Detection

```bash
/seph-migrate-to-graphql myorg/user-service

# Dependency analysis output:
🔍 Analyzing service dependencies...
📊 Related Services Detected: 3
     - order-service
     - review-service
     - notification-service

🔗 Building dependency graph...
```

**Related services are identified by:**
- Shared entities in entity registry
- Cross-service entity references in supergraph
- Entity extensions (fields added by other services)

---

#### Interactive Coordination

**User chooses migration approach:**

```
╔════════════════════════════════════════════════════════════╗
║         Multi-Service Migration Coordination              ║
╚════════════════════════════════════════════════════════════╝

The following services share entities with user-service:

  • order-service
    └─ order-service references User (owned by user-service)

  • review-service
    └─ review-service references User (owned by user-service)

  • notification-service
    └─ notification-service references User, Order

Migration Options:

  [A] Migrate user-service only (fastest)
      Duration: ~3-5 days
      Risk: Related services must coordinate entity ownership later

  [B] Coordinate with related services (recommended)
      Duration: ~2-3 weeks (3 services)
      Benefit: Optimal entity ownership, validated composition

  [C] Skip coordination (continue independently)
      Same as option A

Select migration approach:
```

---

#### Dependency Graph

**Auto-generated Mermaid diagram:**

```mermaid
graph TD
  user-service["user-service"]
  product-service["product-service"]
  order-service["order-service"]
  review-service["review-service"]
  notification-service["notification-service"]

  user-service --> order-service
  product-service --> order-service
  user-service --> review-service
  product-service --> review-service
  order-service --> notification-service
  review-service --> notification-service
```

---

#### Migration Phases

**Coordinated migration sequences services by dependency:**

**Phase 1: Entity Owners** (Week 1)
- Services that own entities (have `@key` directives)
- No dependencies - can migrate first
- Examples: user-service, product-service

**Phase 2: Entity Extenders** (Week 2)
- Services that extend entities owned by others
- Depends on Phase 1 services being deployed
- Examples: order-service, review-service

**Phase 3: Entity Referencers** (Week 3)
- Services that only reference entities
- Depends on Phase 1+2 services
- Examples: notification-service

---

#### Entity Ownership Allocation

**Clear ownership distribution:**

| Entity | Owner | Extenders | Referencers |
|--------|-------|-----------|-------------|
| User | user-service | order-service, review-service | notification-service |
| Product | product-service | order-service, review-service | - |
| Order | order-service | - | notification-service |
| Review | review-service | - | notification-service |
| Notification | notification-service | - | - |

**Ownership decisions based on:**
1. Database access (write access = owner)
2. Business logic location
3. Existing ownership in supergraph
4. Service naming convention
5. Dependency minimization

---

#### Generated Coordination Artifacts

**Option B generates comprehensive plan:**

```
multi-service-coordination/
├── DEPENDENCY-GRAPH.md               # Mermaid visualization
├── ENTITY-OWNERSHIP-ALLOCATION.md    # Ownership table
├── COORDINATION-PLAN.md              # Multi-service migration plan
└── DEPLOYMENT-SEQUENCE.md            # Phase-by-phase deployment

user-service-graphql-migration/
├── schema.graphql
├── __tests__/
└── ...

order-service-graphql-migration/
├── schema.graphql
├── __tests__/
└── ...

review-service-graphql-migration/
├── schema.graphql
├── __tests__/
└── ...
```

---

#### Deployment Orchestration

**Phase-based rollout with validation:**

```markdown
## Deployment Sequence

### Deploy Phase 1 (Day 1)
1. Deploy user-service to dev
2. Deploy product-service to dev
3. Validate supergraph composition
4. Deploy to staging
5. Run integration tests
6. Deploy to production (phased rollout)

### Deploy Phase 2 (Day 8)
1. Deploy order-service to dev
2. Deploy review-service to dev
3. Validate composition with phase 1 services
4. Deploy to staging
5. Run cross-service integration tests
6. Deploy to production

### Deploy Phase 3 (Day 15)
1. Deploy notification-service to dev
2. Validate full supergraph
3. Deploy to staging
4. Run end-to-end tests
5. Deploy to production
```

---

#### Rollback Plans

**Phase-specific rollback with minimal blast radius:**

- **Phase 1 Rollback:** Revert user-service and product-service (no dependents yet)
- **Phase 2 Rollback:** Revert order-service and review-service (Phase 1 remains operational)
- **Phase 3 Rollback:** Revert notification-service (Phase 1+2 remain operational)

---

#### Cross-Service Validation

**Validates composition before deployment:**

```bash
✅ Composition successful
   Generated composed schema: composed-schema.graphql

🔍 Validating entity ownership...
   ✅ Entity User has single owner (user-service)
   ✅ Entity Product has single owner (product-service)
   ✅ Entity Order has single owner (order-service)
   ✅ Entity Review has single owner (review-service)
   ✅ Entity Notification has single owner (notification-service)
```

---

#### Benefits

- **Automatic detection:** No manual service discovery needed
- **Optimal sequencing:** Topological sort ensures correct migration order
- **Clear ownership:** Eliminates entity ownership disputes
- **Validated composition:** Catches conflicts before deployment
- **Risk mitigation:** Phase-based rollout with rollback plans
- **Time estimation:** Accurate 2-3 week timeline for coordinated migrations
- **Parallel migration:** Services in same phase can migrate concurrently

---

### Auto-Generated Executable Tests (NEW in v2.25)

**Generate complete, runnable test suites that execute immediately without modification.**

#### Framework Auto-Detection

```bash
/seph-migrate-to-graphql myorg/user-service

# Framework detection output:
🔍 Detecting tech stack...
   Framework: TypeScript/Node.js
   Test Framework: Jest

📊 Test generation plan:
   Entities with @key: 3
   Queries: 8
   Mutations: 6
```

**Supported frameworks:**
- TypeScript/Jest (primary)
- Java/JUnit 5 + DGS Test
- Python/pytest

---

#### Generated Test Suites

**1. Resolver Unit Tests** (`__tests__/resolvers/`)
- 100% coverage of all queries, mutations, field resolvers
- Mocked dependencies (DataSources, DataLoaders)
- AAA pattern (Arrange-Act-Assert)

```typescript
describe('User Resolvers', () => {
  it('should fetch user by ID', async () => {
    // Arrange
    const userId = 'user-123';
    const expectedUser = fixtures.user();
    mockDataSource.getUserById.mockResolvedValue(expectedUser);

    // Act
    const result = await userResolvers.Query.user({}, { id: userId }, context, {} as any);

    // Assert
    expect(result).toEqual(expectedUser);
    expect(mockDataSource.getUserById).toHaveBeenCalledWith(userId);
  });
});
```

---

**2. Integration Tests** (`__tests__/integration/`)
- Full GraphQL operation testing
- End-to-end with Apollo Server
- Realistic query patterns

```typescript
it('should fetch user with nested orders', async () => {
  const query = gql`
    query GetUserWithOrders($userId: ID!) {
      user(id: $userId) {
        id
        email
        orders(first: 5) {
          edges {
            node {
              id
              total
            }
          }
        }
      }
    }
  `;

  const response = await server.executeOperation({ query, variables: { userId: 'user-123' } });

  expect(response.body.singleResult.errors).toBeUndefined();
  expect(response.body.singleResult.data?.user.orders).toBeDefined();
});
```

---

**3. Federation Tests** (`__tests__/federation/`)
- Entity resolution for all @key entities
- Batch loading validation
- Reference resolver testing

```typescript
it('should resolve User entity by ID', async () => {
  const query = gql`
    query($_representations: [_Any!]!) {
      _entities(representations: $_representations) {
        ... on User {
          id
          email
        }
      }
    }
  `;

  const representations = [{ __typename: 'User', id: 'user-123' }];
  const response = await server.executeOperation({ query, variables: { _representations: representations } });

  expect(response.body.singleResult.data?._entities).toHaveLength(1);
});
```

---

**4. Performance Tests** (`__tests__/performance/`)
- Query complexity limits
- DataLoader batching verification
- N+1 query prevention

```typescript
it('should batch database queries for list fields', async () => {
  const dbQuerySpy = jest.spyOn(userDataSource, 'query');

  await server.executeOperation({ query: getUsersWithOrders });

  // Verify DataLoader batching:
  // Should make 2 queries total (1 for users, 1 batched for all orders)
  // NOT 11 queries (1 for users + 10 individual order queries)
  expect(dbQuerySpy).toHaveBeenCalledTimes(2);
});
```

---

**5. Security Tests** (`__tests__/security/`)
- Authorization directive enforcement
- PII masking validation
- Role-based access control

```typescript
it('should deny access to protected fields without authentication', async () => {
  const response = await server.executeOperation({ query: getUserEmail });

  // Expect error or null for protected fields
  expect(response.body.singleResult.errors).toBeDefined();
});

it('should allow access with valid roles', async () => {
  const response = await server.executeOperation(
    { query: getUserEmail },
    { contextValue: { user: { id: 'user-123', roles: ['USER_READ'] } } }
  );

  expect(response.body.singleResult.errors).toBeUndefined();
  expect(response.body.singleResult.data?.user.email).toBeDefined();
});
```

---

#### Test Fixtures with Realistic Data

```typescript
// Auto-generated using @faker-js/faker

export const fixtures = {
  user: () => ({
    id: faker.string.uuid(),
    email: faker.internet.email(),
    firstName: faker.person.firstName(),
    lastName: faker.person.lastName(),
    createdAt: faker.date.past().toISOString()
  }),

  createUserInput: () => ({
    email: faker.internet.email(),
    firstName: faker.person.firstName(),
    lastName: faker.person.lastName()
  })
};

// Generate multiple
const users = generateMany(fixtures.user, 10);
```

---

#### Zero Configuration Execution

```bash
# TypeScript/Jest
npm test                    # Run all tests
npm run test:watch          # Watch mode
npm run test:ci             # CI mode with coverage

# Java/Gradle
./gradlew test              # Run all tests
./gradlew test jacocoTestReport  # With coverage
```

**Test scripts automatically added to package.json:**
```json
{
  "scripts": {
    "test": "jest --coverage",
    "test:unit": "jest --testPathPattern=__tests__/resolvers",
    "test:integration": "jest --testPathPattern=__tests__/integration",
    "test:federation": "jest --testPathPattern=__tests__/federation",
    "test:performance": "jest --testPathPattern=__tests__/performance",
    "test:security": "jest --testPathPattern=__tests__/security",
    "test:watch": "jest --watch",
    "test:ci": "jest --coverage --ci --maxWorkers=2"
  }
}
```

---

#### Coverage Thresholds

**Auto-configured in jest.config.js:**
```javascript
coverageThresholds: {
  global: {
    branches: 80,
    functions: 90,
    lines: 90,
    statements: 90
  }
}
```

---

#### Generated Files

```
service-graphql-migration/
├── __tests__/
│   ├── resolvers/
│   │   ├── User.test.ts              # Resolver unit tests
│   │   └── Order.test.ts
│   ├── integration/
│   │   └── user.integration.test.ts  # End-to-end tests
│   ├── federation/
│   │   └── entity-resolution.test.ts # Federation tests
│   ├── performance/
│   │   └── query-complexity.test.ts  # Performance tests
│   ├── security/
│   │   └── authorization.test.ts     # Security tests
│   ├── fixtures/
│   │   └── index.ts                  # Test data fixtures
│   └── test-utils/
│       ├── mockContext.ts            # Context mocks
│       └── createTestServer.ts       # Server setup
├── jest.config.js                    # Jest configuration
├── TEST-EXECUTION-GUIDE.md           # Complete test guide
└── package.json                      # Test scripts added
```

---

#### Benefits

- **Executable Immediately:** Run `npm test` without any modifications
- **Zero Templates:** Actual runnable code, not placeholders
- **Comprehensive:** Unit, integration, federation, performance, security tests
- **Framework-Aware:** Auto-detects TypeScript/Java/Python and generates appropriate tests
- **Realistic Data:** Uses faker for proper test fixtures
- **100% Resolver Coverage:** All queries, mutations, field resolvers tested
- **Federation Validated:** Entity resolution and batching tested
- **N+1 Prevention:** Verifies DataLoader batching reduces queries by 80-95%
- **Security Enforced:** Authorization directives tested
- **CI/CD Ready:** Test scripts in package.json or build.gradle

---

### Cost & Performance Estimation (NEW in v2.24)

**Estimate GraphOS costs, query complexity, and performance characteristics before migration.**

#### GraphOS Cost Projection

```bash
/seph-migrate-to-graphql myorg/user-service

# Cost estimation output:
💰 Estimating GraphOS costs...
   Estimated monthly operations: 5,000,000
   Recommended tier: Enterprise Starter
   Base monthly cost: $1,500

📊 Total Monthly Cost: $1,575 ($1,500 GraphOS + $75 Redis)
📊 Cost per Operation: $0.000315
```

**Generated cost report:**
```markdown
## GraphOS Subscription
- **Recommended Tier:** Enterprise Starter
- **Monthly Base Cost:** $1,500
- **Included Operations:** 10M/month
- **Estimated Usage:** 5M/month
- **Overage Cost:** $0 (under quota)

## Infrastructure Costs
- Apollo Router: Included (open source)
- Database: No change (existing)
- Caching (Redis): ~$50-100/month

## Total: $1,575/month

## Break-Even Analysis
- REST: $2,000/month (current)
- GraphQL: $1,575/month
- **Savings:** $425/month (21%)
```

---

#### Performance Analysis

**Query complexity detection:**
```bash
🔍 Analyzing query complexity...
📊 Schema Complexity:
   Queries: 8
   Mutations: 6
   Types: 15
   List fields: 12

🔍 Scanning for N+1 query patterns...
   ⚠️  Potential N+1 risks: 12 list fields
   💡 Recommendation: Implement DataLoader for each
```

**Response time projections:**
```markdown
## Estimated Response Times

**Before Optimization:**
- P50: 120ms
- P95: 450ms
- P99: 1.2s

**After Optimization (DataLoader + caching):**
- P50: 35ms (71% improvement)
- P95: 120ms (73% improvement)
- P99: 280ms (77% improvement)
```

---

#### N+1 Query Detection

**Auto-detected patterns with fixes:**
```markdown
🔴 **HIGH RISK**
- `User.orders` - Requires DataLoader
- `Order.items` - Requires DataLoader
- `Product.reviews` - Requires DataLoader

## Fix: DataLoader Implementation

\`\`\`typescript
import DataLoader from 'dataloader';

const ordersByUserIdLoader = new DataLoader(async (userIds: string[]) => {
  const orders = await db.query(
    'SELECT * FROM orders WHERE user_id = ANY($1)',
    [userIds]
  );

  const ordersByUserId = new Map();
  userIds.forEach(id => ordersByUserId.set(id, []));
  orders.forEach(order => {
    ordersByUserId.get(order.user_id).push(order);
  });

  return userIds.map(id => ordersByUserId.get(id) || []);
});
\`\`\`

**Impact:**
- Without DataLoader: 1 + N queries (N = number of users)
- With DataLoader: 2 queries total (batched)
- **Query reduction:** 80-95%
```

---

#### Multi-Layer Caching Strategy

**4-layer architecture with 70-85% performance improvement:**

```
┌─────────────────────┐
│ Apollo Client Cache │  ← Normalized, optimistic UI
└──────────┬──────────┘
           │
┌──────────▼──────────┐
│   CDN (CloudFlare)  │  ← Public queries, 5-60 min TTL
└──────────┬──────────┘
           │
┌──────────▼──────────┐
│  Apollo Router      │  ← Query planning
└──────────┬──────────┘
           │
┌──────────▼──────────┐
│  Redis Cache        │  ← Resolver results, 1-60 min TTL
└──────────┬──────────┘
           │
┌──────────▼──────────┐
│  Database           │  ← Source of truth
└─────────────────────┘
```

**Cache configuration by entity:**
| Entity | Layer | TTL | Invalidation |
|--------|-------|-----|--------------|
| User | Redis | 5 min | Mutation-based |
| Product | CDN + Redis | 1 hour | Time-based |
| Category | CDN | 24 hours | Manual |
| Order | Redis | 1 min | Real-time |
| Cart | No cache | N/A | Always fresh |

---

#### Database Index Recommendations

**Auto-generated for foreign keys and composite indexes:**

```sql
-- Required for performance
CREATE INDEX idx_orders_user_id ON orders(user_id);
CREATE INDEX idx_order_items_order_id ON order_items(order_id);
CREATE INDEX idx_reviews_product_id ON reviews(product_id);

-- Composite indexes for common filters
CREATE INDEX idx_orders_user_status ON orders(user_id, status);
CREATE INDEX idx_products_category_active ON products(category_id, is_active);
```

---

#### Query Optimization Roadmap

**Prioritized implementation timeline:**

| Priority | Task | Impact | Effort | Timeline |
|----------|------|--------|--------|----------|
| P0 | DataLoaders for all list fields | High | 1-2 days | Week 1 |
| P1 | Pagination for unbounded queries | Med | 1 day | Week 2 |
| P2 | Complexity and depth limits | Med | 4 hours | Week 3 |
| P3 | Multi-layer caching | High | 2-3 days | Week 4 |

---

#### Generated Files

```
service-graphql-migration/
├── COST-ESTIMATION-REPORT.md
├── PERFORMANCE-ANALYSIS.md
├── QUERY-OPTIMIZATION-GUIDE.md
└── CACHING-STRATEGY.md
```

**Benefits:**
- **Cost Transparency:** Know GraphOS costs before migration
- **Performance Prediction:** Response time estimates before/after optimization
- **N+1 Prevention:** Identify all batching opportunities
- **ROI Quantified:** Break-even analysis vs existing infrastructure
- **Implementation Guide:** Complete DataLoader and caching examples

---

### OpenAPI/Swagger Auto-Import (NEW in v2.21)

**Automatically detects and parses API specifications for 50% faster analysis:**

**Supported formats:**
- OpenAPI 3.x (`.yaml`, `.yml`, `.json`)
- Swagger 2.0 (`.yaml`, `.yml`, `.json`)

**Automatic file detection in common locations:**
- `./docs/openapi.yaml`
- `./api-spec/openapi.yaml`
- `./src/main/resources/openapi.yaml`
- `./swagger.json`

**Type mapping examples:**
```yaml
# OpenAPI
User:
  type: object
  properties:
    id:
      type: string
      format: uuid
    email:
      type: string
      format: email
    createdAt:
      type: string
      format: date-time
    status:
      type: string
      enum: [ACTIVE, SUSPENDED]
```

**Generates GraphQL:**
```graphql
type User {
  id: ID!
  email: Email!
  createdAt: DateTime!
  status: UserStatus!
}

enum UserStatus {
  ACTIVE
  SUSPENDED
}
```

**Coverage reporting:**
```
✅ 15/15 endpoints from OpenAPI spec
✅ 12/15 types from spec (3 inferred from code)
✅ Authentication: Bearer token
📊 Total Confidence: 85%
⚡ Analysis time: 2 minutes (vs 4 minutes for full code analysis)
```

**Benefits:**
- **50% time savings** for spec-based REST APIs
- **Higher accuracy** - spec is the source of truth
- **Automatic** - no configuration required
- **Hybrid approach** - combines spec + code analysis
- **Graceful fallback** - uses code analysis if no spec found

### Federation Support
- Detects shared entities across services
- Generates `@key` directives
- Suggests entity ownership
- Creates reference resolvers

### Database-First Approach
- Analyzes database tables
- Generates types from schemas
- Creates CRUD operations

### Performance Optimization
- DataLoader patterns for batching
- Caching recommendations
- Query complexity limits
- N+1 query prevention

## Troubleshooting

### Repository Not Found
- Verify GitHub URL or repo name
- Check access permissions
- Try searching by keyword

### Private Repository Access
- Ensure GitHub authentication is configured
- Check MCP server permissions
- Verify repo access rights

### Complex Codebase
- Skill will use Explore agent for thorough analysis
- May take longer for large repositories
- Review and clarify ambiguous entities

### No API Detected
- Skill will ask for code location
- Point to API controllers/routes
- May analyze database schema instead

## Best Practices

1. **Review Generated Schema** - Don't blindly accept, validate against requirements
2. **Test Incrementally** - Migrate one endpoint at a time
3. **Use Federation** - For multi-service architectures
4. **Add Descriptions** - Make schema MCP/AI-ready
5. **Monitor Performance** - Track query complexity and response times
6. **Version Your Schema** - Use schema versioning strategies

## Related Skills

- `/apollo-connectors` - Deep dive into Connectors implementation
- `/graphql-schema` - GraphQL schema design best practices
- `/apollo-server` - Building native GraphQL servers
- `/rover` - Rover CLI operations and schema management

## Resources

- [Apollo GraphQL Docs](https://apollographql.com/docs)
- [Apollo Connectors](https://apollographql.com/docs/graphos/connectors)
- [GraphQL Best Practices](https://graphql.org/learn/best-practices)
- [Federation Documentation](https://apollographql.com/docs/federation)

## Feedback

Found an issue or have suggestions? Create an issue in the skills repository.

## License

MIT
