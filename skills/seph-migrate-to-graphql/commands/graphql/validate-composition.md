---
description: Validate GraphQL schema composition with supergraph using Rover CLI (Stage 4)
model: opus
allowed-tools: [Read, Write, Grep, Glob, Bash, AskUserQuestion]
---

## Path Resolution

Set `SKILL_ROOT` to the absolute path of the `seph-migrate-to-graphql` skill directory (grandparent of this command file). You know the absolute path of this file — go up two levels.

```bash
export SKILL_ROOT="<absolute-path-two-levels-up-from-this-command-file>"
```


# Federation Composition Validation (Stage 4)

Validate that a GraphQL subgraph schema composes successfully with the existing supergraph using Apollo Rover CLI.

## Purpose

Execute composition validation from the seph-migrate-to-graphql pipeline (Stage 4): Composition Validation.

**When to use:**
- Validate a new or modified GraphQL schema composes with supergraph
- Pre-deployment composition verification
- Check for schema conflicts or breaking changes
- Validate entity key compatibility
- Ensure shared field compatibility (@shareable)

**Standalone usage:**
```bash
# Validate schema composition
/graphql:validate-composition schema.graphql --service-name product-service

# With custom graph reference
/graphql:validate-composition schema.graphql --service-name product-service --graph my-graph@main
```

**From skill:** Called automatically by `/seph-migrate-to-graphql` at Stage 4

## Input Requirements

**Required:**
- Path to GraphQL schema file (`.graphql` or `.gql`)
  - Provided as argument: `/graphql:validate-composition schema.graphql`
  - Or detected in current directory
- Service name for the subgraph
  - Provided via `--service-name` flag
  - Or auto-detected from directory name

**Optional:**
- Graph reference (defaults to graph from context or prompts user)
- Output directory for validation report (defaults to current directory)
- Supergraph config path (defaults to `$SKILL_ROOT/.cache/supergraph-config.yaml`)

## Validation Process

### 1. Detect Service Name

**Auto-detection logic:**
```bash
# Try to detect service name from directory
SERVICE_DIR=$(basename "$(pwd)")

# Clean up common suffixes
SERVICE_NAME=$(echo "$SERVICE_DIR" | sed -E 's/-(service|api|graphql)$//' | sed 's/_/-/g')

# Examples:
# product-service → product-service
# product-graphql-migration → product
# cart_service → cart-service

# Prompt if unclear
if [ -z "$SERVICE_NAME" ]; then
  echo "Enter service name for this subgraph (used in composition):"
  read SERVICE_NAME
fi
```

### 2. Create Temporary Composition Environment

**Setup test directory:**
```bash
# Create isolated test environment
TEMP_DIR=$(mktemp -d -t composition-test-XXXXXX)
cd "$TEMP_DIR"

echo "🔧 Created composition test environment: $TEMP_DIR"

# Copy schema to test
cp "$SCHEMA_PATH" ./schema.graphql

# Verify schema is valid GraphQL
if ! grep -q "type Query\|type Mutation\|extend schema" schema.graphql; then
  echo "❌ Invalid GraphQL schema - no Query or Mutation types found"
  exit 1
fi
```

### 3. Generate Supergraph Configuration

**Two composition modes:**

#### Mode A: Rover Subgraph Check (Preferred)

Uses existing graph in Apollo Studio to validate composition.

```bash
# Requires: APOLLO_KEY and graph reference
GRAPH_REF="${GRAPH_REF:-sephora-supergraph@main}"

echo "📡 Validating composition against $GRAPH_REF..."

# Run rover subgraph check
rover subgraph check "$GRAPH_REF" \
  --name "$SERVICE_NAME" \
  --schema schema.graphql \
  > check-output.txt 2> check-errors.txt

CHECK_EXIT_CODE=$?

# Parse results
if [ $CHECK_EXIT_CODE -eq 0 ]; then
  COMPOSITION_STATUS="PASS"
  echo "✅ Composition check PASSED"
elif grep -qi "breaking" check-errors.txt; then
  COMPOSITION_STATUS="BREAKING_CHANGES"
  echo "⚠️  Composition has BREAKING CHANGES"
else
  COMPOSITION_STATUS="FAIL"
  echo "❌ Composition check FAILED"
fi
```

