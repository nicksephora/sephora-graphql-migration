---
description: Sync supergraph schema, entity registry, and Sephora GraphQL standards from Apollo GraphOS and Confluence
model: opus
allowed-tools: [Bash, Read, Write, Edit, Grep, AskUserQuestion, ListMcpResourcesTool, ReadMcpResourceTool, mcp__litellm__confluence_get_page]
---

## Path Resolution

Set `SKILL_ROOT` to the absolute path of the `seph-migrate-to-graphql` skill directory (grandparent of this command file). You know the absolute path of this file — go up two levels.

```bash
export SKILL_ROOT="<absolute-path-two-levels-up-from-this-command-file>"
```


# Sync Graph Context

> **STATUS — partially superseded after the PR A/B repo split.** GraphQL governance (entity registry, standards from Confluence) now lives in `sephora-enterprise-context` under `agents/_reference/_shared/graphql/` and is synced to `~/.claude/agents/_reference/_shared/graphql/` by that repo's session-start hook. This command's scope is reduced to:
>
> 1. **Refresh the local supergraph SDL cache** at `$SKILL_ROOT/.cache/supergraph-schema.graphql` via `rover supergraph fetch` — still useful per-migration.
> 2. **Validate the synced governance is fresh** — check `~/.claude/agents/_reference/_shared/graphql/entity-registry.json` exists and report its `lastUpdated` field.
> 3. **Validate entity registry vs live supergraph** — cross-check the synced registry against the freshly-fetched supergraph; report drift.
>
> The Confluence-fetch and standards-update sections below describe the OLD behavior and should not run from this skill anymore. They remain documented as a record of what `sephora-enterprise-context`'s sync workflow needs to replicate (see https://github.com/Sephora-US-SharedServices/sephora-enterprise-context/ for the canonical sync). Treat any `$SKILL_ROOT/graph_context/...` path below as a legacy reference; replace with the corresponding `~/.claude/agents/_reference/_shared/graphql/...` path when actually executing.

Synchronize `$SKILL_ROOT/.cache/supergraph-schema.graphql` with the latest supergraph schema from Apollo GraphOS, validate entity registry consistency against `~/.claude/agents/_reference/_shared/graphql/entity-registry.json`, and report any drift.

**Use when:**
- Supergraph schema has been updated in GraphOS
- GraphQL standards have been updated in Confluence
- Need to refresh local graph context files
- Want to validate entity registry against current supergraph
- Preparing to run GraphQL migration or analysis

## What This Command Does

1. **Fetches supergraph schema** from Apollo GraphOS using Rover CLI
2. **Fetches Sephora GraphQL standards** from Confluence
3. **Stores schema** in `$SKILL_ROOT/.cache/supergraph-schema.graphql`
4. **Stores standards** in `~/.claude/agents/_reference/_shared/graphql/standards/`
5. **Validates entity registry** against fetched schema
6. **Reports discrepancies** between registry and actual supergraph
7. **Updates documentation** timestamps

## Prerequisites

**Required for GraphOS:**
- Rover CLI installed (`rover --version`)
- Apollo credentials configured:
  - `APOLLO_KEY` environment variable
  - `APOLLO_GRAPH_REF` environment variable (defaults to `Sephora-Enterprise-Graph@qa`)

**Required for Confluence:**
- **Litellm MCP Server** configured with Confluence access
- `LITELLM_TOKEN` environment variable set
- Access to Sephora Confluence (space `SI`)
- The MCP tool provides:
  - `mcp__litellm__confluence_get_page` - Fetch pages by ID
  - HTML to Markdown conversion
  - Automatic authentication via LITELLM_TOKEN

**Verify setup:**
```bash
# Apollo
rover config whoami

# Litellm MCP
echo $LITELLM_TOKEN  # Should be set
# The tool mcp__litellm__confluence_get_page will be available during execution
```

## Process

### 1. Verify Rover Configuration

