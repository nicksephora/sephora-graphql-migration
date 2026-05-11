---
description: Generate federation integration tests for GraphQL subgraph with cross-service query validation (Stage 6)
model: opus
allowed-tools: [Read, Write, Grep, Glob, Bash, AskUserQuestion]
---

## Path Resolution

Set `SKILL_ROOT` to the absolute path of the `seph-migrate-to-graphql` skill directory (grandparent of this command file). You know the absolute path of this file — go up two levels.

```bash
export SKILL_ROOT="<absolute-path-two-levels-up-from-this-command-file>"
```


# Federation Integration Testing Generation (Stage 6)

Automated generation of comprehensive federation integration tests for GraphQL subgraphs, including entity resolution, cross-service queries, and DataLoader batching tests using supergraph schema for validation.

## Purpose

Execute federation test generation from the seph-migrate-to-graphql pipeline (Stage 6): Federation Integration Testing.

**When to use:**
- Generate federation integration tests for a GraphQL subgraph
- Validate entity resolution across subgraphs
- Test cross-service queries using supergraph schema
- Verify DataLoader batching for N+1 prevention
- Test federation composition
- Validate field extensions in Federation 2.x

**Standalone usage:**
```bash
# Generate tests for a GraphQL repo
/graphql:generate-federation-tests path/to/schema.graphql

# With output directory
/graphql:generate-federation-tests schema.graphql --output tests/
```

**From skill:** Called automatically by `/seph-migrate-to-graphql` at Stage 6

## Input Requirements

**Required:**
- Path to GraphQL schema file (`.graphql` or `.gql`)
  - Provided as argument: `/graphql:generate-federation-tests schema.graphql`
  - Or detected in current directory
- Supergraph schema from context (`$SKILL_ROOT/.cache/supergraph-schema.graphql`)

**Optional:**
- Output directory for test files (defaults to `__tests__/federation/`)
- Framework override (auto-detected from package.json/pom.xml/requirements.txt/Cargo.toml)
- Entity registry path (defaults to `~/.claude/agents/_reference/_shared/graphql/entity-registry.json`)

## Test Categories

### 1. Entity Resolution Tests

**Purpose:** Verify owned entities resolve correctly via `_entities` query

**Test coverage:**
- Each owned entity (where service is owner in registry)
- Valid entity resolution with correct fields
- Entity resolution with missing/invalid representation
- Batch entity resolution (multiple entities at once)
- Composite key entity resolution (multi-field @key)

**Example test (TypeScript/Jest):**
```typescript
describe('Entity Resolution', () => {
  it('should resolve Product entity by productId', async () => {
    const query = `
      query GetEntities($representations: [_Any!]!) {
        _entities(representations: $representations) {
          ... on Product {
            productId
            name
            price
          }
        }
      }
    `;

    const representations = [
      { __typename: 'Product', productId: 'P123' }
    ];

    const result = await executeOperation({
      query,
      variables: { representations }
    });

    expect(result.errors).toBeUndefined();
    expect(result.data?._entities[0]).toMatchObject({
      productId: 'P123',
      name: expect.any(String),
      price: expect.any(Number)
    });
  });

  it('should handle batch entity resolution', async () => {
    const representations = [
      { __typename: 'Product', productId: 'P123' },
      { __typename: 'Product', productId: 'P456' },
      { __typename: 'Product', productId: 'P789' }
    ];

    const result = await executeOperation({
      query: entitiesQuery,
      variables: { representations }
    });

    expect(result.errors).toBeUndefined();
    expect(result.data?._entities).toHaveLength(3);
  });
});
```

### 2. Entity Reference Tests

**Purpose:** Verify entity references to other subgraphs resolve correctly

**Test coverage:**
- Each referenced entity (stub types)
- Entity references return correct __typename and key fields
- No local data resolution for referenced entities
- Valid ID format validation

**Example test (Java/JUnit5):**
```java
@Test
void shouldReferenceStoreEntity() {
    String query = """
        query GetProductWithStore {
          product(productId: "P123") {
            productId
            name
            store {
              __typename
              storeId
            }
          }
        }
        """;

    GraphQLQueryRequest request = new GraphQLQueryRequest(query);
    ExecutionResult result = dgsQueryExecutor.execute(request);

    assertThat(result.getErrors()).isEmpty();
    Map<String, Object> store = (Map) result.getData("product.store");
    assertThat(store.get("__typename")).isEqualTo("MDMLocation");
    assertThat(store.get("storeId")).isNotNull();
}
```