**Benefits of Mode A:**
- Validates against actual production supergraph
- Detects breaking changes for existing clients
- Shows operation check results (which queries would break)
- Provides GraphOS Studio link for detailed analysis

**Requirements:**
- APOLLO_KEY environment variable
- Graph already published to Apollo Studio
- Rover CLI installed

#### Mode B: Local Composition (Fallback)

Composes locally using supergraph config file.

```bash
# Load existing subgraphs from context
SUPERGRAPH_CONFIG="$SKILL_ROOT/.cache/supergraph-config.yaml"

if [ ! -f "$SUPERGRAPH_CONFIG" ]; then
  echo "⚠️  Supergraph config not found, generating from entity registry..."

  # Generate config from entity registry
  cat > supergraph.yaml <<EOF
federation_version: =2.9
subgraphs:
  $SERVICE_NAME:
    routing_url: http://localhost:4000/graphql
    schema:
      file: ./schema.graphql
EOF

  # Add existing services from entity registry
  jq -r '.entities[].owner' ~/.claude/agents/_reference/_shared/graphql/entity-registry.json | \
    sort -u | \
    while read -r owner; do
      if [ "$owner" != "$SERVICE_NAME" ]; then
        cat >> supergraph.yaml <<EOF
  $owner:
    routing_url: http://${owner}:4000/graphql
    schema:
      file: placeholder
EOF
      fi
    done
else
  # Use existing config and inject new service
  cp "$SUPERGRAPH_CONFIG" supergraph.yaml

  # Add new service to config
  cat >> supergraph.yaml <<EOF
  $SERVICE_NAME:
    routing_url: http://localhost:4000/graphql
    schema:
      file: ./schema.graphql
EOF
fi

# Run local composition
rover supergraph compose --config supergraph.yaml \
  > composed.graphql 2> composition-errors.log

COMPOSE_EXIT_CODE=$?
```

**Benefits of Mode B:**
- Works offline or without Apollo Studio access
- Useful for initial schema development
- Fast feedback loop during development

**Limitations:**
- Doesn't detect breaking changes (no operation checks)
- Requires supergraph config or entity registry
- May use stale schemas for existing services

### 4. Parse Composition Results

**Exit code meanings:**
```bash
# rover subgraph check exit codes:
# 0 = Success (no breaking changes)
# 1 = Composition failed (schema errors)
# 2 = Breaking changes detected (but composes)

case $CHECK_EXIT_CODE in
  0)
    COMPOSITION_STATUS="PASS"
    BREAKING_CHANGES=false
    ;;
  1)
    COMPOSITION_STATUS="FAIL"
    BREAKING_CHANGES=false
    ;;
  2)
    COMPOSITION_STATUS="WARN"
    BREAKING_CHANGES=true
    ;;
esac
```

**Extract error details:**
```bash
# Parse composition errors
COMPOSITION_ERRORS=$(grep -E "error|ERROR" composition-errors.log || echo "None")

# Parse warnings
COMPOSITION_WARNINGS=$(grep -E "warn|WARN" composition-errors.log || echo "None")

# Count issues
ERROR_COUNT=$(echo "$COMPOSITION_ERRORS" | grep -c "error" || echo "0")
WARNING_COUNT=$(echo "$COMPOSITION_WARNINGS" | grep -c "warn" || echo "0")

# Extract breaking changes (if using rover subgraph check)
if [ "$BREAKING_CHANGES" = true ]; then
  BREAKING_DETAILS=$(grep -A 5 "BREAKING" check-output.txt || echo "See full output for details")
fi
```

### 5. Validate Entity Keys