```bash
# Check Rover is installed
if ! command -v rover &> /dev/null; then
    echo "❌ Rover CLI not found. Install: https://www.apollographql.com/docs/rover/getting-started"
    exit 1
fi

# Check credentials
if [ -z "$APOLLO_KEY" ]; then
    echo "❌ APOLLO_KEY not set. Configure: rover config auth"
    exit 1
fi

# Check graph reference
GRAPH_REF="${APOLLO_GRAPH_REF:-Sephora-Enterprise-Graph@qa}"
echo "✅ Using graph reference: $GRAPH_REF"
```

### 2. Fetch Supergraph Schema

**IMPORTANT:** Use `rover supergraph fetch` (not `rover graph fetch`) to get federation directives.

```bash
# Fetch supergraph schema with federation directives
echo "Fetching supergraph schema from GraphOS..."
rover supergraph fetch "$GRAPH_REF" > $SKILL_ROOT/.cache/supergraph-schema.graphql

# Check if fetch was successful
if [ $? -eq 0 ]; then
    SCHEMA_SIZE=$(wc -c < $SKILL_ROOT/.cache/supergraph-schema.graphql)
    echo "✅ Supergraph schema fetched successfully ($SCHEMA_SIZE bytes)"
else
    echo "❌ Failed to fetch supergraph schema"
    exit 1
fi
```

**Why `rover supergraph fetch`?**
- `rover graph fetch` returns the API schema (federation directives stripped)
- `rover supergraph fetch` returns the full schema with `@join__type`, `@join__field`, etc.
- Entity extraction requires `@join__type(graph: ..., key: ...)` directives

### 3. Fetch Sephora GraphQL Standards from Confluence

**This step uses Claude Code's MCP integration with Litellm to fetch Confluence pages.**

The command delegates Confluence fetching to the `mcp__litellm__confluence_get_page` MCP tool. This approach:
- Is more secure (uses LITELLM_TOKEN from environment)
- Leverages Claude's native MCP capabilities
- Provides better error handling and rate limiting
- Supports HTML to Markdown conversion

**Confluence Pages to Fetch:**

The configuration file `$SKILL_ROOT/.cache/.confluence-pages.json` defines which pages to sync:

```json
{
  "pages": [
    {
      "id": "514359573",
      "title": "Standard Enums and Standard Scalars",
      "filename": "standard-components.md",
      "description": "Sephora Enterprise approved GraphQL enums and scalars",
      "space": "SI"
    },
    {
      "id": "440196100",
      "title": "Service Error Contract",
      "filename": "error-formatting.md",
      "description": "Sephora GraphQL error response format, context IDs, and error handling standards",
      "space": "SI"
    },
    {
      "id": "600025292",
      "title": "5. Apollo Router Security Integration Architecture Update",
      "filename": "authorization-policies.md",
      "description": "Sephora @policy directive authorization policies and enterprise authorization integration",
      "space": "SI"
    }
  ],
  "metadata": {
    "lastUpdated": "2026-04-02",
    "version": "1.1.0",
    "description": "Confluence pages to sync for GraphQL standards",
    "mcpTool": "mcp__litellm__atlassian-confluence_get_page"
  }
}
```

**Implementation:**

Claude Code should execute the following steps:

1. **Read configuration:**
   ```bash
   cat $SKILL_ROOT/.cache/.confluence-pages.json
   ```

2. **Create standards directory:**
   ```bash
   mkdir -p $SKILL_ROOT/graph_context/standards
   ```

