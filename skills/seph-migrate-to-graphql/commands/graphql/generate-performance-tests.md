---
description: Generate comprehensive performance testing scenarios for GraphQL API (Stage 6)
model: opus
allowed-tools: [Read, Write, Grep, Glob, Bash, AskUserQuestion]
---

## Path Resolution

Set `SKILL_ROOT` to the absolute path of the `seph-migrate-to-graphql` skill directory (grandparent of this command file). You know the absolute path of this file — go up two levels.

```bash
export SKILL_ROOT="<absolute-path-two-levels-up-from-this-command-file>"
```


# Performance Testing Scenarios Generation (Stage 6)

Generate comprehensive load testing scenarios using k6 and Artillery to validate GraphQL API performance before production launch.

## Purpose

Execute performance test generation from the seph-migrate-to-graphql pipeline (Stage 6): Performance Testing Scenarios Generation.

**When to use:**
- Generate performance test suites for GraphQL API
- Establish SLO baselines before production
- Validate DataLoader batching effectiveness
- Test query complexity limits
- Verify cache effectiveness

**Standalone usage:**
```bash
# Generate performance tests for a GraphQL schema
/graphql:generate-performance-tests schema.graphql

# With service name
/graphql:generate-performance-tests schema.graphql --service-name product-service
```

**From skill:** Called automatically by `/seph-migrate-to-graphql` at Stage 6

## Input Requirements

**Required:**
- Path to GraphQL schema file (`.graphql` or `.gql`)
  - Provided as argument: `/graphql:generate-performance-tests schema.graphql`
  - Or detected in current directory

**Optional:**
- Service name (for test customization)
- Output directory (defaults to `PERFORMANCE-TESTING/`)
- Target URL (defaults to `http://localhost:4000/graphql`)

## Test Categories

### 1. Load Testing (k6 + Artillery)

**Purpose:** Validate API can handle expected production load

**Test types:**
- **Smoke test:** 1-5 VUs, 30 seconds (sanity check)
- **Load test:** 10-50 VUs, 5 minutes (normal traffic)
- **Stress test:** 50-200 VUs, 10 minutes (peak traffic)
- **Spike test:** 0→200→0 VUs, 5 minutes (traffic spikes)
- **Soak test:** 50 VUs, 1 hour (memory leaks, stability)

**SLO Targets:**
- P95 latency: < 200ms
- P99 latency: < 500ms
- Error rate: < 1%
- Throughput: > 100 req/s

### 2. Query Complexity Tests

**Purpose:** Verify query complexity limits prevent abuse

**Test scenarios:**
- Simple queries (complexity < 100)
- Moderate queries (complexity 100-500)
- Complex queries (complexity 500-1000)
- Nested queries (5+ levels deep)
- List queries with pagination
- Queries exceeding complexity limit (expect rejection)

**Validation:**
- Queries under limit execute successfully
- Queries over limit rejected with clear error
- Complexity calculation matches expected
- No performance degradation at limit boundary

### 3. DataLoader Batching Verification

**Purpose:** Validate N+1 query prevention with DataLoader

**Test approach:**
- Query list with nested relations
- Monitor database/API calls
- Verify batching occurs (1 call per type, not N calls)
- Measure performance improvement (batched vs unbatched)

**Example test:**
```graphql
query GetProductsWithInventory {
  products(limit: 100) {
    productId
    name
    # Each product has inventory - should batch
    inventory {
      quantity
      location {
        storeId
        name
      }
    }
  }
}
```

**Expected behavior:**
- 1 query for products
- 1 batched query for inventory (not 100 queries)
- 1 batched query for locations (not 100 queries)
- Total: 3 queries for 100 products

### 4. Cache Effectiveness Tests

**Purpose:** Validate caching reduces load and improves performance

**Cache layers tested:**
- **Client-side cache** (Apollo Client InMemoryCache)
- **CDN cache** (Fastly, CloudFront)
- **Application cache** (Redis, in-memory)
- **Database query cache**

**Test scenarios:**
- **Cold cache:** First request (cache miss)
- **Warm cache:** Subsequent requests (cache hit)
- **Cache invalidation:** Mutation triggers cache clear
- **Partial cache:** Some data cached, some fresh

**Metrics:**
- Cache hit rate (target: > 80%)
- Cache miss latency vs hit latency (10x difference expected)
- Cache invalidation time (< 100ms)
- Memory usage of cache layer

### 5. Performance Benchmarks

**Purpose:** Establish baseline performance metrics

**Benchmarks:**
- **Simple query:** Single entity by ID
- **List query:** Paginated list (10, 50, 100 items)
- **Nested query:** Entity with 3 levels of relations
- **Complex query:** Multi-entity with filtering/sorting
- **Mutation:** Create/update/delete operations
- **Batch mutation:** Multiple creates in single request