**Check entity key compatibility:**
```bash
# Extract entities from new schema
NEW_ENTITIES=$(grep -oP 'type \K\w+(?=.*@key)' schema.graphql)

# Load entity registry
ENTITY_REGISTRY="~/.claude/agents/_reference/_shared/graphql/entity-registry.json"

# Validate each entity
echo "🔍 Validating entity keys..."
KEY_CONFLICTS=()

for entity in $NEW_ENTITIES; do
  # Check if entity exists in registry
  REGISTRY_OWNER=$(jq -r ".entities[] | select(.name == \"$entity\") | .owner" "$ENTITY_REGISTRY")

  if [ -n "$REGISTRY_OWNER" ] && [ "$REGISTRY_OWNER" != "$SERVICE_NAME" ]; then
    # Entity owned by different service - check if we're extending
    SCHEMA_KEY=$(grep -A 1 "type $entity" schema.graphql | grep -oP '@key\(fields: "\K[^"]+')
    REGISTRY_KEY=$(jq -r ".entities[] | select(.name == \"$entity\") | .keys[0]" "$ENTITY_REGISTRY")

    if [ "$SCHEMA_KEY" != "$REGISTRY_KEY" ]; then
      KEY_CONFLICTS+=("$entity: Schema uses key '$SCHEMA_KEY' but registry shows '$REGISTRY_KEY' (owned by $REGISTRY_OWNER)")
    fi
  fi
done

if [ ${#KEY_CONFLICTS[@]} -gt 0 ]; then
  echo "⚠️  Entity key conflicts detected:"
  printf '%s\n' "${KEY_CONFLICTS[@]}"
fi
```

### 6. Validate Shared Fields

**Check @shareable directive usage:**
```bash
# Find shared fields (fields implemented by multiple subgraphs)
echo "🔍 Validating shared fields..."

SHARED_FIELD_ISSUES=()

# Extract fields without @shareable that might be shared
grep -B 1 '^  \w\+:' schema.graphql | \
  grep -v '@shareable' | \
  grep -v '@key' | \
  grep -oP '^\s+\K\w+(?=:)' | \
  while read -r field; do
    # Check if this field exists in supergraph on same type
    # (requires composed supergraph)
    if [ -f "composed.graphql" ]; then
      if grep -q "$field:" composed.graphql; then
        SHARED_FIELD_ISSUES+=("Field '$field' may be shared but missing @shareable directive")
      fi
    fi
  done

if [ ${#SHARED_FIELD_ISSUES[@]} -gt 0 ]; then
  echo "⚠️  Potential shared field issues:"
  printf '%s\n' "${SHARED_FIELD_ISSUES[@]}"
fi
```

### 7. Generate Validation Report

**COMPOSITION-VALIDATION-REPORT.md:**