3. **Fetch each page via Litellm MCP:**
   For each page in the configuration:

   a. Call the MCP tool to fetch the page:
   ```
   mcp__litellm__confluence_get_page(
     page_id="514359573",
     expand="body.storage"
   )
   ```

   b. Convert the response to Markdown format (if not already converted by MCP tool)

   c. **Special processing for authorization-policies.md (page 600025292):**
      - Extract **ONLY** Section 7 "Reference: Roles & Policies" table
      - Do NOT include scopes/policies from example code sections (admin, editor, accountant, IsAccountOwner, selfIdentified, c3:agent are examples only)
      - **Production scopes:** Only `client`
      - **Production policies:** Only `recognized2`, `recognized3`, `loggedIn`
      - Split content into two files:
        - `authorization-policies.md` - Scopes & policies reference with usage examples using only production values
        - `subgraph-header-propagation.md` - Header propagation, RouterSecurityFilter Java implementation, security best practices

   d. Save to the standards directory:
   ```bash
   # Save the fetched content
   cat > ~/.claude/agents/_reference/_shared/graphql/standards/standard-components.md << 'EOF'
   [fetched content here]
   EOF
   ```

4. **Report success:**
   ```
   ✅ Fetched: standard-components.md (Standard Enums and Standard Scalars)
   ✅ Fetched: error-formatting.md (Service Error Contract)
   ✅ Fetched: authorization-policies.md (Production scopes & policies only)
   ✅ Created: subgraph-header-propagation.md (Header propagation guide)
   ```

**Error Handling:**

If the MCP tool fails:
- Check that `LITELLM_TOKEN` environment variable is set
- Verify network access to Litellm proxy
- Confirm page ID is valid and accessible
- Fallback to manual download if necessary

**Manual Fallback:**

If MCP integration is not available:
```bash
echo "⚠️  MCP tool not available. Manual download required:"
echo "1. Visit: https://confluence.sephora.com/wiki/spaces/SI/pages/514359573/"
echo "2. Export page as Markdown"
echo "3. Save to: ~/.claude/agents/_reference/_shared/graphql/standards/standard-components.md"
```

### 4. Extract Entity Metadata

Extract entity information from the fetched supergraph.

**IMPORTANT:** The supergraph uses `@join__type(graph: GRAPH_NAME, key: "fieldName")` directives, not simple `@key`. Extract entities by looking for `@join__type` with `key:` parameter.

```bash
# Extract all types with @join__type(key: ...) directive (federation entities)
grep -B1 'join__type.*key:' $SKILL_ROOT/.cache/supergraph-schema.graphql | \
    grep '^type ' | \
    sed 's/type //' | \
    sort -u > /tmp/supergraph-entities.txt

echo "Found $(wc -l < /tmp/supergraph-entities.txt) entities in supergraph"
```

**Entity identification:**
- Entities have `@join__type(graph: GRAPH_NAME, key: "fieldName")` in the supergraph
- The `graph:` parameter identifies the owning service
- Multiple `@join__type` directives indicate the entity is referenced by multiple services

### 5. Extract Entity Ownership and Relationships from Supergraph

Parse the supergraph schema to extract complete entity metadata and automatically populate/update the entity registry:

**For each entity in supergraph, extract:**

1. **Entity ownership** - Which service owns (defines `@key` for) the entity
2. **Key fields** - Extract field names, types, and directives from `@key`
3. **Entity extensions** - Which services extend the entity with additional fields
4. **Entity references** - Which services reference the entity (stub types)
5. **Field relationships** - Fields that reference other entities
6. **Service metadata** - Contact info, URLs from `@contact` directive

**Implementation approach:**

Use GraphQL schema parsing (not regex) to extract:

```typescript
// Pseudo-code for entity extraction logic
interface ExtractedEntity {
  name: string;
  owner: string;              // Service with @key directive
  keyFields: Array<{
    name: string;
    type: string;
    description?: string;
  }>;
  usedBy: string[];           // Services that extend or reference
  extendedBy: string[];       // Services that add fields
  referencedBy: string[];     // Services with stub types
  relationships: Array<{      // Fields pointing to other entities
    field: string;
    entity: string;
    type: "belongsTo" | "hasMany" | "references";
  }>;
}
```

**Parse supergraph for entity data:**

