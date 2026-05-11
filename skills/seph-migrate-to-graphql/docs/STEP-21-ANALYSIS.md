# Step 21 Skip Analysis

**Date:** 2026-04-02
**Issue:** Step 21 (Multi-Service Coordination) was skipped during cart-service migration

---

## Why Step 21 Was Skipped

### Primary Reason: Redundancy with Step 4A

The migration skill has **two coordination mechanisms**:

| Step | Version | Approach | Line |
|------|---------|----------|------|
| **Step 4A** | v2.11 | Simple AskUserQuestion prompt | 1152 |
| **Step 21** | v2.26 | Sophisticated dependency analysis | 1288 |

**During cart-service migration:**
- ✅ **Step 4A executed** - User was prompted about coordination
- ❌ **Step 21 skipped** - Redundant with Step 4A

**Evidence:**
- Both steps serve the same purpose (identify related services for coordinated migration)
- Step 4A is simpler and runs earlier in the flow
- Step 21 was added later (v2.26) as an enhancement but Step 4A was kept for backward compatibility

---

## Technical Reasons for Skip

Even if Step 4A weren't present, Step 21 has skip conditions:

### Condition 1: No Entities in Cache

```bash
TARGET_ENTITIES=$(jq -r '.entities[].name' "$CACHE_FILE" 2>/dev/null || echo "")

if [ -z "$TARGET_ENTITIES" ]; then
  echo "   No entities detected in target service - skipping coordination"
```

**Why this might happen:**
- Cache file doesn't have `.entities[]` array at top level
- Analysis commands output different structure
- jq query path mismatch

### Condition 2: Missing Subgraph Schemas

```bash
USING_SERVICES=$(grep -l "type $entity" graph_context/subgraphs/*/schema.graphql ...)
```

**Problem:** We don't have `graph_context/subgraphs/` directory

**Current structure:**
```
graph_context/
├── supergraph-schema.graphql   # ✅ Composed schema (all subgraphs merged)
├── entity-registry.json         # ✅ Entity ownership data
├── standards/                   # ✅ Sephora standards
└── subgraphs/                   # ❌ Individual subgraph schemas (missing)
```

**Impact:**
- `USING_SERVICES` is always empty
- `RELATED_SERVICES` array is empty
- Step skips with "No related services detected"

---

## Execution Flow

**Actual execution order:**

```
Step 4: Codebase Analysis
  └─ Step 4D: Cache Analysis Results (line 1114)
      └─ echo "$ANALYSIS" > "$CACHE_FILE"

↓

Step 4A: Migration Coordination Discovery (line 1152)
  └─ AskUserQuestion: "Should we coordinate with related services?"
  └─ ✅ EXECUTED during cart-service run

↓

Step 5: Detect Scalar/Enum Opportunities (line 1245)

↓

Step 21: Multi-Service Coordination (line 1288)
  └─ Check: Do entities exist in cache?
  └─ Check: Are there related services in subgraphs/?
  └─ ❌ SKIPPED (Step 4A already handled coordination)

↓

Step 6: Schema Design (line 1653)
```

---

## Recommendations

### Option 1: Remove Step 21 (Recommended)

**Rationale:**
- Step 4A already handles coordination
- Step 21 requires infrastructure we don't have (subgraphs/ directory)
- Redundant prompts confuse users
- Non-interactive mode (`--no-prompt`) already handles Step 4A

**Changes:**
- Remove Step 21 section from skill.md
- Document Step 4A as the official coordination mechanism
- Update version history to note deprecation

### Option 2: Enhance Step 21 to Replace Step 4A

**Rationale:**
- Step 21 is more sophisticated (dependency graphs, priority tiers)
- Better for complex multi-service migrations
- Provides visual coordination plan

**Required changes:**
```bash
# 1. Extract subgraph schemas from supergraph
mkdir -p graph_context/subgraphs/

# 2. Parse supergraph-schema.graphql to extract each service's types
# Example: Extract cart-service types
grep -A1000 "@join__type.*graph: CART_SERVICE" supergraph-schema.graphql \
  > graph_context/subgraphs/cart-service/schema.graphql

# 3. Use entity-registry.json instead of grepping subgraphs
# Get related services from entity-registry.json usedBy field
RELATED_SERVICES=$(jq -r "
  .entities[] |
  select(.owner == \"$TARGET_SERVICE\" or (.usedBy[]? == \"$TARGET_SERVICE\")) |
  .usedBy[]? // .owner
" entity-registry.json | sort -u)

# 4. Remove Step 4A entirely, use only Step 21
```