```markdown
# Federation Composition Validation Report

**Schema**: schema.graphql
**Service Name**: {{SERVICE_NAME}}
**Graph Reference**: {{GRAPH_REF}}
**Validation Mode**: {{MODE}} (rover subgraph check / local compose)
**Generated**: {{TIMESTAMP}}
**Rover Version**: {{ROVER_VERSION}}

---

## Executive Summary

**Status**: {{COMPOSITION_STATUS}}

- 🔴 **Errors**: {{ERROR_COUNT}}
- 🟡 **Warnings**: {{WARNING_COUNT}}
- 🔵 **Breaking Changes**: {{BREAKING_CHANGES_COUNT}}
- ✅ **Entity Key Conflicts**: {{KEY_CONFLICT_COUNT}}
- ⚠️  **Shared Field Issues**: {{SHARED_FIELD_ISSUE_COUNT}}

**Overall Grade**: {{GRADE}} (PASS / WARN / FAIL)

**Deployment Recommendation**:
{{if PASS}}✅ Safe to deploy - no issues detected{{/if}}
{{if WARN}}⚠️  Review warnings and breaking changes before deployment{{/if}}
{{if FAIL}}❌ DO NOT DEPLOY - fix composition errors first{{/if}}

---

## Composition Results

### Status: {{COMPOSITION_STATUS}}

**Federation Version**: 2.9
**Composition Mode**: {{MODE}}
**Subgraphs Tested**: {{SERVICE_NAME}} + {{EXISTING_SUBGRAPH_COUNT}} existing subgraphs

{{if MODE == "rover subgraph check"}}
**GraphOS Studio Link**: https://studio.apollographql.com/graph/{{GRAPH_ID}}/checks/{{CHECK_ID}}
{{/if}}

**Composition Command**:
```bash
{{if MODE == "rover subgraph check"}}
rover subgraph check {{GRAPH_REF}} \
  --name {{SERVICE_NAME}} \
  --schema schema.graphql
{{else}}
rover supergraph compose --config supergraph.yaml
{{/if}}
```

---

## 🔴 Composition Errors ({{ERROR_COUNT}})

{{if ERROR_COUNT > 0}}
### Critical Issues - MUST FIX

{{COMPOSITION_ERRORS}}

**Common Error Patterns**:

1. **Invalid @key fields**
   - Error: `@key references field that doesn't exist`
   - Fix: Ensure all fields in @key directive are defined in type

2. **Type conflicts**
   - Error: `Field type mismatch between subgraphs`
   - Fix: Ensure field types match exactly across subgraphs

3. **Missing required directives**
   - Error: `Entity missing @key directive`
   - Fix: Add @key to all entity types

4. **Federation 1.x syntax**
   - Error: `@external directive not allowed in Federation 2`
   - Fix: Remove @external, use type extension syntax

{{else}}
✅ No composition errors detected
{{/if}}

---

## 🟡 Composition Warnings ({{WARNING_COUNT}})

{{if WARNING_COUNT > 0}}
### Non-Blocking Issues - SHOULD REVIEW

{{COMPOSITION_WARNINGS}}

**Common Warning Patterns**:

1. **Unused types**
   - Warning: `Type defined but never used`
   - Impact: Schema bloat, may confuse developers
   - Fix: Remove unused types or document why they exist

2. **Deprecated fields**
   - Warning: `Field marked @deprecated`
   - Impact: Client may still be using deprecated fields
   - Fix: Plan migration timeline, communicate to clients

3. **Performance hints**
   - Warning: `Consider adding @shareable to frequently accessed fields`
   - Impact: Potential performance optimization opportunity
   - Fix: Evaluate if field should be @shareable

{{else}}
✅ No composition warnings detected
{{/if}}

---

## 🔵 Breaking Changes ({{BREAKING_CHANGES_COUNT}})

{{if BREAKING_CHANGES}}
### Changes That May Break Existing Clients

**⚠️  BREAKING CHANGES DETECTED**

These changes will cause existing GraphQL operations to fail:

{{BREAKING_DETAILS}}

**Affected Operations**:
- {{BREAKING_OPERATION_COUNT}} queries/mutations would break
- {{AFFECTED_CLIENT_COUNT}} unique client IDs affected

**Mitigation Strategies**:

1. **Coordinate with client teams** - Notify teams before deployment
2. **Use schema contracts** - Exclude breaking changes for specific clients
3. **Version the API** - Use @deprecated and maintain old fields temporarily
4. **Staged rollout** - Deploy to staging first, validate client updates

**Deployment Checklist**:
- [ ] Client teams notified of breaking changes
- [ ] Client code updated to handle changes
- [ ] Backward compatibility layer added (if needed)
- [ ] Staged rollout plan approved
- [ ] Rollback plan documented

{{else}}
✅ No breaking changes detected
{{/if}}

---

## 🔍 Entity Key Validation

{{if KEY_CONFLICTS}}
### Entity Key Conflicts Detected