```bash
# Use Read tool to load supergraph schema
# Parse schema to extract:

# 1. Entity ownership (services with @key)
#    Example: type Product @key(fields: "productId") { ... }
#    Owner: Service where @key is defined

# 2. Entity extensions (services adding fields)
#    Example: extend type Product { reviews: [Review!]! }
#    Extended by: review-service

# 3. Entity references (stub types)
#    Example: type Product { productId: ID! }  # No @key, just reference
#    Referenced by: cart-service, order-service

# 4. Relationships between entities
#    Example: type LineItem { product: Product! }
#    Relationship: LineItem belongsTo Product
```

**Auto-populate entity registry fields:**

For each entity found in supergraph:

1. **If entity NOT in registry** → Create new entry:
   ```json
   {
     "name": "Product",
     "owner": "omni-product-service",
     "description": "Product catalog entity",
     "key": {
       "fields": "productId",
       "type": "simple"
     },
     "keyFields": [
       {
         "name": "productId",
         "type": "ID!",
         "description": "Product unique identifier"
       }
     ],
     "usedBy": ["cart-service", "order-service"],
     "domain": "product"
   }
   ```

2. **If entity EXISTS in registry** → Update fields:
   - Update `owner` if changed (flag for review)
   - Update `keyFields` if @key changed
   - Update `usedBy` array with latest service list from `@join__type` directives
   - Preserve existing descriptions, examples, relationships
   - Flag if ownership changed (requires review)

3. **Do NOT generate AI descriptions** - Keep descriptions minimal and factual

**Generate entity relationship map:**

Create visual representation of entity usage:

```markdown
## Entity Relationship Map

### Product (owner: omni-product-service)
- **Extended by:**
  - review-service (adds: reviews, avgRating)
  - inventory-service (adds: inventory, availability)
- **Referenced by:**
  - cart-service (LineItem.product)
  - order-service (OrderLine.product)
  - promotion-service (Offer.applicableProducts)

### Customer (owner: profile-service)
- **Extended by:**
  - loyalty-service (adds: beautyInsiderTier, points)
  - order-service (adds: orders, orderHistory)
- **Referenced by:**
  - cart-service (Cart.customer)
  - review-service (Review.customer)
```

**Output:**

```
📊 Extracting entity ownership and relationships...

Found entities in supergraph:
  ✅ Product (owner: omni-product-service)
     - Extended by: review-service, inventory-service
     - Referenced by: cart-service, order-service, promotion-service

  ✅ Customer (owner: profile-service)
     - Extended by: loyalty-service, order-service
     - Referenced by: cart-service, review-service

  ✅ Sku (owner: omni-product-service)
     - Extended by: inventory-service
     - Referenced by: cart-service, order-service

  🆕 Order (owner: order-service) [NEW - not in registry]
     - Extended by: fulfillment-service
     - Referenced by: notification-service

Registry updates needed:
  - 3 entities validated and up-to-date
  - 1 new entity to add (Order)
  - 0 ownership changes
  - 12 relationship mappings extracted
```

### 6. Validate Entity Registry

Cross-validate entity registry against actual supergraph:

**Read entity registry:**
```bash
cat ~/.claude/agents/_reference/_shared/graphql/entity-registry.json
```

**For each entity in registry:**
1. Check if entity exists in supergraph
2. Verify @key fields match
3. Check for deprecated entities
4. Report new entities in supergraph not in registry

**Validation report format:**
```markdown
## Entity Registry Validation Report

### ✅ Validated Entities (X/Y)
- Product (owner: omni-product) - ✅ Found in supergraph with matching @key
- Customer (owner: customer-profile) - ✅ Found in supergraph with matching @key

### ⚠️ Discrepancies (N)
- Sku: @key mismatch
  - Registry: skuId
  - Supergraph: skuId, storeId (composite key)

### ❌ Missing from Supergraph (N)
- DeprecatedEntity: Listed in registry but not found in supergraph

### 🆕 New in Supergraph (N)
- NewEntity: Found in supergraph but not in registry (owner: TBD)
```