### 3. DataLoader Batching Tests

**Purpose:** Verify N+1 query prevention with DataLoader batching

**Test coverage:**
- Batch loading for list queries
- Single database/API call for multiple items
- Caching within single request
- Proper DataLoader key extraction

**Example test (Python/pytest):**
```python
def test_dataloader_batching(mock_product_api):
    """Verify DataLoader batches product lookups"""
    query = """
      query GetStoreProducts {
        store(storeId: "S123") {
          products {
            productId
            name
          }
        }
      }
    """

    # Mock should be called once for batch
    mock_product_api.get_products_batch = Mock(
        return_value=[
            {"productId": "P1", "name": "Product 1"},
            {"productId": "P2", "name": "Product 2"},
            {"productId": "P3", "name": "Product 3"}
        ]
    )

    result = schema.execute_sync(query)

    # Verify single batch call instead of N+1
    assert mock_product_api.get_products_batch.call_count == 1
    assert len(result.data["store"]["products"]) == 3
```

### 4. Cross-Subgraph Query Tests

**Purpose:** Test queries spanning multiple subgraphs using supergraph schema

**Test coverage:**
- Extract sample cross-service queries from supergraph
- Queries that traverse entity boundaries
- Field extensions from other subgraphs
- Multi-hop entity references
- Federation composition validation

**Implementation:**
```bash
# Load supergraph schema
SUPERGRAPH_SCHEMA="$SKILL_ROOT/.cache/supergraph-schema.graphql"

# Extract entities this subgraph owns or extends
grep "@key" schema.graphql | grep -oP 'type \K\w+' > owned_entities.txt

# For each owned entity, find cross-service queries in supergraph
while read -r entity; do
  # Find queries in supergraph that use this entity
  grep -A 10 "type Query" "$SUPERGRAPH_SCHEMA" | \
    grep "$entity" | \
    grep -oP '\w+(?=\(.*\): .*'"$entity"')'
done < owned_entities.txt
```

**Example cross-service test (TypeScript):**
```typescript
describe('Cross-Subgraph Queries', () => {
  it('should query Product with extended inventory fields', async () => {
    // This query spans:
    // - Product service (name, price)
    // - Inventory service (availability, quantity)
    const query = `
      query GetProductWithInventory($productId: ID!) {
        product(productId: $productId) {
          productId
          name
          price
          # Extended from inventory-service
          availability {
            inStock
            quantity
            nextDeliveryDate
          }
        }
      }
    `;

    const result = await executeOperation({
      query,
      variables: { productId: 'P123' }
    });

    expect(result.errors).toBeUndefined();
    expect(result.data?.product).toMatchObject({
      productId: 'P123',
      name: expect.any(String),
      price: expect.any(Number),
      availability: {
        inStock: expect.any(Boolean),
        quantity: expect.any(Number)
      }
    });
  });
});
```

### 5. Federation Composition Tests

**Purpose:** Validate schema composes correctly with supergraph

**Test coverage:**
- Schema validates with `rover subgraph check`
- No composition errors or conflicts
- Entity key compatibility
- Shared field compatibility (@shareable validation)

**Example test (Bash/Shell):**
```bash
#!/bin/bash
# tests/federation/composition.test.sh

set -e

echo "Testing Federation Composition..."

# Create temp composition directory
TEMP_DIR=$(mktemp -d)
cd "$TEMP_DIR"

# Copy generated schema
cp ../schema.graphql ./test-service.graphql

# Run composition validation with rover
rover subgraph check my-graph@main \
  --name test-service \
  --schema test-service.graphql

# Check exit code
if [ $? -eq 0 ]; then
  echo "✅ Composition validation passed"
else
  echo "❌ Composition validation failed"
  exit 1
fi

# Cleanup
cd ..
rm -rf "$TEMP_DIR"
```

### 6. Field Extension Tests (Federation 2.x)

**Purpose:** Verify fields extended from other subgraphs resolve correctly

**Test coverage:**
- Each field extension point
- Extended fields resolve with correct type
- Extended fields return data from owning subgraph
- No local implementation of extended fields