{{for conflict in KEY_CONFLICTS}}
#### {{conflict.entity}}
- **Schema key**: `{{conflict.schema_key}}`
- **Registry key**: `{{conflict.registry_key}}`
- **Owned by**: {{conflict.owner}}
- **Impact**: HIGH - Entity resolution will fail
- **Fix**: Update schema to use registry key: `@key(fields: "{{conflict.registry_key}}")`

{{/for}}

**Total Conflicts**: {{KEY_CONFLICT_COUNT}}

{{else}}
✅ All entity keys match registry definitions
{{/if}}

**Validated Entities**:
{{for entity in VALIDATED_ENTITIES}}
- ✅ **{{entity.name}}**: @key(fields: "{{entity.key}}") - Matches registry
{{/for}}

---

## 🔗 Shared Field Validation

{{if SHARED_FIELD_ISSUES}}
### Potential Shared Field Issues

Fields that may need @shareable directive:

{{for issue in SHARED_FIELD_ISSUES}}
- ⚠️  **{{issue.field}}** ({{issue.type}})
  - Present in multiple subgraphs
  - Missing @shareable directive
  - May cause composition conflict
  - **Fix**: Add `@shareable` if field is intentionally duplicated

{{/for}}

**Total Issues**: {{SHARED_FIELD_ISSUE_COUNT}}

**@shareable Usage**:
- Required when: Same field implemented by multiple subgraphs
- Not required when: Field only in one subgraph
- Federation 2.x: Must be explicit (no auto-sharing)

{{else}}
✅ No shared field issues detected
{{/if}}

---

## Supergraph Integration

**Existing Subgraphs** ({{EXISTING_SUBGRAPH_COUNT}}):
{{for subgraph in EXISTING_SUBGRAPHS}}
- {{subgraph.name}} ({{subgraph.entity_count}} entities)
{{/for}}

**New Subgraph**:
- **{{SERVICE_NAME}}** ({{NEW_ENTITY_COUNT}} entities, {{NEW_QUERY_COUNT}} queries, {{NEW_MUTATION_COUNT}} mutations)

**Entity Interactions**:
{{for interaction in ENTITY_INTERACTIONS}}
- {{interaction.entity}}: {{SERVICE_NAME}} {{interaction.role}} ({{interaction.owner}} owns)
{{/for}}

**Cross-Service Dependencies**:
{{for dependency in DEPENDENCIES}}
- {{SERVICE_NAME}} → {{dependency.target_service}} (via {{dependency.entity}})
{{/for}}

---

## Composed Supergraph Statistics

{{if MODE == "local compose"}}
**Composed Schema**:
- Total Types: {{COMPOSED_TYPE_COUNT}}
- Total Queries: {{COMPOSED_QUERY_COUNT}}
- Total Mutations: {{COMPOSED_MUTATION_COUNT}}
- Total Entities: {{COMPOSED_ENTITY_COUNT}}
- Schema Size: {{COMPOSED_SCHEMA_SIZE}} KB

**Composition Performance**:
- Composition Time: {{COMPOSE_TIME}} ms
- Schema Validation: {{VALIDATE_TIME}} ms
{{/if}}

---

## Validation Checklist

**Pre-Deployment Validation**:

{{if COMPOSITION_STATUS == "PASS"}}
- [x] Schema composes successfully
{{else}}
- [ ] Schema composes successfully ❌
{{/if}}

{{if ERROR_COUNT == 0}}
- [x] No composition errors
{{else}}
- [ ] No composition errors ❌
{{/if}}

{{if BREAKING_CHANGES_COUNT == 0}}
- [x] No breaking changes
{{else}}
- [ ] No breaking changes ⚠️
{{/if}}

{{if KEY_CONFLICT_COUNT == 0}}
- [x] Entity keys match registry
{{else}}
- [ ] Entity keys match registry ❌
{{/if}}

{{if SHARED_FIELD_ISSUE_COUNT == 0}}
- [x] Shared fields properly marked
{{else}}
- [ ] Shared fields properly marked ⚠️
{{/if}}