### 7. Update Entity Registry

**Policy:** Registry should include ALL entities with `@key` directives from the supergraph, not just shared entities.

**Automatic updates:**
- Add all new entities found in supergraph
- Update `usedBy` fields for existing entities
- Update `owner` and `keyFields` if changed (flag for review)
- Preserve existing descriptions, examples, and relationships

**Validation report format:**
```markdown
## Entity Registry Update Report

### ✅ Existing Entities Updated (X)
- Product: usedBy updated (3 new services)
- Sku: usedBy updated (2 new services)
- Customer: no changes
- MDMLocation: usedBy updated (1 new service)

### 🆕 New Entities Added (Y)
- Activity (schedule-management-service)
- Appointment (schedule-management-service)
- BrandDetails (browse-graph)
- ... (N more)

### ⚠️ Ownership Changes (Z)
- EntityName: owner changed from old-service to new-service (REVIEW REQUIRED)

### Summary
- Total entities: X
- New entities: Y
- Updated entities: Z
- No changes: W
```

### 8. Update Timestamps

Update last-updated timestamps in graph context files:

```bash
# Update ENTITY-REGISTRY.md footer
CURRENT_DATE=$(date +%Y-%m-%d)
sed -i.bak "s/Last Updated:.*/Last Updated: $CURRENT_DATE/" ~/.claude/agents/_reference/_shared/graphql/entity-registry.md

# Update README.md footer
sed -i.bak "s/Last Updated:.*/Last Updated: $CURRENT_DATE/" ~/.claude/agents/_reference/_shared/graphql/README.md

echo "✅ Updated timestamps to $CURRENT_DATE"
```

### 9. Generate Summary

```markdown
# Graph Context Sync Summary

**Date**: YYYY-MM-DD HH:MM:SS
**Graph Reference**: ${APOLLO_GRAPH_REF}
**Supergraph Schema Size**: XX KB
**Confluence Standards Fetched**: X pages

## Files Updated

### GraphOS
- ✅ $SKILL_ROOT/.cache/supergraph-schema.graphql (fetched)
- ✅ ~/.claude/agents/_reference/_shared/graphql/entity-registry.md (timestamp updated)
- ✅ ~/.claude/agents/_reference/_shared/graphql/README.md (timestamp updated)

### Confluence Standards (via Litellm MCP)
- ✅ ~/.claude/agents/_reference/_shared/graphql/standards/standard-components.md (Standard Enums and Scalars from page 514359573)
- ✅ ~/.claude/agents/_reference/_shared/graphql/standards/error-formatting.md (Service Error Contract from page 440196100)
- ✅ ~/.claude/agents/_reference/_shared/graphql/standards/authorization-policies.md (Apollo Router Security Integration from page 600025292)

## Validation Results
- Total entities in supergraph: XX
- Entities in registry: XX
- Validated matches: XX
- Discrepancies: XX
- New entities: XX

## Next Steps
- [ ] Review validation report
- [ ] Update entity registry if needed
- [ ] Review fetched Confluence standards
- [ ] Run /seph-migrate-to-graphql with latest context
```

## Automated Entity Registry Sync

**OPTIONAL:** If user approves automatic sync:

For each discrepancy:
1. **@key mismatches**: Update registry `key` and `keyFields` to match supergraph
2. **New entities**: Add to registry with owner=TBD, prompt for ownership
3. **Missing entities**: Mark as deprecated in registry with migration note

**Update entity-registry.json:**
```bash
# Use jq to update entity registry
jq '.entities |= map(
  if .name == "EntityName" then
    .key.fields = "newKeyFields" |
    .keyFields = [{"name": "newKeyField", "type": "ID!"}]
  else
    .
  end
)' ~/.claude/agents/_reference/_shared/graphql/entity-registry.json > /tmp/updated-registry.json

mv /tmp/updated-registry.json ~/.claude/agents/_reference/_shared/graphql/entity-registry.json
```

