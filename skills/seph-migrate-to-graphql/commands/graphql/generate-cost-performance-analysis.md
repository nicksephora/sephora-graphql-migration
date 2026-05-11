---
description: Generate cost and performance analysis for GraphQL migrations (Stage 8)
model: opus
allowed-tools: [Read, Write, Grep, Glob, Bash, AskUserQuestion]
---

## Path Resolution

Set `SKILL_ROOT` to the absolute path of the `seph-migrate-to-graphql` skill directory (grandparent of this command file). You know the absolute path of this file — go up two levels.

```bash
export SKILL_ROOT="<absolute-path-two-levels-up-from-this-command-file>"
```


# Command: `/graphql:generate-cost-performance-analysis`

## Purpose
Standalone performance analysis for GraphQL migrations. Analyzes query complexity, detects N+1 patterns, and generates optimization strategies including DataLoader implementations and multi-layer caching.

## Usage

```bash
/graphql:generate-cost-performance-analysis --schema-path <path> --service-name <name> [--endpoint-count <num>] [--output-dir <dir>]
```

### Parameters

- `--schema-path` (required) - Path to GraphQL schema file (e.g., `schema.graphql`)
- `--service-name` (required) - Service name for performance analysis context
- `--endpoint-count` (optional) - Number of REST endpoints being migrated (default: auto-detect from mapping file or use 10)
- `--output-dir` (optional) - Directory for generated reports (default: `performance-analysis/`)

### Examples

```bash
# Basic analysis
/graphql:generate-cost-performance-analysis --schema-path schema.graphql --service-name user-service

# With known endpoint count
/graphql:generate-cost-performance-analysis --schema-path schema.graphql --service-name user-service --endpoint-count 25

# Custom output directory
/graphql:generate-cost-performance-analysis --schema-path schema.graphql --service-name user-service --output-dir ./analysis/
```

## What It Does

### 1. Query Complexity Analysis

**Schema Metrics**:
- Query count
- Mutation count
- Type count
- List field count

**Complexity Tiers**:
- **Low (1-20)**: Simple queries, P95 < 25ms
- **Medium (21-100)**: Standard queries, P95 < 150ms
- **High (101-500)**: Complex queries, P95 < 500ms
- **Very High (500+)**: Should be optimized or rejected

**Complexity Calculation**:
- Scalar field: 1 point
- Object field: 2 points
- List field: (item cost × list size × 10)

### 2. N+1 Query Pattern Detection

**Analysis**:
- Scan schema for all list fields
- Identify fields that could trigger N+1 queries
- Calculate performance impact (1 + N queries vs 2 batched queries)

**Risk Levels**:
- 🔴 **HIGH RISK**: List fields on high-traffic types (User, Product, Order)
- ⚠️ **MEDIUM RISK**: List fields on moderate-traffic types
- ℹ️ **LOW RISK**: List fields on low-traffic types

**Impact**:
- Without DataLoader: 1 + N database queries per parent
- With DataLoader: 2 queries total (batched)
- Performance gain: 80-95% query reduction

### 3. Database Index Recommendations

**Auto-generated indexes** based on:
- Foreign key relationships detected in schema
- Entity `@key` fields
- Common filter patterns

**Index Types**:
```sql
-- Foreign key indexes (REQUIRED)
CREATE INDEX idx_orders_user_id ON orders(user_id);
CREATE INDEX idx_order_items_order_id ON order_items(order_id);

-- Composite indexes for common filters
CREATE INDEX idx_orders_user_status ON orders(user_id, status);
CREATE INDEX idx_products_category_active ON products(category_id, is_active);
```

### 5. Performance Estimation

**Before Optimization**:
- P50: ~100-150ms
- P95: ~300-500ms
- P99: ~800ms-1.5s
- Database queries per request: 10-50

**After Optimization (DataLoader + caching)**:
- P50: ~20-40ms (70-75% improvement)
- P95: ~80-120ms (75-80% improvement)
- P99: ~200-300ms (75-80% improvement)
- Database queries per request: 1-5 (80-90% reduction)

### 6. DataLoader Implementation Examples

Generates complete DataLoader implementations for detected N+1 patterns:

**TypeScript/Apollo Server**:
```typescript
import DataLoader from 'dataloader';

export const createLoaders = (db) => ({
  ordersByUserIdLoader: new DataLoader(async (userIds: string[]) => {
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
  })
});
```

**Java/DGS**:
```java
@DgsDataLoader(name = "ordersByUserId")
public class OrdersDataLoader implements BatchLoader<String, List<Order>> {
    @Autowired
    private OrderRepository orderRepository;

    @Override
    public CompletionStage<List<List<Order>>> load(List<String> userIds) {
        return CompletableFuture.supplyAsync(() -> {
            List<Order> orders = orderRepository.findByUserIdIn(userIds);
            Map<String, List<Order>> ordersByUserId = orders.stream()
                .collect(Collectors.groupingBy(Order::getUserId));

            return userIds.stream()
                .map(id -> ordersByUserId.getOrDefault(id, Collections.emptyList()))
                .collect(Collectors.toList());
        });
    }
}
```