**Example test (Rust):**
```rust
#[tokio::test]
async fn test_extended_fields_resolve() {
    let schema = build_schema().finish().unwrap();

    let query = r#"
        query {
            product(productId: "P123") {
                productId
                name
                # Extended from review-service
                averageRating
                reviewCount
            }
        }
    "#;

    let result = schema.execute(query).await;

    assert!(result.errors.is_empty());
    let product = result.data.into_json().unwrap();

    assert_eq!(product["product"]["productId"], "P123");
    assert!(product["product"]["averageRating"].is_number());
    assert!(product["product"]["reviewCount"].is_number());
}
```

## Test File Generation

### Auto-Detect Framework

**Detection logic:**
```bash
# TypeScript/Jest
if [ -f "package.json" ] && grep -q "jest" package.json; then
  FRAMEWORK="typescript-jest"
  TEST_DIR="__tests__/federation"
  TEST_EXT=".test.ts"
fi

# Java/JUnit5
if [ -f "pom.xml" ] || [ -f "build.gradle" ]; then
  FRAMEWORK="java-junit5"
  TEST_DIR="src/test/java/com/sephora/graphql/federation"
  TEST_EXT="Test.java"
fi

# Python/pytest
if [ -f "requirements.txt" ] || [ -f "pyproject.toml" ]; then
  FRAMEWORK="python-pytest"
  TEST_DIR="tests/federation"
  TEST_EXT="_test.py"
fi

# Rust/cargo test
if [ -f "Cargo.toml" ]; then
  FRAMEWORK="rust-cargo"
  TEST_DIR="tests/federation"
  TEST_EXT=".rs"
fi
```

### Generate Test Files

**File structure:**
```
__tests__/federation/
├── entity-resolution.test.ts      # Entity _entities query tests
├── entity-references.test.ts      # Reference stub tests
├── dataloader-batching.test.ts    # N+1 prevention tests
├── cross-service-queries.test.ts  # Multi-subgraph query tests
├── field-extensions.test.ts       # Extended field tests
├── fixtures/
│   ├── mock-entities.ts           # Test entity data
│   ├── mock-representations.ts    # _entities representations
│   └── supergraph-queries.ts      # Sample cross-service queries
└── utils/
    ├── test-server.ts              # Test GraphQL server setup
    └── mock-context.ts             # Mock context with DataLoaders
```

## Extract Cross-Service Queries from Supergraph

**Algorithm:**

1. **Load supergraph schema** from `$SKILL_ROOT/.cache/supergraph-schema.graphql`
2. **Identify entities** this subgraph owns or extends
3. **Extract queries** from supergraph Query type that return owned entities
4. **Extract mutations** from supergraph Mutation type that use owned entities
5. **Identify field extensions** where other subgraphs add fields to owned entities
6. **Generate test queries** that exercise these cross-service patterns

**Example extraction:**
```bash
# Load entity registry
ENTITY_REGISTRY="~/.claude/agents/_reference/_shared/graphql/entity-registry.json"

# Get owned entities
OWNED_ENTITIES=$(jq -r '.entities[] | select(.owner == "product-service") | .name' "$ENTITY_REGISTRY")

# For each owned entity, find queries in supergraph
for entity in $OWNED_ENTITIES; do
  echo "Finding queries for $entity..."

  # Extract query fields that return this entity
  grep -A 5 "type Query" $SKILL_ROOT/.cache/supergraph-schema.graphql | \
    grep "$entity" | \
    grep -oP '\w+(?=\(.*\): .*'"$entity"')' > queries_for_${entity}.txt

  # Extract fields extended on this entity by other subgraphs
  grep -A 20 "type $entity" $SKILL_ROOT/.cache/supergraph-schema.graphql | \
    grep "@external" | \
    grep -oP '\w+(?=:)' > extended_fields_${entity}.txt
done
```

## Output

### FEDERATION-TESTS-REPORT.md

Generate test suite documentation:

