# Migrate to GraphQL - Quick Start Guide

> Get started with GraphQL migration in 5 minutes

## TL;DR

```bash
# Migrate a REST API to GraphQL
/seph-migrate-to-graphql https://github.com/myorg/user-service

# Review generated files
ls graphql-migration/
# schema.graphql
# connectors.graphql  (if REST API)
# MIGRATION-GUIDE.md
# IMPLEMENTATION-CHECKLIST.md
```

## Common Use Cases

### 1. Migrate REST API to GraphQL

**Scenario:** You have an Express/Spring Boot/FastAPI REST API and want to add GraphQL.

```bash
/seph-migrate-to-graphql myorg/rest-api-service
```

**What happens:**
1. Analyzes REST endpoints
2. Generates GraphQL schema
3. Recommends Apollo Connectors approach
4. Creates `connectors.graphql` with mappings
5. Provides migration guide

**Next steps:**
- Review `graphql-migration/schema.graphql`
- Implement using `connectors.graphql`
- Test with `rover connector run`

---

### 2. Design GraphQL Schema for New Service

**Scenario:** Building a new service, want to understand what the GraphQL schema should look like.

```bash
/seph-migrate-to-graphql myorg/new-service
```

**What happens:**
1. Analyzes database models or code structure
2. Generates native GraphQL schema
3. Provides resolver patterns
4. Suggests DataLoader implementation

**Next steps:**
- Review `graphql-migration/schema.graphql`
- Implement resolvers based on patterns
- Add authentication middleware

---

### 3. Search for a Service to Migrate

**Scenario:** You know the service name but not the exact repo.

```bash
/seph-migrate-to-graphql "product catalog"
```

**What happens:**
1. Searches GitHub for matching repos
2. Shows top 5 results
3. You select the correct one
4. Proceeds with analysis

**Next steps:**
- Pick the right repo from search results
- Review generated schema
- Follow migration guide

---

### 4. Multi-Service Repository

**Scenario:** Monorepo with multiple services, want to migrate one.

```bash
/seph-migrate-to-graphql myorg/monorepo
```

**What happens:**
1. Detects multiple services
2. Asks which service to analyze
3. Suggests federation patterns
4. Generates schema with entity markers

**Next steps:**
- Select target service
- Review federation patterns
- Identify shared entities

---

## Step-by-Step Workflow

### Step 1: Run the Skill

```bash
/seph-migrate-to-graphql <repo-url-or-name>
```

### Step 2: Review Generated Schema

Open `graphql-migration/schema.graphql`:

```graphql
type User {
  id: ID!
  email: String!
  name: String!
  orders: [Order!]!
}

type Query {
  user(id: ID!): User
  users(limit: Int = 10): [User!]!
}
```

**Check:**
- ✅ All entities represented
- ✅ Correct nullability (`!`)
- ✅ Proper naming conventions
- ✅ Relationships mapped correctly

### Step 3: Choose Implementation Approach

#### Option A: Apollo Connectors (REST API)

Use `graphql-migration/connectors.graphql`:

```graphql
@source(name: "api", http: { baseURL: "{$env.API_URL}" })

type Query {
  user(id: ID!): User
    @connect(
      source: "api"
      http: { GET: "/users/{$args.id}" }
      selection: "id email name"
    )
}
```

**Validate:**
```bash
rover supergraph compose --config ./supergraph.yaml
rover connector run --schema connectors.graphql -c "Query.user" -v '{"id":"123"}'
```

#### Option B: Native GraphQL Server

Implement resolvers based on patterns in `MIGRATION-GUIDE.md`:

```typescript
const resolvers = {
  Query: {
    user: async (_parent, { id }, { dataSources }) => {
      return dataSources.users.findById(id);
    }
  }
};
```

### Step 4: Follow Implementation Checklist

Open `graphql-migration/IMPLEMENTATION-CHECKLIST.md`:

```markdown
## Implementation Checklist

- [ ] Set up GraphQL server (Apollo Server / Router)
- [ ] Implement resolvers (or configure Connectors)
- [ ] Add DataLoaders for batching
- [ ] Implement authentication middleware
- [ ] Add error handling
- [ ] Write tests (unit + integration)
- [ ] Set up monitoring
- [ ] Deploy to staging
- [ ] Validate with test queries
- [ ] Deploy to production
```