**Python/Strawberry**:
```python
from aiodataloader import DataLoader

async def load_orders_by_user_id(user_ids: list[str]) -> list[list[Order]]:
    orders = await db.execute(
        "SELECT * FROM orders WHERE user_id = ANY($1)",
        [user_ids]
    )

    orders_by_user_id = defaultdict(list)
    for order in orders:
        orders_by_user_id[order.user_id].append(order)

    return [orders_by_user_id[user_id] for user_id in user_ids]

orders_loader = DataLoader(load_orders_by_user_id)
```

**Rust/async-graphql**:
```rust
use async_graphql::dataloader::*;

pub struct OrdersByUserIdLoader {
    pub db: DatabasePool,
}

#[async_trait::async_trait]
impl Loader<String> for OrdersByUserIdLoader {
    type Value = Vec<Order>;
    type Error = Error;

    async fn load(&self, keys: &[String]) -> Result<HashMap<String, Self::Value>, Self::Error> {
        let orders = sqlx::query_as!(
            Order,
            "SELECT * FROM orders WHERE user_id = ANY($1)",
            keys
        )
        .fetch_all(&self.db)
        .await?;

        let mut orders_by_user_id: HashMap<String, Vec<Order>> = HashMap::new();
        for order in orders {
            orders_by_user_id.entry(order.user_id.clone())
                .or_insert_with(Vec::new)
                .push(order);
        }

        Ok(orders_by_user_id)
    }
}
```

### 7. Multi-Layer Caching Strategy

**4-Layer Architecture**:

```
┌─────────────────────┐
│ Apollo Client Cache │  ← Normalized cache, optimistic UI
└──────────┬──────────┘
           │ (WebSocket/HTTP)
┌──────────▼──────────┐
│   CDN (CloudFlare)  │  ← Public queries, 5-60 min TTL
└──────────┬──────────┘
           │
┌──────────▼──────────┐
│  Apollo Router      │  ← Query planning, entity resolution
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

**Cache Configuration by Entity**:

| Entity | Client | CDN | Redis | Database | TTL | Invalidation |
|--------|--------|-----|-------|----------|-----|--------------|
| User | ✅ | ❌ | ✅ | ✅ | 5 min | Mutation-based |
| Product | ✅ | ✅ | ✅ | ✅ | 1 hour | Time-based |
| Category | ✅ | ✅ | ✅ | ✅ | 24 hours | Manual |
| Order | ✅ | ❌ | ✅ | ✅ | 1 min | Real-time |
| Cart | ✅ | ❌ | ❌ | ❌ | 0 | Always fresh |

**Performance Gains**:
- Database queries: 80-90% reduction
- Average response time: 70-85% improvement
- Cache hit rate: 80-95% target

## Generated Artifacts

### `PERFORMANCE-ANALYSIS.md`

Detailed performance metrics and optimization recommendations:

```markdown
# Performance Analysis

## Query Complexity Distribution

| Complexity Tier | Estimated Count | % of Total | Estimated P95 |
|----------------|-----------------|------------|---------------|
| Low (1-20)     | 8               | 40%        | < 25ms        |
| Medium (21-100)| 10              | 50%        | < 150ms       |
| High (101-500) | 2               | 10%        | < 500ms       |
| Very High      | 0               | 0%         | N/A           |

## N+1 Query Risks

**Detected: 15 potential N+1 patterns**

🔴 **HIGH RISK** - List fields without DataLoader:
- User.orders (high-traffic type)
- User.reviews (high-traffic type)
- Product.reviews (high-traffic type)
- Order.items (high-traffic type)

**Impact**:
- Without DataLoader: 1 + N database queries per parent object
- With DataLoader: 2 queries total (batched)
- **Performance gain**: 80-95% query reduction

## Database Index Recommendations

```sql
-- Foreign key indexes (REQUIRED for performance)
CREATE INDEX idx_orders_user_id ON orders(user_id);
CREATE INDEX idx_order_items_order_id ON order_items(order_id);
CREATE INDEX idx_reviews_product_id ON reviews(product_id);
CREATE INDEX idx_reviews_user_id ON reviews(user_id);

-- Composite indexes for common filters
CREATE INDEX idx_orders_user_status ON orders(user_id, status);
CREATE INDEX idx_products_category_active ON products(category_id, is_active);
```

## Estimated Response Times

**Before Optimization:**
- P50: ~100-150ms
- P95: ~300-500ms
- P99: ~800ms-1.5s

