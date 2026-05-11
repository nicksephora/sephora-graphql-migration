---
description: Full codebase analysis for GraphQL migration without spec (Stage 2)
model: opus
allowed-tools: [Read, Write, Grep, Glob, Bash, AskUserQuestion, Agent]
---

## Path Resolution

Set `SKILL_ROOT` to the absolute path of the `seph-migrate-to-graphql` skill directory (grandparent of this command file). You know the absolute path of this file — go up two levels.

```bash
export SKILL_ROOT="<absolute-path-two-levels-up-from-this-command-file>"
```


# Migration Full Code Analysis (Stage 2)

Comprehensive codebase analysis to design GraphQL schema when no specification exists.

## Purpose

Execute full code analysis from the seph-migrate-to-graphql pipeline (Stage 2): Full Code Analysis (fallback).

**When to use:**
- No GraphQL schema or OpenAPI specification exists
- API endpoints defined only in code (REST, gRPC, custom protocols)
- Need to reverse-engineer API surface from implementation
- Spec exists but is severely outdated (<50% coverage)

**Workflow determined:** Code-First GraphQL Design

## Input Requirements

**Required:**
- Repository path (defaults to current working directory)

**Optional:**
- Framework hint (e.g., "Spring Boot", "Express", "FastAPI")
- Entry point hint (e.g., "src/controllers", "api/handlers")

## Analysis Strategy

### Phase 1: Framework Detection

Detect framework to guide analysis:

**Java/Spring Boot**
- Look for: `@RestController`, `@RequestMapping`, `@GetMapping`, `@PostMapping`
- Entry points: `@SpringBootApplication`, `@Configuration`
- Data models: `@Entity`, `@Table`, DTOs

**TypeScript/Express**
- Look for: `app.get()`, `app.post()`, `router.use()`
- Entry points: `app.listen()`, route files
- Data models: TypeScript interfaces, Prisma/TypeORM schemas

**Python/FastAPI**
- Look for: `@app.get()`, `@app.post()`, `APIRouter`
- Entry points: `FastAPI()`, `app` instance
- Data models: Pydantic models, SQLAlchemy models

**Go**
- Look for: `http.HandleFunc`, `mux.HandleFunc`, gRPC services
- Entry points: `main.go`, router setup
- Data models: structs with JSON tags

**Kotlin/Ktor**
- Look for: `routing { get() }`, `routing { post() }`
- Entry points: `embeddedServer`, route files
- Data models: data classes

### Phase 2: API Endpoint Discovery

Scan for HTTP endpoints, gRPC methods, or custom handlers:

**REST Endpoints**
```java
// Java/Spring Boot
@GetMapping("/products/{id}")
public Product getProduct(@PathVariable String id) { ... }
→ query product(id: ID!): Product
```

```typescript
// TypeScript/Express
app.get('/products/:id', async (req, res) => { ... })
→ query product(id: ID!): Product
```

**gRPC Services**
```proto
service ProductService {
  rpc GetProduct(GetProductRequest) returns (Product);
}
→ query product(id: ID!): Product
```

### Phase 3: Data Model Extraction

Extract domain entities from:

**Database Schemas**
- JPA/Hibernate entities (`@Entity`)
- Prisma schema (`model Product { ... }`)
- SQLAlchemy models (`class Product(Base)`)
- Migration files (`CREATE TABLE products`)

**Data Transfer Objects (DTOs)**
- API request/response classes
- TypeScript interfaces
- Pydantic models

**Example:**
```java
@Entity
@Table(name = "products")
public class Product {
    @Id
    private UUID id;
    private String sku;
    private String name;
    private BigDecimal price;
}
```

```graphql
# GraphQL equivalent
type Product @key(fields: "id") {
  id: ID!
  sku: String!
  name: String!
  price: Money!
}
```

### Phase 4: Authentication/Authorization Detection

Find security patterns:

**JWT/Token Authentication**
```java
@Configuration
@EnableWebSecurity
public class SecurityConfig {
    // JWT filter
}
```

**Role-Based Access Control (RBAC)**
```java
@PreAuthorize("hasRole('ADMIN')")
public void deleteProduct(String id) { ... }
```

**Custom Authorization**
```typescript
const requireAuth = (req, res, next) => {
  if (!req.user) return res.status(401).json({ error: 'Unauthorized' });
  next();
};
```

Map to GraphQL:
- JWT → Context with authenticated user
- RBAC → Custom directives (`@auth`, `@requireRole`)
- Ownership checks → Field-level authorization

### Phase 5: Relationship Mapping

Identify relationships between entities:

**Database Foreign Keys**
```sql
CREATE TABLE order_items (
    id UUID PRIMARY KEY,
    order_id UUID REFERENCES orders(id),
    product_id UUID REFERENCES products(id)
);
```

**Code References**
```java
@ManyToOne
private Order order;

@ManyToOne
private Product product;
```

GraphQL representation:
```graphql
type OrderItem {
  id: ID!
  order: Order!      # Foreign key relationship
  product: Product!  # Foreign key relationship
  quantity: Int!
}
```

### Phase 6: Entity Ownership Check

For each discovered entity:
- Load entity registry from `~/.claude/agents/_reference/_shared/graphql/entity-registry.json`
- Check if entity owned by another subgraph
- Determine: Own, Extend, or Reference

### Phase 7: Coverage Estimation

Estimate completeness of code analysis:

```
Endpoint Coverage = (Endpoints analyzed / Estimated total) * 100

Confidence Levels:
- High: All major controllers/handlers scanned
- Medium: Main entry points analyzed, some gaps
- Low: Framework detection failed or complex routing
```

## Output

Generate `CODEBASE-ANALYSIS.md` with:

```markdown
# Full Codebase Analysis

## Repository Information
- **Framework**: Spring Boot 3.1.0 (Java 17)
- **API Type**: REST
- **Entry Points**: 3 controllers
- **Last Commit**: 2026-03-25

## API Endpoints Discovered

### Queries (12)
| Endpoint | Method | GraphQL Query | Confidence |
|----------|--------|---------------|------------|
| `/products/{id}` | GET | `product(id: ID!): Product` | ✅ High |
| `/products` | GET | `products(filters: ProductFilters): ProductConnection` | ✅ High |
| `/categories` | GET | `categories: [Category!]!` | ✅ High |

**Source**: `src/main/java/com/sephora/product/controller/ProductController.java:45`

### Mutations (7)
| Endpoint | Method | GraphQL Mutation | Confidence |
|----------|--------|------------------|------------|
| `/products` | POST | `createProduct(input: CreateProductInput!): Product` | ✅ High |
| `/products/{id}` | PUT | `updateProduct(id: ID!, input: UpdateProductInput!): Product` | ✅ High |

**Source**: `src/main/java/com/sephora/product/controller/ProductController.java:89`

## Data Models Discovered

### Product (ENTITY CANDIDATE)
**Source**: `src/main/java/com/sephora/product/entity/Product.java:12`

```java
@Entity
@Table(name = "products")
public class Product {
    @Id private UUID id;
    @Column private String sku;
    @Column private String name;
    @Column private BigDecimal price;
}
```

```graphql
type Product @key(fields: "id") {
  id: ID!
  sku: String!
  name: String!
  price: Money!
}
```

**Registry Status**: ⚠️ Owned by catalog-service
**Recommendation**: Coordinate with catalog-service

### Category
**Source**: `src/main/java/com/sephora/product/entity/Category.java:8`

```graphql
type Category {
  id: ID!
  name: String!
  slug: String!
}
```

## Relationships Discovered

### OrderItem → Product
**Type**: Many-to-One
**Source**: `src/main/java/com/sephora/order/entity/OrderItem.java:25`

```java
@ManyToOne
@JoinColumn(name = "product_id")
private Product product;
```

```graphql
type OrderItem {
  id: ID!
  product: Product!  # Foreign key reference
  quantity: Int!
}
```

## Authentication/Authorization

**Method**: JWT Bearer Token
**Source**: `src/main/java/com/sephora/config/SecurityConfig.java:18`

```java
@Bean
public SecurityFilterChain filterChain(HttpSecurity http) {
    http.authorizeHttpRequests(auth -> auth
        .requestMatchers("/products/**").authenticated()
        .anyRequest().permitAll()
    );
}
```

**GraphQL Context**:
```typescript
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

**Overall Coverage**: 75% (Medium-High)

- ✅ All controllers scanned
- ✅ All JPA entities analyzed
- ⚠️ Some complex business logic needs review
- ⚠️ Pagination logic partially inferred

**Confidence**: High - Framework well-structured, clear separation of concerns

## Recommended Migration Approach

**Code-First with Native Resolvers**

Rationale:
- No specification available
- Clear code structure provides complete domain model
- 75% coverage sufficient for schema design
- Custom resolver implementation needed for business logic

Next Steps:
1. Generate GraphQL schema from discovered data models
2. Implement custom resolvers (not Connectors)
3. Add DataLoader for N+1 prevention
4. Map JWT authentication to GraphQL context
5. Add field-level authorization directives
6. Validate entity ownership with catalog-service
```

## Advanced Analysis Techniques

### Use Agent for Deep Exploration

For complex codebases, delegate to specialized agents:

```typescript
// Use Explore agent for multi-step discovery
Agent({
  subagent_type: "Explore",
  prompt: "Find all REST endpoints in Spring Boot controllers",
  thoroughness: "very thorough"
})
```

### Database Schema Reverse Engineering

If code is unclear, analyze database directly:

```bash
# PostgreSQL
psql -d database -c "\d+ products"

# MySQL
mysql -e "DESCRIBE products"
```

### Git History Analysis

Find recently active endpoints:

```bash
# Most modified controllers in last 6 months
git log --since="6 months ago" --name-only --pretty=format: | \
  grep -E "Controller|Handler|Router" | \
  sort | uniq -c | sort -rn
```

## Example Usage

```bash
# Auto-detect framework and analyze
/graphql:migration-full-code-analysis

# Provide framework hint
/graphql:migration-full-code-analysis --framework="Spring Boot"

# Specify custom entry point
/graphql:migration-full-code-analysis --entry-point="src/api/routes"

# Analyze different repository
/graphql:migration-full-code-analysis --repo=/path/to/service
```

## Integration with /seph-migrate-to-graphql

This command maps to **Stage 2** (codebase-analyzer). The full `/seph-migrate-to-graphql` skill:
- Runs Part 0 (timestamp-based spec selection) first
- Executes this command if `SPEC_PRIORITY="code-analysis"` (no spec found)
- Continues with remaining migration steps (5-20)

## See Also

- `/graphql:migration-graphql-detection` - Part 1 (GraphQL schema analysis)
- `/graphql:migration-openapi-detection` - Part 2 (OpenAPI/Swagger analysis)
- `/seph-migrate-to-graphql` - Complete migration workflow