## Error Handling

### Rover Not Installed
```bash
echo "Install Rover CLI:"
echo "  macOS: curl -sSL https://rover.apollo.dev/nix/latest | sh"
echo "  Windows: iwr 'https://rover.apollo.dev/win/latest' | iex"
echo ""
echo "Documentation: https://www.apollographql.com/docs/rover/getting-started"
```

### Missing Credentials
```bash
echo "Configure Apollo credentials:"
echo "  rover config auth"
echo ""
echo "Or set environment variables:"
echo "  export APOLLO_KEY=your-key"
echo "  export APOLLO_GRAPH_REF=Sephora-Enterprise-Graph@qa"
```

### GraphOS Connection Issues
```bash
echo "Check GraphOS connectivity:"
echo "  rover graph fetch $GRAPH_REF --format json"
echo ""
echo "Verify graph exists and you have access"
```

### Litellm MCP Server Not Configured
```bash
echo "Configure Litellm MCP server for Confluence access:"
echo ""
echo "The server should be configured in mcp/litellm.json"
echo ""
echo "Verify configuration:"
echo "  cat mcp/litellm.json"
echo ""
echo "Expected configuration:"
echo '  {'
echo '    "type": "http",'
echo '    "url": "https://litellm.prod.internal.sephora.com/mcp/sse",'
echo '    "headers": {'
echo '      "Authorization": "Bearer ${LITELLM_TOKEN}"'
echo '    }'
echo '  }'
echo ""
echo "Set LITELLM_TOKEN environment variable:"
echo "  export LITELLM_TOKEN=your-token-here"
```

### Litellm MCP Connection Issues
```bash
echo "Verify Litellm MCP server connectivity:"
echo ""
echo "1. Check LITELLM_TOKEN is set:"
echo "   echo \$LITELLM_TOKEN"
echo ""
echo "2. Check network access to Litellm proxy:"
echo "   curl -H \"Authorization: Bearer \$LITELLM_TOKEN\" \\"
echo "        https://litellm.prod.internal.sephora.com/health"
echo ""
echo "3. Verify the mcp__litellm__confluence_get_page tool is available"
echo "   (will be available during command execution)"
echo ""
echo "4. Manual fallback:"
echo "   If MCP is unavailable, manually download Confluence pages:"
echo "   Visit: https://confluence.sephora.com/wiki/spaces/SI/pages/514359573/"
echo "   Export as Markdown and save to: ~/.claude/agents/_reference/_shared/graphql/standards/"
```

## Best Practices

**When to sync:**
- After significant supergraph schema changes
- Before running `/seph-migrate-to-graphql` skill
- Weekly maintenance (scheduled automation)
- When entity ownership changes
- After new subgraph deployments
- When GraphQL standards are updated in Confluence

**What to review:**
- **GraphOS**: New entities, deprecated entities, key field changes, ownership transfers
- **Confluence**: Updated naming conventions, new entity patterns, security guidance
- **Entity Registry**: Validate all entities exist in supergraph (not target state)

## Output Location

All files stored in `$SKILL_ROOT/graph_context/`:
```
$SKILL_ROOT/graph_context/
├── supergraph-schema.graphql            # Fetched from GraphOS (updated with federation directives)
├── entity-registry.json                  # Entity ownership data (validated)
├── ENTITY-REGISTRY.md                   # Human-readable docs (timestamp updated)
├── README.md                             # Usage guide (timestamp updated)
└── standards/                            # Sephora GraphQL standards from Confluence
    ├── standard-components.md            # Standard Enums and Scalars (page 514359573)
    ├── error-formatting.md               # Service Error Contract - error response format, context IDs (page 440196100)
    ├── authorization-policies.md         # Production scopes & policies reference (page 600025292 - Section 7 only)
    └── subgraph-header-propagation.md    # Header propagation & RouterSecurityFilter implementation (page 600025292 - Sections 5-6)
```