```markdown
# Federation Integration Test Suite

**Generated**: 2026-03-31 15:00:00 UTC
**Schema**: schema.graphql
**Framework**: TypeScript + Jest
**Supergraph Version**: 2.9.0

---

## Test Coverage Summary

- **Total Tests**: 42
- **Entity Resolution Tests**: 8 (6 entities)
- **Entity Reference Tests**: 5 (3 referenced entities)
- **DataLoader Tests**: 12 (4 DataLoaders)
- **Cross-Service Queries**: 10 (from supergraph)
- **Field Extension Tests**: 6 (fields from other subgraphs)
- **Composition Tests**: 1 (rover validation)

**Estimated Runtime**: ~2.5 seconds

---

## Owned Entities (6)

From entity registry:

1. **Product** - @key(fields: "productId")
2. **ProductVariant** - @key(fields: "variantId")
3. **ProductImage** - @key(fields: "imageId")
4. **ProductCategory** - @key(fields: "categoryId")
5. **Brand** - @key(fields: "brandId")
6. **ProductReview** - @key(fields: "reviewId")

---

## Referenced Entities (3)

Stub types referencing other subgraphs:

1. **MDMLocation** - Owner: location-service
2. **User** - Owner: user-service
3. **Order** - Owner: order-service

---

## Cross-Service Query Examples

Extracted from supergraph schema:

### 1. Product with Store Availability
```graphql
query GetProductWithStoreAvailability($productId: ID!, $storeId: ID!) {
  product(productId: $productId) {
    productId
    name
    price
    # Extended from inventory-service
    storeAvailability(storeId: $storeId) {
      inStock
      quantity
      nextDeliveryDate
    }
  }
}
```

**Services involved:**
- product-service (owner: Product)
- inventory-service (extends: Product.storeAvailability)

### 2. Product Reviews with User Details
```graphql
query GetProductReviews($productId: ID!) {
  product(productId: $productId) {
    productId
    name
    reviews {
      reviewId
      rating
      comment
      # References user-service
      author {
        userId
        displayName
      }
    }
  }
}
```

**Services involved:**
- product-service (owner: Product, ProductReview)
- user-service (owner: User)

---

## Generated Test Files

### 1. entity-resolution.test.ts
- ✅ Test Product entity resolution
- ✅ Test ProductVariant entity resolution
- ✅ Test batch entity resolution (10 entities)
- ✅ Test composite key resolution (ProductVariant)
- ✅ Test invalid representation error handling

### 2. entity-references.test.ts
- ✅ Test MDMLocation reference returns stub
- ✅ Test User reference returns stub
- ✅ Test Order reference returns stub
- ✅ Test reference __typename correctness
- ✅ Test reference key field validation

### 3. dataloader-batching.test.ts
- ✅ Test product batch loading (ProductDataLoader)
- ✅ Test variant batch loading (VariantDataLoader)
- ✅ Test review batch loading (ReviewDataLoader)
- ✅ Test brand batch loading (BrandDataLoader)
- ✅ Verify single API call per batch
- ✅ Verify DataLoader caching within request

### 4. cross-service-queries.test.ts
- ✅ Test product with store availability query
- ✅ Test product reviews with user details query
- ✅ Test product with order history query
- ✅ Test multi-hop entity reference (Product → Review → User)
- ✅ Test field extension from inventory-service
- ✅ Test field extension from review-service

### 5. field-extensions.test.ts
- ✅ Test storeAvailability extended field
- ✅ Test averageRating extended field
- ✅ Test reviewCount extended field
- ✅ Test no local implementation (stub returns only __typename + key)

### 6. composition.test.sh
- ✅ Test rover subgraph check passes
- ✅ Test no composition errors
- ✅ Test schema uploads successfully

---

## Running Tests

```bash
# Run all federation tests
npm test -- __tests__/federation

# Run specific test suite
npm test -- entity-resolution.test.ts

# Run with coverage
npm test -- --coverage __tests__/federation