### Step 5: Test and Deploy

```bash
# Test locally
npm run dev

# Run queries
curl -X POST http://localhost:4000/graphql \
  -H "Content-Type: application/json" \
  -d '{"query": "{ user(id: \"123\") { id email name } }"}'

# Deploy
npm run deploy
```

---

## Real-World Example

### Before: REST API

```javascript
// Express REST endpoint
app.get('/api/users/:id', async (req, res) => {
  const user = await db.users.findById(req.params.id);
  res.json(user);
});

app.get('/api/users/:id/orders', async (req, res) => {
  const orders = await db.orders.findByUserId(req.params.id);
  res.json(orders);
});
```

### After: GraphQL with Apollo Connectors

```graphql
@source(name: "api", http: { baseURL: "https://api.example.com" })

type Query {
  user(id: ID!): User
    @connect(
      source: "api"
      http: { GET: "/api/users/{$args.id}" }
      selection: "id email name"
    )
}

type User @connect(
  source: "api"
  http: { GET: "/api/users/{$this.id}" }
  selection: "id email name"
) {
  id: ID!
  email: String!
  name: String!
  orders: [Order!]!
    @connect(
      source: "api"
      http: { GET: "/api/users/{$this.id}/orders" }
    )
}

type Order {
  id: ID!
  total: Float!
  status: OrderStatus!
}
```

**Benefits:**
- Single GraphQL query replaces multiple REST calls
- Automatic batching prevents N+1 queries
- Type-safe schema
- Backward compatible (REST API still works)

---

## Common Questions

### Q: Should I use Apollo Connectors or native GraphQL?

**Use Apollo Connectors if:**
- Existing REST API is stable
- Want to add GraphQL without rewriting backend
- Quick time-to-market is priority

**Use native GraphQL if:**
- Building new service from scratch
- Need custom business logic in resolvers
- Want advanced features (subscriptions, custom directives)

### Q: How long does migration take?

**With Apollo Connectors:** 1-2 days for simple APIs
**With Native GraphQL:** 1-2 weeks depending on complexity

### Q: Will this break my existing API?

**No.** Apollo Connectors adds GraphQL on top of existing REST API. REST endpoints continue to work.

### Q: What about authentication?

The skill detects your auth mechanism (JWT, OAuth, etc.) and includes it in the generated schema:

```graphql
http: {
  GET: "/api/users"
  headers: [
    { name: "Authorization", value: "Bearer {$context.token}" }
  ]
}
```

### Q: Can I migrate incrementally?

**Yes.** Start with one entity/endpoint, test, then expand. Apollo Connectors makes this easy.

---

## Tips & Tricks

### Tip 1: Start Small
Migrate one endpoint/entity first, validate, then expand.

### Tip 2: Use Batching
Always implement batching to prevent N+1 queries:

```graphql
type User @connect(
  source: "api"
  http: {
    POST: "/batch/users"
    body: "ids: $batch.id"
  }
) { ... }
```

### Tip 3: Add Descriptions
Make your schema AI-ready:

```graphql
"""
Retrieve a user by their unique identifier.

Parameters:
- id: User's unique identifier (UUID format)

Returns the user object or null if not found.
"""
user(id: ID!): User
```

### Tip 4: Validate Early
Run `rover supergraph compose` after every change to catch errors early.

### Tip 5: Monitor Performance
Track query complexity and response times from day one.

---

## Next Steps

1. ✅ Run `/seph-migrate-to-graphql` on your repo
2. ✅ Review generated schema
3. ✅ Choose implementation approach
4. ✅ Follow implementation checklist
5. ✅ Test thoroughly
6. ✅ Deploy and monitor

## Need Help?

- **Apollo Connectors:** Use `/apollo-connectors` skill
- **Schema Design:** Use `/graphql-schema` skill
- **Federation:** See `/rover` skill
- **Performance:** Use `/perf-audit` skill

## Resources

- [Apollo Connectors Docs](https://apollographql.com/docs/graphos/connectors)
- [GraphQL Best Practices](https://graphql.org/learn/best-practices)
- [Rover CLI](https://apollographql.com/docs/rover)