**.gitignore recommendations:**
```
$SKILL_ROOT/.cache/supergraph-schema.graphql   # Regenerated from GraphOS
~/.claude/agents/_reference/_shared/graphql/standards/*.md              # Regenerated from Confluence
```

## Example Usage

**Basic sync (with validation):**
```
/graphql:sync-graph-context
```

**Output:**
```
✅ Fetching supergraph schema from GraphOS...
✅ Supergraph schema fetched successfully (710 KB with federation directives)
✅ Found 33+ entities in supergraph

📄 Fetching Sephora GraphQL standards from Confluence via Litellm MCP...
  Reading configuration from $SKILL_ROOT/.cache/.confluence-pages.json
  Found 3 page(s) to sync

  Fetching page ID 514359573 via mcp__litellm__atlassian-confluence_get_page...
  ✅ Saved: standard-components.md (Standard Enums and Standard Scalars)

  Fetching page ID 440196100 via mcp__litellm__atlassian-confluence_get_page...
  ✅ Saved: error-formatting.md (Service Error Contract)

  Fetching page ID 600025292 via mcp__litellm__atlassian-confluence_get_page...
  ✅ Saved: authorization-policies.md (Production scopes & policies - Section 7 only)
  ✅ Created: subgraph-header-propagation.md (Header propagation & RouterSecurityFilter)

✅ Confluence standards fetched (3 pages → 4 files)

Entity Registry Validation:
  ✅ 4 core entities validated (Product, Sku, Customer, MDMLocation)
  ✅ All entities in registry exist in supergraph

📊 Validation report generated
⏰ Timestamps updated to 2026-03-09
```

## Integration with Skills

This command prepares graph context for:
- `/seph-migrate-to-graphql` - Uses supergraph and entity registry for migrations
- `/analyze-proposal` - Validates proposals against current supergraph
- `/validate-standard-components` - Checks against latest supergraph standards

## Automation

**GitHub Action Example:**
```yaml
name: Sync Graph Context
on:
  schedule:
    - cron: '0 0 * * 0'  # Weekly on Sunday
  workflow_dispatch:

jobs:
  sync:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3

      - name: Install Rover
        run: curl -sSL https://rover.apollo.dev/nix/latest | sh

      - name: Install pandoc (optional)
        run: sudo apt-get install -y pandoc

      - name: Sync Graph Context
        env:
          APOLLO_KEY: ${{ secrets.APOLLO_KEY }}
          APOLLO_GRAPH_REF: Sephora-Enterprise-Graph@qa
          CONFLUENCE_TOKEN: ${{ secrets.CONFLUENCE_TOKEN }}
          CONFLUENCE_EMAIL: ${{ secrets.CONFLUENCE_EMAIL }}
          CONFLUENCE_BASE_URL: https://sephora.atlassian.net
          CONFLUENCE_GRAPHQL_SPACE: GRAPHQL
        run: |
          # Run Claude Code with sync command
          claude /graphql:sync-graph-context

      - name: Commit updated files
        run: |
          git config user.name "GraphQL Sync Bot"
          git config user.email "graphql-bot@sephora.com"
          git add $SKILL_ROOT/graph_context/
          git commit -m "chore(graphql): sync graph context from GraphOS and Confluence" || echo "No changes"
          git push
```

## Validation Rules

**Entity Registry must have:**
- All entities with `@key` in supergraph
- Correct owner service for each entity
- Matching key field definitions
- No duplicate entity names

**Supergraph schema must:**
- Be valid GraphQL schema
- Contain Federation 2 directives
- Have @contact directive
- Compose successfully with all subgraphs

## Notes

- Supergraph schema is the source of truth for entity existence
- Entity registry is the source of truth for ownership
- Always validate registry after supergraph updates
- Keep both files in sync to prevent migration errors
- Document any manual registry changes with rationale