**After Optimization (DataLoader + caching):**
- P50: ~20-40ms (70-75% improvement)
- P95: ~80-120ms (75-80% improvement)
- P99: ~200-300ms (75-80% improvement)

## Performance Bottlenecks

1. **N+1 Queries**: 15 fields require batching
2. **Missing Pagination**: Check for unbounded list queries
3. **Deep Nesting**: Maximum query depth should be limited to 7
4. **Large Result Sets**: Implement cursor-based pagination
```

### `QUERY-OPTIMIZATION-GUIDE.md`

Complete optimization implementation guide:

```markdown
# Query Optimization Guide

## 1. Implement DataLoaders

**Critical for preventing N+1 queries.**

[Complete DataLoader examples for all detected patterns]

## 2. Add Pagination

**Prevent unbounded result sets.**

[Cursor-based pagination implementation]

## 3. Query Complexity Limits

**Prevent expensive queries from overloading the system.**

[Complexity limiting implementation]

## 4. Depth Limiting

**Prevent circular reference attacks.**

[Depth limiting implementation]

## 5. Implement Caching

See CACHING-STRATEGY.md for complete multi-layer caching approach.

## 6. Field-Level Monitoring

**Track slow resolvers.**

[Monitoring implementation]

## Implementation Priority

1. **P0 (Week 1)**: DataLoaders for all list fields
2. **P1 (Week 2)**: Pagination for unbounded queries
3. **P2 (Week 3)**: Complexity and depth limits
4. **P3 (Week 4)**: Multi-layer caching strategy
```

### `CACHING-STRATEGY.md`

Multi-layer caching implementation guide:

```markdown
# Caching Strategy

## Multi-Layer Caching Architecture

[Architecture diagram]

## Layer 1: Apollo Client Cache (Frontend)

**Normalized, in-memory cache for instant UI updates.**

[Implementation examples]

## Layer 2: CDN Cache (Edge)

**Cache public queries at edge locations globally.**

[Configuration examples]

## Layer 3: Redis Cache (Server)

**Application-level caching for expensive operations.**

[Redis integration examples]

## Layer 4: Database Query Cache

**Query result cache (PostgreSQL, MySQL).**

[Database-level caching]

## Cache Configuration by Entity

[Entity-specific cache settings table]

## Implementation Checklist

- [ ] Configure Apollo Client cache policies
- [ ] Add Cache-Control headers to public queries
- [ ] Deploy Redis cluster (2 nodes minimum for HA)
- [ ] Configure CDN cache rules (CloudFlare/Fastly)
- [ ] Implement cache warming for critical queries
- [ ] Set up cache invalidation webhooks
- [ ] Monitor cache hit rates (target: >80%)
- [ ] Document cache keys and TTLs
- [ ] Load test with caching enabled
- [ ] Configure cache eviction policies

## Expected Performance Gains

**Without Caching:**
- Database queries per request: 10-50
- Average response time: 200ms
- Cache hit rate: 0%

**With Multi-Layer Caching:**
- Database queries per request: 1-5 (80-90% reduction)
- Average response time: 30-60ms (70-85% improvement)
- Cache hit rate: 80-95%

## Monitoring

Track cache performance:
- Cache hit rate (target: >80%)
- Cache miss rate
- Eviction rate
- Memory usage
- Response time distribution
```

### `dataloader-implementations/`

Framework-specific DataLoader code:

- `typescript/dataloaders.ts` - TypeScript/Apollo Server DataLoaders
- `java/DataLoaders.java` - Java/DGS DataLoaders
- `python/dataloaders.py` - Python/Strawberry DataLoaders
- `rust/dataloaders.rs` - Rust/async-graphql DataLoaders

## Integration with Workflow

This command is automatically invoked by `/seph-migrate-to-graphql` at Stage 8.

Can also be run standalone:
```bash
/graphql:generate-cost-performance-analysis --schema-path path/to/schema.graphql --service-name my-service
```

## Requirements

- GraphQL schema file (`.graphql`)
- Optional: REST-TO-GRAPHQL-MAPPING.md for endpoint count auto-detection
- Write access to output directory

## Success Criteria

- All N+1 query patterns identified
- DataLoader implementations generated for target framework
- Database index recommendations provided
- Performance estimates calculated (before/after)
- Caching strategy documented with 4 layers
- Query complexity analysis completed
- Optimization recommendations provided

## Version History

- **v1.0** (2026-03-31) - Initial release
  - Query complexity analysis
  - N+1 query pattern detection
  - Database index recommendations
  - Performance estimation (before/after optimization)
  - DataLoader implementations for 4 frameworks (TypeScript, Java, Python, Rust)
  - Multi-layer caching strategy (Client, CDN, Redis, Database)
  - Performance optimization recommendations
