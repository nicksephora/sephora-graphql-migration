---
description: Detect and analyze OpenAPI/Swagger specification for GraphQL migration (Stage 2)
model: opus
allowed-tools: [Read, Write, Grep, Glob, Bash, AskUserQuestion]
---

## Path Resolution

Set `SKILL_ROOT` to the absolute path of the `seph-migrate-to-graphql` skill directory (grandparent of this command file). You know the absolute path of this file — go up two levels.

```bash
export SKILL_ROOT="<absolute-path-two-levels-up-from-this-command-file>"
```


# Migration OpenAPI Detection (Stage 2)

Analyze existing OpenAPI/Swagger specification to plan REST-to-GraphQL migration.

## Purpose

Execute OpenAPI detection from the seph-migrate-to-graphql pipeline (Stage 2): OpenAPI/Swagger Detection.

**When to use:**
- REST API with OpenAPI 3.x or Swagger 2.0 specification
- Need to extract endpoints and types for GraphQL schema
- Map REST operations to GraphQL queries/mutations
- Calculate migration coverage from specification

**Workflow determined:** REST-to-GraphQL (hybrid: spec + code analysis)

## Input Requirements

**Required:**
- Path to OpenAPI/Swagger file
  - Can be provided as argument or detected automatically
  - Supported formats: `openapi.yaml`, `openapi.json`, `swagger.yaml`, `swagger.json`

**Optional:**
- Repository path (defaults to current working directory)

## Analysis Steps

### 1. Find OpenAPI/Swagger Files

```bash
# Find all OpenAPI/Swagger specification files
find . -type f \( \
  -name "openapi.yaml" -o \
  -name "openapi.yml" -o \
  -name "openapi.json" -o \
  -name "swagger.yaml" -o \
  -name "swagger.yml" -o \
  -name "swagger.json" -o \
  -name "api-spec.yaml" -o \
  -name "api-spec.yml" \
\) -not -path "*/node_modules/*" \
  -not -path "*/dist/*" \
  -not -path "*/build/*"
```

If multiple files found, use the most recently modified or prompt user to select.

### 2. Parse Specification

Detect specification version:
- **OpenAPI 3.x**: `openapi: 3.0.0` or `openapi: 3.1.0`
- **Swagger 2.0**: `swagger: "2.0"`

Extract key sections:
- `paths` - API endpoints
- `components.schemas` or `definitions` - Data models
- `securitySchemes` - Authentication methods

### 3. Extract Endpoints

Map HTTP methods to GraphQL operations:

**Queries** (GET operations):
```yaml
GET /products/{id} → query product(id: ID!): Product
GET /products → query products(page: Int, limit: Int): ProductConnection
```

**Mutations** (POST/PUT/PATCH/DELETE):
```yaml
POST /products → mutation createProduct(input: CreateProductInput!): Product
PUT /products/{id} → mutation updateProduct(id: ID!, input: UpdateProductInput!): Product
DELETE /products/{id} → mutation deleteProduct(id: ID!): DeleteResult
```

### 4. Map Types

Convert OpenAPI types to GraphQL types:

| OpenAPI Type | GraphQL Type |
|-------------|--------------|
| `string(uuid)` | `ID` |
| `string(date-time)` | `DateTime` |
| `string(date)` | `Date` |
| `number`, `integer` | `Int` or `Float` |
| `boolean` | `Boolean` |
| `string` | `String` |
| `enum` | GraphQL enum |
| `array` | GraphQL list `[Type]` |
| `object` | GraphQL object type |

### 5. Extract Authentication

Map `securitySchemes` to GraphQL context:

```yaml
# OpenAPI
securitySchemes:
  bearerAuth:
    type: http
    scheme: bearer
    bearerFormat: JWT

# GraphQL Context
interface Context {
  user?: AuthenticatedUser;
  token?: string;
}
```

Common auth patterns:
- **Bearer Token** → JWT in GraphQL context
- **API Key** → Custom header validation
- **OAuth2** → Token introspection

### 6. Identify Entity Candidates

Find schemas that represent domain entities:
- Have unique identifier field (id, uuid)
- Referenced by other schemas
- Potential for cross-service sharing

Check against entity registry:
- Load `~/.claude/agents/_reference/_shared/graphql/entity-registry.json`
- Determine ownership (Own, Extend, Reference)

### 7. Calculate Coverage

Estimate how much of the GraphQL schema can be derived from the spec:

```
Coverage = (Endpoints with complete schemas / Total endpoints) * 100

High Coverage (85%+):
  - All endpoints documented
  - Request/response schemas defined
  - Authentication specified

Medium Coverage (50-84%):
  - Most endpoints documented
  - Some missing schemas
  - Auth partially defined

Low Coverage (<50%):
  - Sparse documentation
  - Many missing schemas
  - Requires code analysis
```

### 8. Detect Migration Approach

Based on coverage, recommend migration strategy:

**A. Spec-First (85%+ coverage)**
- Generate schema primarily from OpenAPI spec
- Minimal code analysis needed
- Use Apollo Connectors for REST integration

**B. Hybrid (50-84% coverage)**
- Use spec as foundation
- Supplement with code analysis for gaps
- Mix Connectors + custom resolvers

**C. Code-First (<50% coverage)**
- Treat spec as reference only
- Rely on full code analysis
- Custom resolver implementation

## Output

Generate `OPENAPI-ANALYSIS.md` with:

```markdown
# OpenAPI/Swagger Analysis

## Specification Information
- **File**: `openapi.yaml`
- **Version**: OpenAPI 3.0.3
- **Last Modified**: 2026-03-20
- **API Title**: Product Catalog API
- **API Version**: v2.1.0

## API Statistics
- **Endpoints**: 24
  - GET: 15 (→ Queries)
  - POST: 4 (→ Mutations)
  - PUT: 3 (→ Mutations)
  - DELETE: 2 (→ Mutations)
- **Schemas**: 18
- **Security Schemes**: 1 (Bearer Token)

## Endpoint Mapping

### Queries (15)
| REST Endpoint | GraphQL Query | Coverage |
|--------------|---------------|----------|
| `GET /products` | `products(filters: ProductFilters): ProductConnection` | ✅ Full |
| `GET /products/{id}` | `product(id: ID!): Product` | ✅ Full |
| `GET /categories` | `categories: [Category!]!` | ✅ Full |

### Mutations (9)
| REST Endpoint | GraphQL Mutation | Coverage |
|--------------|------------------|----------|
| `POST /products` | `createProduct(input: CreateProductInput!): Product` | ✅ Full |
| `PUT /products/{id}` | `updateProduct(id: ID!, input: UpdateProductInput!): Product` | ✅ Full |
| `DELETE /products/{id}` | `deleteProduct(id: ID!): DeleteResult` | ⚠️ Partial |

## Type Mapping

### Product (ENTITY CANDIDATE)
```graphql
type Product @key(fields: "id") {
  id: ID!              # string(uuid) from spec
  sku: String!         # string
  name: String!        # string
  price: Money!        # Custom scalar (number in spec)
  createdAt: DateTime! # string(date-time)
}
```

**Registry Status**: ⚠️ Owned by catalog-service
**Recommendation**: Coordinate with catalog-service or extend entity

### Category
```graphql
type Category {
  id: ID!
  name: String!
  slug: String!
}
```

## Authentication

**Method**: Bearer Token (JWT)

```typescript
// GraphQL Context
interface Context {
  user?: {
    id: string;
    email: string;
    roles: string[];
  };
  token?: string;
}
```

## Coverage Estimate

**Overall Coverage**: 92% (High)

- ✅ All endpoints documented with schemas
- ✅ Request/response types complete
- ✅ Authentication specified
- ⚠️ Some nested relationships need code analysis

## Recommended Migration Approach

**A. Spec-First with Apollo Connectors**

Rationale:
- High spec coverage (92%) provides complete API surface
- REST endpoints well-documented
- Apollo Connectors can wrap existing REST API
- Minimal resolver code needed

Next Steps:
1. Generate GraphQL schema from OpenAPI spec
2. Create Connectors schema with `@source` and `@connect` directives
3. Map authentication to GraphQL context
4. Add pagination (cursor-based) for list queries
5. Validate entity ownership with catalog-service
```

## Example Usage

```bash
# Auto-detect OpenAPI spec in current directory
/graphql:migration-openapi-detection

# Specify spec file
/graphql:migration-openapi-detection openapi.yaml

# Analyze spec in different repository
/graphql:migration-openapi-detection --repo=/path/to/service
```

## Integration with /seph-migrate-to-graphql

This command maps to **Stage 2** (codebase-analyzer). The full `/seph-migrate-to-graphql` skill:
- Runs Part 0 (timestamp-based spec selection) first
- Conditionally executes this command if `SPEC_PRIORITY="openapi"`
- Continues with remaining migration steps (5-20)

## See Also

- `/graphql:migration-graphql-detection` - Part 1 (GraphQL schema analysis)
- `/graphql:migration-full-code-analysis` - Part 3 (Full code analysis)
- `/seph-migrate-to-graphql` - Complete migration workflow