**Metrics tracked:**
- Request latency (P50, P90, P95, P99)
- Throughput (requests per second)
- Error rate (%)
- CPU usage (%)
- Memory usage (MB)
- Database connections
- Network I/O

## Generated Files

### k6 Load Test (`k6/load-test.js`)

**Features:**
- Multi-stage load progression
- Custom metrics (error rate, query/mutation duration)
- Realistic user behavior (70% reads, 30% writes)
- SLO threshold validation
- Schema-specific queries (auto-generated)

**Usage:**
```bash
# Smoke test
k6 run --vus 1 --duration 30s k6/load-test.js

# Load test
k6 run --vus 50 --duration 5m k6/load-test.js

# Stress test
k6 run --vus 200 --duration 10m k6/load-test.js

# With custom endpoint
GRAPHQL_URL=https://api.example.com/graphql k6 run k6/load-test.js
```

### Artillery Load Test (`artillery/load-test.yml`)

**Features:**
- Phase-based load progression
- Scenario weighting (read vs write)
- Built-in SLO assertions
- Think time simulation
- Schema-specific scenarios

**Usage:**
```bash
# Basic load test
artillery run artillery/load-test.yml

# Custom target
artillery run --target https://api.example.com artillery/load-test.yml

# Generate HTML report
artillery run --output report.json artillery/load-test.yml
artillery report report.json
```

### Query Complexity Test (`scripts/query-complexity-test.js`)

**Features:**
- Calculate query complexity
- Test queries at various complexity levels
- Validate complexity limit enforcement
- Performance correlation with complexity

**Example:**
```javascript
const { calculateComplexity, testQuery } = require('./query-complexity-test');

// Test simple query
const simpleQuery = `
  query GetProduct($id: ID!) {
    product(id: $id) {
      productId
      name
      price
    }
  }
`;

const complexity = calculateComplexity(simpleQuery);
console.log(`Complexity: ${complexity}`); // Expected: ~10

// Test complex query
const complexQuery = `
  query GetProductsWithEverything {
    products(limit: 100) {
      productId
      name
      variants {
        variantId
        inventory {
          quantity
          locations {
            storeId
            name
          }
        }
      }
      reviews {
        reviewId
        author {
          userId
          name
        }
      }
    }
  }
`;

const complexComplexity = calculateComplexity(complexQuery);
console.log(`Complexity: ${complexComplexity}`); // Expected: ~5000
```

### DataLoader Batching Test (`scripts/dataloader-batching-test.js`)

**Features:**
- Execute query with nested relations
- Monitor database/API call count
- Verify batching behavior
- Compare batched vs unbatched performance

**Test output:**
```
Testing DataLoader batching for Products → Inventory...

Without DataLoader:
- Product queries: 1
- Inventory queries: 100 (N+1 problem!)
- Location queries: 100
- Total: 201 queries
- Duration: 2,450ms

With DataLoader:
- Product queries: 1
- Inventory queries: 1 (batched!)
- Location queries: 1 (batched!)
- Total: 3 queries
- Duration: 145ms

✅ PASS: DataLoader prevents N+1 (67x fewer queries, 17x faster)
```

### Cache Effectiveness Test (`scripts/cache-effectiveness-test.js`)

**Features:**
- Test all cache layers
- Measure hit/miss ratios
- Validate cache invalidation
- Performance comparison

**Test scenarios:**
```javascript
// Scenario 1: Cold cache (first request)
const coldStart = await executeQuery(productQuery);
console.log(`Cold cache: ${coldStart.duration}ms`);

// Scenario 2: Warm cache (repeated request)
const warmStart = await executeQuery(productQuery);
console.log(`Warm cache: ${warmStart.duration}ms`);

// Scenario 3: Cache invalidation
await executeMutation(updateProductMutation);
const afterInvalidation = await executeQuery(productQuery);
console.log(`After invalidation: ${afterInvalidation.duration}ms`);

// Results
console.log(`
Cache Effectiveness Report:
- Cache hit ratio: ${(warmRequests / totalRequests * 100).toFixed(1)}%
- Speed improvement: ${(coldStart.duration / warmStart.duration).toFixed(1)}x faster
- Cache invalidation time: ${invalidationTime}ms
`);
```

### Performance Benchmarks (`scripts/performance-benchmarks.js`)