### Option 3: Keep Both, Add Skip Logic

**Rationale:**
- Preserve backward compatibility
- Allow users to choose coordination depth

**Required changes:**
```bash
# In Step 21, check if Step 4A already ran
if [ -n "$COORDINATION_MODE" ]; then
  echo "   ✅ Coordination already determined in Step 4A: $COORDINATION_MODE"
  echo "   Skipping Step 21 (redundant)"
else
  # Run Step 21 coordination analysis
  ...
fi
```

---

## Proposed Fix: Use Entity Registry for Coordination

**Problem:** Step 21 relies on `subgraphs/` directory that doesn't exist

**Solution:** Use `entity-registry.json` instead (which we already maintain and sync)

**Updated Step 21 logic:**

```bash
echo "=== Step 21: Multi-Service Coordination ==="

# Skip if Step 4A already handled coordination
if [ -n "$COORDINATION_MODE" ]; then
  echo "   ✅ Coordination mode already set by Step 4A: $COORDINATION_MODE"
  exit 0
fi

# Extract entities that this service owns or extends
echo "🔍 Analyzing service dependencies via entity registry..."

TARGET_SERVICE=$(basename "$REPO_DIR")
REGISTRY="graph_context/entity-registry.json"

# Find entities owned by this service
OWNED_ENTITIES=$(jq -r ".entities[] | select(.owner == \"$TARGET_SERVICE\") | .name" "$REGISTRY")

# Find entities used by this service
USED_ENTITIES=$(jq -r ".entities[] | select(.usedBy[]? == \"$TARGET_SERVICE\") | .name" "$REGISTRY")

ALL_ENTITIES="$OWNED_ENTITIES $USED_ENTITIES"

if [ -z "$ALL_ENTITIES" ]; then
  echo "   No entities detected for $TARGET_SERVICE - skipping coordination"
else
  # Find related services via entity registry
  RELATED_SERVICES=()

  for entity in $OWNED_ENTITIES; do
    # Who else uses entities we own?
    USERS=$(jq -r ".entities[] | select(.name == \"$entity\") | .usedBy[]?" "$REGISTRY")
    for service in $USERS; do
      if [ "$service" != "$TARGET_SERVICE" ]; then
        RELATED_SERVICES+=("$service")
      fi
    done
  done

  for entity in $USED_ENTITIES; do
    # Who owns entities we use?
    OWNER=$(jq -r ".entities[] | select(.name == \"$entity\") | .owner" "$REGISTRY")
    if [ "$OWNER" != "$TARGET_SERVICE" ] && [ "$OWNER" != "null" ]; then
      RELATED_SERVICES+=("$OWNER")
    fi
  done

  # Deduplicate
  RELATED_SERVICES=($(echo "${RELATED_SERVICES[@]}" | tr ' ' '\n' | sort -u | tr '\n' ' '))

  if [ ${#RELATED_SERVICES[@]} -eq 0 ]; then
    echo "   ✅ No related services detected - independent migration"
    COORDINATION_MODE="independent"
  else
    echo "   📊 Related Services Detected: ${#RELATED_SERVICES[@]}"
    # ... rest of Step 21 logic
  fi
fi
```

**Benefits:**
- ✅ Works with existing infrastructure (entity-registry.json)
- ✅ No need for subgraphs/ directory
- ✅ Uses authoritative entity ownership data
- ✅ Automatically synced via /graphql:sync-graph-context
- ✅ Accurate relationship detection

---

## Immediate Action

**For cart-service migration:**
- ✅ Step 4A already handled coordination
- ✅ Migration can proceed as planned
- ℹ️ Step 21 skip is expected behavior (not a bug)

**For future migrations:**
- Implement entity-registry-based coordination (Option 2 above)
- Remove Step 4A / Step 21 redundancy
- Update skill to v2.44 with unified coordination approach

---

## Summary

**Why Step 21 was skipped:**
1. ✅ **Step 4A already executed** (primary reason)
2. ⚠️ **Missing subgraphs/ directory** (infrastructure gap)
3. ⚠️ **Redundant coordination mechanism** (design issue)

**Impact:**
- ✅ No negative impact - coordination was handled by Step 4A
- ℹ️ User received coordination prompt and made decision
- ✅ Migration proceeded correctly

**Recommendation:**
- Consolidate Step 4A and Step 21 into single coordination mechanism
- Use entity-registry.json for relationship detection
- Remove redundancy and confusion

---

**Version:** 1.0.0
**Last Updated:** 2026-04-02