# Run composition validation
./tests/federation/composition.test.sh
```

---

## DataLoader Implementations

Generated DataLoaders for N+1 prevention:

### ProductDataLoader
```typescript
export const productLoader = new DataLoader<string, Product>(
  async (productIds) => {
    const products = await productAPI.getProductsBatch(productIds);
    return productIds.map(id => products.find(p => p.productId === id));
  }
);
```

**Tested in:** dataloader-batching.test.ts (Lines 10-45)

### VariantDataLoader
```typescript
export const variantLoader = new DataLoader<string, ProductVariant>(
  async (variantIds) => {
    const variants = await variantAPI.getVariantsBatch(variantIds);
    return variantIds.map(id => variants.find(v => v.variantId === id));
  }
);
```

**Tested in:** dataloader-batching.test.ts (Lines 47-82)

---

## Supergraph Integration Points

**Entities owned by this service:**
- Product (extended by: inventory-service, review-service)
- ProductVariant (extended by: inventory-service)
- ProductReview (no extensions)
- ProductCategory (no extensions)
- Brand (no extensions)
- ProductImage (no extensions)

**Entities referenced by this service:**
- MDMLocation (from location-service)
- User (from user-service)
- Order (from order-service)

**Field extensions to validate:**
- Product.storeAvailability (from inventory-service)
- Product.averageRating (from review-service)
- Product.reviewCount (from review-service)
- ProductVariant.inventoryLevel (from inventory-service)

---

## Next Steps

1. ✅ Review generated test files
2. 📋 Run test suite: `npm test -- __tests__/federation`
3. 📋 Verify composition: `./tests/federation/composition.test.sh`
4. 📋 Add tests to CI/CD pipeline
5. 📋 Set coverage threshold: 90% for federation tests
6. ✅ Update DataLoader implementations if needed
```

## Example Usage

**Standalone test generation:**
```bash
# Generate federation tests for a schema
/graphql:generate-federation-tests schema.graphql

# Output: __tests__/federation/*.test.ts
# Output: FEDERATION-TESTS-REPORT.md
```

**With custom output directory:**
```bash
/graphql:generate-federation-tests schema.graphql --output src/test/federation/
```

**From seph-migrate-to-graphql skill:**
```bash
# Automatically invoked at Stage 6
/seph-migrate-to-graphql sephora/product-service
# Stage 6 calls: /graphql:generate-federation-tests schema.graphql
```

## Integration with Workflow

This command maps to **Stage 6** in the seph-migrate-to-graphql pipeline:

1. Steps 1-10: Schema generation, validation, implementation
2. **Stage 6: Federation integration testing** ← THIS COMMAND
3. Steps 12-21: Composition validation, deployment, monitoring

**Outputs consumed by:**
- Stage 4: Composition validation (uses generated composition tests)
- Stage 7: Migration roadmap (includes test execution in timeline)
- Stage 6: Auto-generated executable tests (integrates with main test suite)

## Error Handling

**If schema file not found:**
```
❌ Schema file not found: schema.graphql
Searching for GraphQL schemas in current directory...

Found:
- src/schema/schema.graphql
- graphql/types/schema.gql

Which schema file should I use for test generation?
```

**If supergraph schema not found:**
```
❌ Supergraph schema not found at: $SKILL_ROOT/.cache/supergraph-schema.graphql

Run /graphql:sync-graph-context to download latest supergraph schema.

Proceeding with basic entity tests only (no cross-service queries).
```

**If entity registry not found:**
```
⚠️  Entity registry not found: ~/.claude/agents/_reference/_shared/graphql/entity-registry.json

Cannot determine entity ownership.
Generating tests for all entities in schema (may include referenced entities).

Recommendation: Run /graphql:sync-graph-context to load entity registry.
```

**If framework not detected:**
```
⚠️  Could not auto-detect test framework.

Found project files:
- No package.json (TypeScript)
- No pom.xml or build.gradle (Java)
- No requirements.txt or pyproject.toml (Python)
- No Cargo.toml (Rust)

Which framework should I use?
1. TypeScript + Jest
2. Java + JUnit5
3. Python + pytest
4. Rust + cargo test
```

## Best Practices

1. **Always load supergraph schema:**
   - Provides real cross-service query examples
   - Validates entity references
   - Tests actual federation patterns

2. **Test entity ownership boundaries:**
   - Reference resolvers ONLY for owned entities
   - Stub types for referenced entities
   - No local data for extended fields

3. **Verify DataLoader usage:**
   - Batch loading for all list queries
   - Single API/DB call per request
   - Proper caching within request context

4. **Cross-service query validation:**
   - Extract from supergraph, not invented
   - Test real federation composition patterns
   - Validate field extensions resolve correctly

5. **Include composition tests:**
   - Validate with `rover subgraph check`
   - Test schema uploads successfully
   - Catch composition errors early

6. **Run tests in CI/CD:**
   - Federation tests as part of PR checks
   - Composition validation before deployment
   - Coverage threshold: 90%+ for entity resolvers