- [ ] Manual testing completed
- [ ] Performance testing completed
- [ ] Security review completed
- [ ] Documentation updated

---

## Next Steps

{{if COMPOSITION_STATUS == "FAIL"}}
### 🔴 BLOCKED - Fix Critical Issues

1. **Fix composition errors** ({{ERROR_COUNT}} errors)
   - Review error details above
   - Update schema to resolve conflicts
   - Re-run composition validation

2. **Resolve entity key conflicts** ({{KEY_CONFLICT_COUNT}} conflicts)
   - Update @key directives to match registry
   - Coordinate with entity owners if needed

3. **Re-validate** after fixes:
   ```bash
   /graphql:validate-composition schema.graphql --service-name {{SERVICE_NAME}}
   ```

{{else if COMPOSITION_STATUS == "WARN"}}
### ⚠️  REVIEW REQUIRED - Address Warnings

1. **Review breaking changes** ({{BREAKING_CHANGES_COUNT}} changes)
   - Coordinate with affected client teams
   - Plan migration strategy
   - Update client code or add compatibility layer

2. **Address warnings** ({{WARNING_COUNT}} warnings)
   - Review warning details above
   - Fix high-priority issues
   - Document decisions for deferred items

3. **Validate in staging environment**:
   - Deploy to staging
   - Run client integration tests
   - Monitor for unexpected issues

4. **Proceed to deployment** after review

{{else}}
### ✅ READY FOR DEPLOYMENT

1. **Run federation tests**:
   ```bash
   /graphql:generate-federation-tests schema.graphql
   npm test -- __tests__/federation
   ```

2. **Deploy to staging**:
   - Publish schema to staging graph
   - Run integration tests
   - Validate with real clients

3. **Production deployment**:
   - Publish schema to production graph
   - Monitor composition health
   - Watch for runtime errors

4. **Post-deployment validation**:
   - Verify entity resolution working
   - Check GraphOS Studio metrics
   - Monitor error rates

{{/if}}

---

## Debugging Information

**Environment**:
- Rover Version: {{ROVER_VERSION}}
- Federation Version: 2.9
- Node.js Version: {{NODE_VERSION}}
- Working Directory: {{WORKING_DIR}}
- Temp Directory: {{TEMP_DIR}}

**Files Generated**:
- `schema.graphql` - Input schema
{{if MODE == "local compose"}}
- `supergraph.yaml` - Composition config
- `composed.graphql` - Composed supergraph
{{/if}}
- `composition-errors.log` - Error output
- `COMPOSITION-VALIDATION-REPORT.md` - This report

**Command Output**:
```
{{FULL_OUTPUT}}
```

**Error Log**:
```
{{ERROR_LOG}}
```

---

## References