**Benchmark suite:**
```javascript
const benchmarks = [
  {
    name: 'Simple Query (single entity)',
    query: getProductQuery,
    target: { p95: 50, p99: 100 }
  },
  {
    name: 'List Query (10 items)',
    query: listProductsQuery(10),
    target: { p95: 100, p99: 200 }
  },
  {
    name: 'List Query (100 items)',
    query: listProductsQuery(100),
    target: { p95: 200, p99: 500 }
  },
  {
    name: 'Nested Query (3 levels)',
    query: nestedProductQuery,
    target: { p95: 300, p99: 600 }
  },
  {
    name: 'Complex Query (multi-entity)',
    query: complexQuery,
    target: { p95: 500, p99: 1000 }
  },
  {
    name: 'Mutation (create)',
    query: createProductMutation,
    target: { p95: 200, p99: 400 }
  }
];

// Run benchmarks
const results = await runBenchmarks(benchmarks, {
  iterations: 1000,
  warmup: 100
});

// Generate report
generateBenchmarkReport(results);
```

### Performance Test Report (`PERFORMANCE-TEST-REPORT.md`)

**Report sections:**

```markdown
# GraphQL Performance Test Report

**Service:** {{SERVICE_NAME}}
**Schema:** schema.graphql
**Test Date:** {{DATE}}
**Environment:** {{ENV}}

---

## Executive Summary

**Overall Grade:** {{GRADE}} (A-F)

**SLO Compliance:**
- ✅ P95 latency: {{P95}}ms (target: < 200ms)
- ✅ P99 latency: {{P99}}ms (target: < 500ms)
- ✅ Error rate: {{ERROR_RATE}}% (target: < 1%)
- ✅ Throughput: {{RPS}} req/s (target: > 100 req/s)

**Key Findings:**
- Load test passed at {{MAX_VUS}} concurrent users
- DataLoader prevents N+1 queries ({{IMPROVEMENT}}x improvement)
- Cache hit rate: {{CACHE_HIT_RATE}}% (target: > 80%)
- Query complexity limit enforced at {{COMPLEXITY_LIMIT}}

---

## 1. Load Testing Results

### k6 Load Test

**Configuration:**
- Stages: Ramp 1m → Load 3m → Spike 2m → Cool 1m
- Peak VUs: 100
- Duration: 9 minutes
- Total requests: 54,321

**Results:**
| Metric | Value | Target | Status |
|--------|-------|--------|--------|
| P95 latency | 145ms | < 200ms | ✅ PASS |
| P99 latency | 387ms | < 500ms | ✅ PASS |
| Error rate | 0.3% | < 1% | ✅ PASS |
| Throughput | 127 req/s | > 100 req/s | ✅ PASS |

**Breakdown by operation:**
- Queries: 38,025 requests (P95: 132ms, P99: 345ms)
- Mutations: 16,296 requests (P95: 178ms, P99: 456ms)

### Artillery Load Test

**Configuration:**
- Phases: Warmup 1m → Load 3m → Spike 2m → Cool 1m
- Peak arrival rate: 100 req/s
- Duration: 7 minutes

**Results:**
- Requests: 42,000
- P95: 156ms
- P99: 412ms
- Error rate: 0.4%
- Status: ✅ PASS

---

## 2. Query Complexity Results

**Complexity limit:** 1000

| Query Type | Complexity | Latency (ms) | Status |
|------------|-----------|--------------|--------|
| Simple (single entity) | 12 | 45 | ✅ |
| Moderate (list + fields) | 234 | 98 | ✅ |
| Complex (nested 3 levels) | 567 | 187 | ✅ |
| Very Complex (nested 5 levels) | 1,234 | Rejected | ✅ |

**Key Findings:**
- Queries under limit executed successfully
- Queries over limit rejected with `GRAPHQL_COMPLEXITY_EXCEEDED` error
- Complexity strongly correlates with latency (R² = 0.92)
- Recommendation: Set limit at 1000 for production

---

## 3. DataLoader Batching Results

**Test:** Products query with nested inventory and locations

**Without DataLoader:**
- Database queries: 201 (1 product + 100 inventory + 100 locations)
- Duration: 2,450ms
- N+1 problem: ❌ DETECTED

**With DataLoader:**
- Database queries: 3 (1 product + 1 batched inventory + 1 batched locations)
- Duration: 145ms
- Improvement: 67x fewer queries, 17x faster

**Status:** ✅ PASS - DataLoader prevents N+1 queries

---

## 4. Cache Effectiveness Results

**Cache layers tested:**
- ✅ Apollo Client InMemoryCache (client-side)
- ✅ Redis (application-side)
- ✅ Database query cache

**Results:**

| Cache Layer | Hit Rate | Miss Latency | Hit Latency | Improvement |
|-------------|----------|--------------|-------------|-------------|
| Client cache | 92% | 145ms | 2ms | 72x |
| Redis | 87% | 120ms | 8ms | 15x |
| DB cache | 78% | 95ms | 15ms | 6x |

**Cache invalidation:**
- Mutation triggers cache clear: ✅ Working
- Invalidation time: 45ms (target: < 100ms)
- No stale data detected: ✅ PASS

**Status:** ✅ PASS - Cache hit rate > 80% target

---

## 5. Performance Benchmarks

**Test configuration:**
- Iterations: 1000 per benchmark
- Warmup: 100 iterations
- Environment: Staging

| Benchmark | P50 | P90 | P95 | P99 | Target P95 | Status |
|-----------|-----|-----|-----|-----|------------|--------|
| Simple query | 24ms | 38ms | 45ms | 89ms | < 50ms | ✅ |
| List (10 items) | 45ms | 72ms | 89ms | 145ms | < 100ms | ✅ |
| List (100 items) | 98ms | 156ms | 187ms | 298ms | < 200ms | ✅ |
| Nested (3 levels) | 123ms | 234ms | 287ms | 456ms | < 300ms | ⚠️ |
| Complex query | 234ms | 412ms | 498ms | 678ms | < 500ms | ⚠️ |
| Create mutation | 89ms | 145ms | 178ms | 267ms | < 200ms | ✅ |

**Warnings:**
- ⚠️ Nested query P99 exceeds target (456ms vs 300ms)
- ⚠️ Complex query P95 near limit (498ms vs 500ms target)

**Recommendations:**
- Add index on nested query join columns
- Consider DataLoader for nested relations
- Evaluate query optimization for complex queries

---

## Resource Usage

**During peak load (100 VUs):**
- CPU: 45% (acceptable)
- Memory: 512MB (acceptable)
- Database connections: 25/100 (healthy)
- Network I/O: 15MB/s (acceptable)

**No resource exhaustion detected:** ✅

---

## Recommendations

### ✅ Production Ready (with caveats)

**Passed criteria:**
- Load test SLOs met
- DataLoader prevents N+1
- Cache effectiveness > 80%
- No resource exhaustion

**Before production:**
1. ⚠️ Optimize nested query performance (add indexes)
2. ⚠️ Monitor complex query P99 latency closely
3. ✅ Set query complexity limit to 1000
4. ✅ Enable caching layers (client, Redis, DB)
5. ✅ Configure DataLoaders for all list queries

---

## Monitoring Setup

**Metrics to monitor:**
- P95/P99 latency (alert if > 200ms/500ms)
- Error rate (alert if > 1%)
- Throughput (alert if < 100 req/s)
- Cache hit rate (alert if < 80%)
- Query complexity violations (log for analysis)

**Dashboard:** https://grafana.example.com/graphql-performance

---

**Report Generated:** {{TIMESTAMP}}
**Command:** `/graphql:generate-performance-tests`
```

