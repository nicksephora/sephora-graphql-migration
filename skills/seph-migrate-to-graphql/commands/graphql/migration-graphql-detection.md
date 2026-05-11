---
description: Detect and analyze existing GraphQL schema for migration planning (Stage 2)
model: opus
allowed-tools: [Read, Write, Grep, Glob, Bash, AskUserQuestion]
---

## Path Resolution

Set `SKILL_ROOT` to the absolute path of the `seph-migrate-to-graphql` skill directory (grandparent of this command file). You know the absolute path of this file — go up two levels.

```bash
export SKILL_ROOT="<absolute-path-two-levels-up-from-this-command-file>"
```


# Migration GraphQL Detection (Stage 2)

Analyze existing GraphQL schema files to determine migration path and federation readiness.

## Purpose

Execute GraphQL detection from the seph-migrate-to-graphql pipeline (Stage 2): GraphQL Schema Detection.

**When to use:**
- A GraphQL schema already exists in the repository
- Need to assess federation status (standalone, Fed 1.x, Fed 2.x)
- Identify entity candidates and ownership
- Detect schema quality issues before migration

**Workflow determined:** GraphQL-to-GraphQL (4 types: Standalone→Federated, Refactoring, Splitting, Fed1→Fed2)

## Input Requirements

**Required:**
- Path to GraphQL schema file (`.graphql` or `.gql`)
  - Can be provided as argument or detected automatically

**Optional:**
- Repository path (defaults to current working directory)

## Analysis Steps

### 1. Find GraphQL Schema Files

```bash
# Find all GraphQL schema files
find . -type f \( -name "*.graphql" -o -name "*.gql" \) \
  -not -path "*/node_modules/*" \
  -not -path "*/dist/*" \
  -not -path "*/__generated__/*" \
  -not -path "*/build/*"
```

If multiple files found, use the most recently modified schema file or prompt user to select.

### 2. Analyze Federation Status

Detect federation version by checking for:
- **Fed 2.x**: `extend schema @link`
- **Fed 1.x**: `@apollo/federation` imports, `extend type`, `@external`
- **Standalone**: No federation directives

### 3. Count Schema Elements

Extract and count:
- **Types**: Object types, interfaces, unions
- **Queries**: Top-level Query fields
- **Mutations**: Top-level Mutation fields
- **Subscriptions**: Top-level Subscription fields
- **Enums**: Enumeration types
- **Scalars**: Custom scalar definitions
- **Directives**: Custom directive definitions

### 4. Identify Entity Candidates

Find types with:
- ID field (or similar identifier field)
- Potential for cross-service references
- Business domain significance

Example entity candidate:
```graphql
type Product {
  id: ID!        # ← Entity candidate
  sku: String!
  name: String!
}
```

### 5. Check Entity Ownership

For each entity candidate:
- Load entity registry from `~/.claude/agents/_reference/_shared/graphql/entity-registry.json`
- Check if entity already owned by another subgraph
- Determine if this service should:
  - **Own** (add `@key`)
  - **Extend** (add fields to existing entity)
  - **Reference** (stub type only)

### 6. Detect Schema Issues

Check for common problems:
- Missing descriptions on types/fields
- Incorrect naming conventions (PascalCase types, camelCase fields)
- Non-standard scalars (should use platform scalars)
- Non-standard enums (should use platform enums)
- Missing nullability (`!`) on required fields
- Duplicate types/enums from platform standards

### 7. Determine Migration Workflow

Based on analysis, determine which GraphQL-to-GraphQL workflow applies:

**A. Standalone → Federated**
- No federation directives found
- Add federation support (Fed 2.x)
- Add entity `@key` directives
- Add `@contact` directive

**B. Federation Refactoring**
- Already federated (Fed 1.x or 2.x)
- Improve schema design
- Fix naming/nullability issues
- Update to use platform standards

**C. Service Splitting**
- Large monolithic schema
- Split into multiple subgraphs
- Coordinate entity ownership

**D. Fed 1 → Fed 2 Upgrade**
- Currently Fed 1.x
- Remove `@external` (Fed 2 auto-infers)
- Replace `extend type` with `type`
- Add `extend schema @link`

## Output

Generate `GRAPHQL-SCHEMA-ANALYSIS.md` with:

```markdown
# GraphQL Schema Analysis

## Schema Information
- **File**: `src/schema.graphql`
- **Federation Status**: Fed 1.x
- **Last Modified**: 2026-03-15
- **Lines**: 450

## Schema Statistics
- Types: 45
- Queries: 12
- Mutations: 8
- Enums: 6
- Custom Scalars: 3

## Entity Candidates

### Product (OWNED)
- **Key Field**: `id: ID!`
- **Registry Status**: ✅ Owned by this service
- **Recommendation**: Add `@key(fields: "id")` directive

### User (REFERENCED)
- **Key Field**: `id: ID!`
- **Registry Status**: ⚠️ Owned by user-service
- **Recommendation**: Keep as stub type (reference only)

### Category (EXTENDS)
- **Key Field**: `id: ID!`
- **Registry Status**: ⚠️ Owned by catalog-service
- **Recommendation**: Extend with service-specific fields

## Schema Issues

### P1: Missing Descriptions (32 types)
Types without descriptions:
- `Product`
- `ProductVariant`
- `Category`

### P2: Non-Standard Scalars (2)
- `Date` → Use platform `DateTime` scalar
- `Money` → Use platform `Money` scalar

### P3: Non-Standard Enums (1)
- `OrderStatus` → Use platform `StandardOrderStatus` enum

## Recommended Migration Workflow

**D. Fed 1 → Fed 2 Upgrade**

Rationale:
- Schema already uses Fed 1.x (`@external`, `extend type`)
- Minimal changes needed for Fed 2 migration
- Improve schema quality with platform standards

Next Steps:
1. Remove `@external` directives (Fed 2 auto-infers)
2. Replace `extend type` with `type`
3. Add `extend schema @link` for Fed 2
4. Update to platform scalars/enums
5. Add descriptions to all types/fields

## Coverage Estimate
**85%+ migration coverage** - Schema provides complete API surface area
```

## Example Usage

```bash
# Auto-detect schema in current directory
/graphql:migration-graphql-detection

# Specify schema file
/graphql:migration-graphql-detection src/schema.graphql

# Analyze schema in different repository
/graphql:migration-graphql-detection --repo=/path/to/service
```

## Integration with /seph-migrate-to-graphql

This command maps to **Stage 2** (codebase-analyzer). The full `/seph-migrate-to-graphql` skill:
- Runs Part 0 (timestamp-based spec selection) first
- Conditionally executes this command if `SPEC_PRIORITY="graphql"`
- Continues with remaining migration steps (5-20)

## See Also

- `/graphql:migration-openapi-detection` - Part 2 (OpenAPI/Swagger analysis)
- `/graphql:migration-full-code-analysis` - Part 3 (Full code analysis)
- `/seph-migrate-to-graphql` - Complete migration workflow