- [Apollo Federation Documentation](https://www.apollographql.com/docs/federation/)
- [Rover CLI Documentation](https://www.apollographql.com/docs/rover/)
- [Entity Registry](~/.claude/agents/_reference/_shared/graphql/entity-registry.json)
- [Supergraph Schema]($SKILL_ROOT/.cache/supergraph-schema.graphql)
- [Sephora GraphQL Standards](~/.claude/agents/_reference/_shared/graphql/standards/)

---

**Report Generated**: {{TIMESTAMP}}
**Validation Command**: `/graphql:validate-composition`
```

## Output Files

**Generated artifacts:**
```
composition-validation/
├── schema.graphql                      # Copy of input schema
├── supergraph.yaml                     # Composition config (Mode B)
├── composed.graphql                    # Composed supergraph (Mode B)
├── composition-errors.log              # Raw error output
├── check-output.txt                    # Rover check output (Mode A)
├── COMPOSITION-VALIDATION-REPORT.md    # Comprehensive report
└── validation-summary.json             # Machine-readable summary
```

**validation-summary.json:**
```json
{
  "status": "PASS",
  "timestamp": "2026-03-31T15:30:00Z",
  "serviceName": "product-service",
  "graphRef": "sephora-supergraph@main",
  "mode": "rover subgraph check",
  "errors": 0,
  "warnings": 2,
  "breakingChanges": 0,
  "entityKeyConflicts": 0,
  "sharedFieldIssues": 1,
  "deploymentRecommendation": "SAFE",
  "checkUrl": "https://studio.apollographql.com/graph/sephora-supergraph/checks/abc123"
}
```

## Example Usage

**Standalone validation:**
```bash
# Basic validation
/graphql:validate-composition schema.graphql --service-name product-service

# With specific graph
/graphql:validate-composition schema.graphql \
  --service-name product-service \
  --graph sephora-supergraph@staging

# Output: COMPOSITION-VALIDATION-REPORT.md
```

**From seph-migrate-to-graphql skill:**
```bash
# Automatically invoked at Stage 4
/seph-migrate-to-graphql sephora/product-service
# Stage 4 calls: /graphql:validate-composition schema.graphql --service-name product-service
```

## Integration with Workflow

This command maps to **Stage 4** in the seph-migrate-to-graphql pipeline:

1. Steps 1-11: Schema generation, validation, implementation, testing
2. **Stage 4: Composition validation** ← THIS COMMAND
3. Steps 13-21: Final validation, deployment, monitoring

**Outputs consumed by:**
- Stage 9: Final quality gate (uses composition results)
- Stage 7: Migration roadmap (includes composition status)
- Stage 7: Migration planning (validates deployment readiness)

## Error Handling

**If schema file not found:**
```
❌ Schema file not found: schema.graphql
Searching for GraphQL schemas in current directory...

Found:
- src/schema/schema.graphql
- migration-output/schema.graphql

Which schema file should I validate?
```

**If service name not provided:**
```
❌ Service name required for composition validation

Detected directory: product-graphql-migration
Suggested service name: product

Use this service name? (y/n)
Or enter custom service name:
```

**If APOLLO_KEY not set (Mode A):**
```
⚠️  APOLLO_KEY environment variable not set

Cannot use 'rover subgraph check' without Apollo Studio access.
Falling back to local composition (Mode B).

Note: Local composition won't detect breaking changes.
Set APOLLO_KEY to enable full validation.
```

**If Rover not installed:**
```
❌ Rover CLI not found

Install Rover to validate composition:
  curl -sSL https://rover.apollo.dev/nix/latest | sh

Or use npm:
  npm install -g @apollo/rover

Rover is required for composition validation.
```

**If composition fails:**
```
❌ Composition validation FAILED

Found {{ERROR_COUNT}} critical errors. See report for details.

Common fixes:
1. Check @key fields exist in type definition
2. Ensure entity keys match registry
3. Remove @external directives (Federation 2.x)
4. Fix type conflicts between subgraphs

Run validation again after fixes:
  /graphql:validate-composition schema.graphql --service-name {{SERVICE_NAME}}
```

## Best Practices

1. **Always validate before deployment:**
   - Catches composition errors early
   - Prevents breaking production supergraph
   - Identifies entity key conflicts

2. **Use Mode A (rover subgraph check) when possible:**
   - Detects breaking changes
   - Shows operation impact
   - Provides GraphOS Studio link for analysis

3. **Address errors before warnings:**
   - Errors block composition (critical)
   - Warnings are non-blocking (review recommended)
   - Breaking changes require coordination

4. **Validate entity keys against registry:**
   - Registry is source of truth
   - Key mismatches cause runtime failures
   - Update schema to match registry

5. **Review shared field usage:**
   - Add @shareable when appropriate
   - Avoid implicit field sharing
   - Document shared field decisions

6. **Run in CI/CD pipeline:**
   - Validate on every PR
   - Block merges if composition fails
   - Track composition health over time

7. **Clean up temporary files:**
   - Composition creates temp directories
   - Clean up after validation completes
   - Don't commit generated composition artifacts