## Example Usage

**Standalone test generation:**
```bash
# Generate performance tests
/graphql:generate-performance-tests schema.graphql

# With service name
/graphql:generate-performance-tests schema.graphql --service-name product-service

# Output:
# - PERFORMANCE-TESTING/ directory
# - PERFORMANCE-TEST-REPORT.md
```

**Run tests:**
```bash
cd PERFORMANCE-TESTING

# k6 smoke test
k6 run --vus 1 --duration 30s k6/load-test.js

# k6 load test
k6 run --vus 50 --duration 5m k6/load-test.js

# Artillery load test
artillery run artillery/load-test.yml

# Query complexity test
node scripts/query-complexity-test.js

# DataLoader batching test
node scripts/dataloader-batching-test.js

# Cache effectiveness test
node scripts/cache-effectiveness-test.js

# Performance benchmarks
node scripts/performance-benchmarks.js
```

## Integration with Workflow

This command maps to **Stage 6** in the seph-migrate-to-graphql pipeline:

1. Stages 1-5: Discovery, analysis, schema, validation, implementation
2. **Stage 6: Performance testing** ← THIS COMMAND
3. Steps 18-21: Security, cost estimation, deployment

**Outputs consumed by:**
- Stage 8: Cost estimation (uses performance metrics for capacity planning)
- Manual: DevOps team (configures monitoring based on SLOs)
- Manual: Performance testing in CI/CD pipeline

## Best Practices

1. **Run before production deployment:**
   - Establishes performance baselines
   - Validates SLOs can be met
   - Identifies bottlenecks early

2. **Customize for your schema:**
   - Generated tests use schema-specific queries
   - Add domain-specific test scenarios
   - Adjust SLO targets for your requirements

3. **Test at scale:**
   - Use realistic data volumes
   - Test with production-like data
   - Simulate actual user behavior patterns

4. **Monitor continuously:**
   - Run load tests in CI/CD
   - Track performance trends over time
   - Alert on SLO violations

5. **Optimize based on results:**
   - Address N+1 queries with DataLoaders
   - Add indexes for slow queries
   - Enable caching where appropriate
   - Set appropriate query complexity limits