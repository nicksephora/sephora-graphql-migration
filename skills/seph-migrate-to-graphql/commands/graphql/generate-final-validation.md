---
description: Run final validation checklist and generate standard component proposals (Stage 9)
model: opus
allowed-tools: [Read, Write, Grep, Glob, Bash, AskUserQuestion, Skill]
---

## Path Resolution

Set `SKILL_ROOT` to the absolute path of the `seph-migrate-to-graphql` skill directory (grandparent of this command file). You know the absolute path of this file — go up two levels.

```bash
export SKILL_ROOT="<absolute-path-two-levels-up-from-this-command-file>"
```


# Final Validation & Standard Component Proposals (Stage 9)

Execute comprehensive final validation checklist and automatically generate standard component proposals for potential platform-wide enums and scalars.

## Purpose

Execute final validation from the seph-migrate-to-graphql pipeline (Stage 9): Final Validation Checklist & Standard Component Proposals.

**When to use:**
- Final validation before deploying GraphQL schema
- Generate standard component proposals for platform adoption
- Comprehensive pre-deployment checklist
- Quality gate before production release

**Standalone usage:**
```bash
# Run final validation on a GraphQL schema
/graphql:generate-final-validation schema.graphql

# With service name for context
/graphql:generate-final-validation schema.graphql --service-name product-service
```

**From skill:** Called automatically by `/seph-migrate-to-graphql` at Stage 9

## Input Requirements

**Required:**
- Path to GraphQL schema file (`.graphql` or `.gql`)
  - Provided as argument: `/graphql:generate-final-validation schema.graphql`
  - Or detected in current directory

**Optional:**
- Service name (for proposal generation)
- Output directory (defaults to current directory)
- Entity registry path (defaults to `~/.claude/agents/_reference/_shared/graphql/entity-registry.json`)
- Supergraph schema path (defaults to `$SKILL_ROOT/.cache/supergraph-schema.graphql`)
- Standard components path (defaults to `~/.claude/agents/_reference/_shared/graphql/standards/standard-components.md`)

## Validation Checklist

### 1. Field Naming Consistency

**Check for:**
- Consistent field naming patterns across types
- Entity @key field alignment with registry
- Database column name consistency
- Foreign key reference consistency

**Validation:**
```bash
# Load entity registry
ENTITY_REGISTRY="~/.claude/agents/_reference/_shared/graphql/entity-registry.json"

# Check entity key field consistency
grep -oP 'type \K\w+(?=.*@key)' schema.graphql | while read -r entity; do
  # Get schema key
  SCHEMA_KEY=$(grep -A 1 "type $entity" schema.graphql | grep -oP '@key\(fields: "\K[^"]+')

  # Get registry key
  REGISTRY_KEY=$(jq -r ".entities[] | select(.name == \"$entity\") | .keys[0]" "$ENTITY_REGISTRY")

  if [ -n "$REGISTRY_KEY" ] && [ "$SCHEMA_KEY" != "$REGISTRY_KEY" ]; then
    echo "⚠️  $entity: Key mismatch - schema uses '$SCHEMA_KEY', registry has '$REGISTRY_KEY'"
  else
    echo "✅ $entity: Key fields consistent"
  fi
done
```

### 2. Proper Scalar Types

**Check for:**
- Date scalar for date-only fields (birthdate, arrivalDate, deadline)
- DateTime scalar for timestamp fields (createdAt, updatedAt, publishedAt)
- Avoid bare String! for temporal data

**Validation:**
```bash
# Check for temporal String fields
grep -E "(date|Date|created|updated|published|modified).*: String" schema.graphql | \
  while read -r line; do
    FIELD=$(echo "$line" | grep -oP '\w+(?=:)')

    if echo "$FIELD" | grep -qE "^(created|updated|published|modified)"; then
      echo "⚠️  Consider DateTime! for $FIELD (timestamp field)"
    elif echo "$FIELD" | grep -qE "date|Date"; then
      echo "⚠️  Consider Date! for $FIELD (date-only field)"
    fi
  done

# Verify scalars are defined if used
if grep -q ": Date" schema.graphql; then
  if ! grep -q "scalar Date" schema.graphql; then
    echo "❌ Date scalar used but not defined"
  else
    echo "✅ Date scalar properly defined"
  fi
fi

if grep -q ": DateTime" schema.graphql; then
  if ! grep -q "scalar DateTime" schema.graphql; then
    echo "❌ DateTime scalar used but not defined"
  else
    echo "✅ DateTime scalar properly defined"
  fi
fi
```

### 3. Standard Components Validation (MANDATORY)

**Execute `/validate-standard-components` skill:**
```bash
# Run standard components validation
/validate-standard-components schema.graphql

# Check exit code
if [ $? -ne 0 ]; then
  echo "❌ FAIL: Custom types duplicate platform standards"
  echo "Action: Replace custom duplicates with platform standards"
  exit 1
else
  echo "✅ PASS: No duplicate platform standards detected"
fi
```

### 4. Required Schema Definitions

**Verify:**
- @contact directive defined and applied
- Date and DateTime scalars defined (if used)
- All custom types have descriptions

**Validation:**
```bash
# Check @contact directive
if grep -q "directive @contact" schema.graphql; then
  echo "✅ @contact directive defined"
else
  echo "❌ @contact directive missing"
fi

if grep -q "extend schema @contact" schema.graphql; then
  echo "✅ @contact directive applied"
else
  echo "⚠️  @contact directive not applied to schema"
fi

# Check type descriptions
TYPE_COUNT=$(grep -c "^type " schema.graphql)
DESCRIBED_COUNT=$(grep -B 1 "^type " schema.graphql | grep -c '"""')

if [ $DESCRIBED_COUNT -lt $TYPE_COUNT ]; then
  echo "⚠️  $((TYPE_COUNT - DESCRIBED_COUNT)) types missing descriptions"
else
  echo "✅ All types have descriptions"
fi
```

### 5. Federation 2 Compliance

**Verify:**
- NO @external directives (Federation 2.x auto-infers)
- Type-level descriptions present
- Specific ID fields (productId, not id)
- Field extensions without pre-declaration

**Validation:**
```bash
# Check for @external (not allowed in Fed 2)
if grep -q "@external" schema.graphql; then
  echo "❌ FAIL: @external directives found (not allowed in Federation 2.x)"
  echo "Action: Remove @external directives"
  exit 1
else
  echo "✅ No @external directives (Federation 2.x compliant)"
fi

# Check for generic 'id' fields
GENERIC_IDS=$(grep -c "^\s*id: ID!" schema.graphql || echo "0")
if [ $GENERIC_IDS -gt 0 ]; then
  echo "⚠️  $GENERIC_IDS generic 'id' fields found - consider specific IDs (productId, storeId, etc.)"
fi
```

### 6. Composition Validation

**Execute `/graphql:validate-composition`:**
```bash
# Run composition validation
/graphql:validate-composition schema.graphql --service-name $SERVICE_NAME

# Check validation summary
if [ -f "validation-summary.json" ]; then
  STATUS=$(jq -r '.status' validation-summary.json)

  if [ "$STATUS" = "PASS" ]; then
    echo "✅ Composition validation PASSED"
  elif [ "$STATUS" = "WARN" ]; then
    echo "⚠️  Composition validation has WARNINGS"
  else
    echo "❌ Composition validation FAILED"
    exit 1
  fi
fi
```

### 7. Enum Enforcement

**Verify:**
- All String fields with finite values converted to enums
- Standard enums used where applicable
- Enum values use SCREAMING_SNAKE_CASE

**Validation:**
```bash
# Check for enum naming convention
grep -A 5 "^enum " schema.graphql | \
  grep -E "^\s+[A-Z_]+" | \
  grep -v "^enum" | \
  while read -r value; do
    VALUE=$(echo "$value" | tr -d ' ')

    # Check if value is SCREAMING_SNAKE_CASE
    if ! echo "$VALUE" | grep -qE "^[A-Z][A-Z0-9_]*$"; then
      echo "⚠️  Enum value '$VALUE' not in SCREAMING_SNAKE_CASE"
    fi
  done

# Check for potential String→Enum candidates
grep -E "status|Status|type|Type|channel|Channel" schema.graphql | \
  grep ": String" | \
  while read -r line; do
    FIELD=$(echo "$line" | grep -oP '\w+(?=:)')
    echo "⚠️  Consider enum for '$FIELD' if it has finite values"
  done
```

### 8. DataLoader Patterns (N+1 Prevention)

**Verify:**
- DataLoader implementations generated for all list queries
- Batch loading for entity references
- Proper caching within request context

**Validation:**
```bash
# Count list fields (potential N+1 sources)
LIST_FIELDS=$(grep -c "\[.*\]!" schema.graphql || echo "0")

# Check if DataLoaders exist
if [ -d "src/dataloaders" ] || [ -d "src/data-loaders" ]; then
  DATALOADER_COUNT=$(find src -name "*dataloader*" -o -name "*DataLoader*" | wc -l)

  if [ $DATALOADER_COUNT -gt 0 ]; then
    echo "✅ $DATALOADER_COUNT DataLoaders found for N+1 prevention"
  else
    echo "⚠️  No DataLoaders found but $LIST_FIELDS list fields exist"
  fi
else
  echo "⚠️  No DataLoader directory found"
fi
```

### 9. Output Location Verification

**Verify:**
- Package in working directory as `{repo-name}-graphql-migration/`
- NOT in /tmp directory

**Validation:**
```bash
CURRENT_DIR=$(pwd)

if echo "$CURRENT_DIR" | grep -q "/tmp"; then
  echo "❌ FAIL: Output in /tmp directory"
  echo "Action: Move to working directory"
  exit 1
else
  echo "✅ Output in working directory: $CURRENT_DIR"
fi
```

### 10. Breaking Change Detection

**Verify:**
- Breaking changes marked in type descriptions
- Existing production types preserved for backward compatibility

**Validation:**
```bash
# Check for @deprecated or breaking change markers
if grep -q "@deprecated" schema.graphql || grep -qi "breaking" schema.graphql; then
  echo "ℹ️  Breaking changes or deprecations documented"
  grep -n "@deprecated\|BREAKING" schema.graphql
fi
```

### 11. Migration Coordination Validation

**Verify:**
- If coordinating with other services, shared types are consistent
- Coordination strategy documented
- SCHEMA-COORDINATION-SUMMARY.md exists if applicable

**Validation:**
```bash
# Check for coordination documentation
if [ -f "COORDINATION-PLAN.md" ] || [ -f "SCHEMA-COORDINATION-SUMMARY.md" ]; then
  echo "✅ Multi-service coordination documented"
else
  echo "ℹ️  No coordination documentation (single-service migration)"
fi
```

## Standard Component Proposal Generation

### Qualification Criteria (6 Required)

For each enum or scalar in the schema, evaluate against:

1. **Cross-Subgraph Reusability** - Used by 3+ subgraphs or will be
2. **Domain-Agnostic** - Universal business concept, not domain-specific
3. **Stable Definition** - Values change < 2x per year
4. **Clear Ownership** - Platform team can maintain
5. **Federation Benefit** - Enables query composition across subgraphs
6. **Documented** - Usage examples and migration plan available

### Proposal Generation Process

**1. Extract enums and scalars from schema:**
```bash
# Extract custom enums
grep -B 1 "^enum " schema.graphql | \
  grep -v "^--$" | \
  while read -r line; do
    if echo "$line" | grep -q "^enum "; then
      ENUM_NAME=$(echo "$line" | grep -oP 'enum \K\w+')
      echo "Enum: $ENUM_NAME"
    fi
  done > custom-enums.txt

# Extract custom scalars
grep "^scalar " schema.graphql | \
  grep -oP 'scalar \K\w+' > custom-scalars.txt
```

**2. Load existing platform standards:**
```bash
STANDARDS_FILE="~/.claude/agents/_reference/_shared/graphql/standards/standard-components.md"

# Extract existing standard enums
if [ -f "$STANDARDS_FILE" ]; then
  grep "^### Standard" "$STANDARDS_FILE" | \
    grep -oP 'Standard\K\w+' > platform-standards.txt
fi
```

**3. Check supergraph for similar patterns:**
```bash
SUPERGRAPH_SCHEMA="$SKILL_ROOT/.cache/supergraph-schema.graphql"

# For each custom enum, check if similar exists in supergraph
while read -r enum_name; do
  # Search for similar enum names in supergraph
  SIMILAR_COUNT=$(grep -c "enum.*$enum_name" "$SUPERGRAPH_SCHEMA" || echo "0")

  if [ $SIMILAR_COUNT -ge 3 ]; then
    echo "$enum_name: Found in $SIMILAR_COUNT subgraphs - CANDIDATE for standardization"
  fi
done < custom-enums.txt
```

**4. Evaluate against qualification criteria:**
```bash
# For each candidate, evaluate all 6 criteria
evaluate_enum() {
  local enum_name=$1
  local score=0

  # Criterion 1: Cross-Subgraph Reusability
  USAGE_COUNT=$(grep -c "enum $enum_name" "$SUPERGRAPH_SCHEMA" || echo "0")
  if [ $USAGE_COUNT -ge 3 ]; then
    score=$((score + 1))
    echo "  ✅ Criterion 1: Used by $USAGE_COUNT subgraphs"
  else
    echo "  ❌ Criterion 1: Only used by $USAGE_COUNT subgraphs (need 3+)"
  fi

  # Criterion 2: Domain-Agnostic (manual check)
  if echo "$enum_name" | grep -qE "Status|Type|Category|Priority|Severity|Level"; then
    score=$((score + 1))
    echo "  ✅ Criterion 2: Domain-agnostic concept"
  else
    echo "  ⚠️  Criterion 2: May be domain-specific (manual review needed)"
  fi

  # Criterion 3: Stable Definition
  # Check git history for changes to this enum
  if git log --all --grep="$enum_name" --oneline | wc -l | grep -qE "^[0-2]$"; then
    score=$((score + 1))
    echo "  ✅ Criterion 3: Stable definition (few changes)"
  else
    echo "  ⚠️  Criterion 3: Frequent changes detected"
  fi

  # Criterion 4-6: Manual evaluation required
  echo "  ⚠️  Criterion 4: Clear Ownership (manual review)"
  echo "  ⚠️  Criterion 5: Federation Benefit (manual review)"
  echo "  ⚠️  Criterion 6: Documented (manual review)"

  echo "  Score: $score/6 (auto-evaluated)"

  if [ $score -ge 2 ]; then
    return 0  # Candidate
  else
    return 1  # Not a candidate
  fi
}
```

**5. Generate proposals for qualified components:**

For each enum/scalar meeting ALL 6 criteria, generate:

```markdown
# Standard Component Proposal: {{ComponentName}}

**Proposed By:** {{ServiceName}} GraphQL Migration
**Date:** {{Date}}
**Status:** DRAFT
**Type:** {{Enum|Scalar}}

---

## Executive Summary

{{ComponentName}} is a candidate for platform-wide standardization based on analysis of the {{ServiceName}} GraphQL schema and supergraph usage patterns.

**Key Statistics:**
- Current Usage: {{UsageCount}} subgraphs
- Domain Scope: {{DomainAgnostic|DomainSpecific}}
- Change Frequency: {{ChangeCount}} changes in {{TimeFrame}}
- Federation Benefit: {{High|Medium|Low}}

**Recommendation:** {{APPROVE|REVIEW|REJECT}}

---

## Qualification Criteria Analysis

### ✅ Criterion 1: Cross-Subgraph Reusability

**Status:** PASS

**Evidence:**
- Used by {{UsageCount}} subgraphs in current supergraph
- {{ServiceList}} all implement similar enum/scalar
- Projected usage: {{ProjectedCount}} additional subgraphs in next 12 months

**Conclusion:** Meets 3+ subgraph requirement

---

### ✅ Criterion 2: Domain-Agnostic

**Status:** PASS

**Evidence:**
- Represents universal business concept: {{Concept}}
- Applicable across: {{DomainList}}
- Not specific to {{ServiceName}} domain

**Examples:**
- Product service: {{UsageExample1}}
- Order service: {{UsageExample2}}
- Inventory service: {{UsageExample3}}

**Conclusion:** Domain-agnostic, reusable across organization

---

### ✅ Criterion 3: Stable Definition

**Status:** PASS

**Evidence:**
- Change history: {{ChangeCount}} changes in {{TimeFrame}}
- Change frequency: {{Frequency}} per year
- Definition volatility: LOW

**Recent Changes:**
{{ChangeLog}}

**Conclusion:** Definition is stable (< 2 changes/year)

---

### ✅ Criterion 4: Clear Ownership

**Status:** PASS

**Proposed Owner:** Platform GraphQL Team

**Rationale:**
- Cross-domain component requires platform ownership
- Platform team maintains other standard components
- Service teams consume via supergraph

**Maintenance Plan:**
- Quarterly review of values
- RFC process for additions/changes
- Deprecation policy for removed values

**Conclusion:** Platform team can maintain

---

### ✅ Criterion 5: Federation Benefit

**Status:** PASS

**Benefits:**
- Enables type-safe cross-service queries
- Reduces type duplication across {{Count}} subgraphs
- Improves schema composition clarity
- Supports client-side filtering/sorting

**Federation Patterns Enabled:**
{{PatternList}}

**Query Examples:**
```graphql
# Cross-service query using standard enum
query GetProductsWithOrders {
  products(status: {{ENUM_VALUE}}) {
    productId
    name
    orders {
      orderId
      status  # Same enum from different service
    }
  }
}
```

**Conclusion:** Significant federation benefits

---

### ✅ Criterion 6: Documented

**Status:** PASS

**Documentation Included:**
- ✅ Enum/scalar definition with descriptions
- ✅ Usage examples for each value
- ✅ Migration plan for adopting services
- ✅ Client integration examples (React, iOS, Android)
- ✅ Edge case handling

**Conclusion:** Comprehensive documentation provided

---

## Proposed Definition

```graphql
"""
{{Description}}

**Standard Component:** Platform-wide enum managed by Platform GraphQL Team
**Owner:** Platform GraphQL Team
**Change Policy:** RFC required for modifications
**Migration:** 8-12 month adoption timeline for existing services
"""
enum Standard{{ComponentName}} {
  """{{ValueDescription1}}"""
  {{VALUE_1}}

  """{{ValueDescription2}}"""
  {{VALUE_2}}

  """{{ValueDescription3}}"""
  {{VALUE_3}}
}
```

---

## Value Mapping

**Canonical Values:**

| Standard Value | Description | Service-Specific Mappings |
|---------------|-------------|---------------------------|
| {{VALUE_1}} | {{Description}} | ProductService: `{{OLD_VALUE}}`, OrderService: `{{OLD_VALUE}}` |
| {{VALUE_2}} | {{Description}} | ProductService: `{{OLD_VALUE}}`, OrderService: `{{OLD_VALUE}}` |
| {{VALUE_3}} | {{Description}} | ProductService: `{{OLD_VALUE}}`, OrderService: `{{OLD_VALUE}}` |

**Deprecated Values:**
- `{{OLD_VALUE}}` → `{{NEW_VALUE}}` (reason: {{Reason}})

---

## Migration Plan

### Timeline: 8-12 Months

#### Phase 1: Standard Definition (Month 1-2)
- Week 1-2: Submit proposal to Platform GraphQL Team
- Week 3-4: Review and approval process
- Week 5-6: Add to platform standards
- Week 7-8: Publish to supergraph

**Deliverables:**
- Approved standard component in supergraph
- Documentation in Confluence
- Migration guide for service teams

#### Phase 2: Pilot Adoption (Month 3-4)
- Select 2-3 pilot services
- Implement standard enum in pilot services
- Validate federation composition
- Document lessons learned

**Success Criteria:**
- Pilot services deployed to production
- No composition errors
- Client integration successful

#### Phase 3: Phased Rollout (Month 5-10)
- Month 5-6: 25% of services migrated
- Month 7-8: 50% of services migrated
- Month 9-10: 75% of services migrated

**Rollout Strategy:**
- Start with newest services (less legacy)
- Coordinate with service teams
- Deploy to staging → production
- Monitor for issues

#### Phase 4: Deprecation & Cleanup (Month 11-12)
- Mark custom enums as @deprecated
- Remove deprecated enums from services
- Update client code
- Final validation

**Completion Criteria:**
- 100% of services use standard enum
- All custom duplicates removed
- Documentation updated

---

## Adoption Impact

### Services Impacted: {{ServiceCount}}

**High Priority (Active Development):**
- {{Service1}} - {{Impact}}
- {{Service2}} - {{Impact}}

**Medium Priority (Stable):**
- {{Service3}} - {{Impact}}
- {{Service4}} - {{Impact}}

**Low Priority (Legacy):**
- {{Service5}} - {{Impact}}

### Estimated Effort

**Per Service:**
- Schema update: 2-4 hours
- Resolver updates: 4-8 hours
- Test updates: 4-8 hours
- Deployment: 2-4 hours
- **Total:** 12-24 hours per service

**Organization Total:**
- {{ServiceCount}} services × 18 hours average = {{TotalHours}} hours
- **Team effort:** {{TeamWeeks}} team-weeks

---

## Client Integration Examples

### React (Apollo Client)

```typescript
import { gql, useQuery } from '@apollo/client';
import { Standard{{ComponentName}} } from '@sephora/graphql-types';

const GET_ITEMS = gql`
  query GetItems($status: Standard{{ComponentName}}!) {
    items(status: $status) {
      id
      name
      status
    }
  }
`;

function ItemList() {
  const { data } = useQuery(GET_ITEMS, {
    variables: {
      status: Standard{{ComponentName}}.{{VALUE_1}}
    }
  });

  return <div>{/* render items */}</div>;
}
```

### iOS (Apollo iOS)

```swift
import Apollo
import SephoraGraphQL

let query = GetItemsQuery(status: .{{value1}})

apollo.fetch(query: query) { result in
  switch result {
  case .success(let graphQLResult):
    print(graphQLResult.data?.items)
  case .failure(let error):
    print("Error: \(error)")
  }
}
```

### Android (Apollo Kotlin)

```kotlin
import com.apollographql.apollo3.ApolloClient
import com.sephora.graphql.GetItemsQuery
import com.sephora.graphql.type.Standard{{ComponentName}}

val apolloClient = ApolloClient.Builder()
    .serverUrl("https://api.sephora.com/graphql")
    .build()

val response = apolloClient
    .query(GetItemsQuery(status = Standard{{ComponentName}}.{{VALUE_1}}))
    .execute()
```

---

## Risks & Mitigation

### Risk 1: Service Team Adoption Friction

**Impact:** Medium
**Probability:** Medium

**Mitigation:**
- Provide migration scripts for automatic enum replacement
- Offer migration support from Platform team
- Include in quarterly OKRs for service teams

### Risk 2: Breaking Changes During Migration

**Impact:** High
**Probability:** Low

**Mitigation:**
- Use @deprecated for transition period
- Maintain both custom and standard enums temporarily
- Coordinate deployments with service teams

### Risk 3: Value Mismatches Across Services

**Impact:** Medium
**Probability:** Medium

**Mitigation:**
- Comprehensive value mapping table (see above)
- Validation scripts to check mappings
- Schema contracts to prevent incompatible changes

---

## Approval Process

1. **Submit to Platform GraphQL Team**
   - Slack: #graphql-platform channel
   - Jira: Create PLATFORM-XXX ticket
   - Confluence: Link this proposal

2. **Review Meeting** (1-2 weeks)
   - Present proposal to Platform team
   - Address questions and concerns
   - Incorporate feedback

3. **Approval Decision** (1 week)
   - APPROVED: Add to platform standards
   - APPROVED WITH CHANGES: Update and resubmit
   - REJECTED: Document rationale

4. **Track Status**
   - Update CHANGELOG.md with decision
   - Notify stakeholders
   - Begin migration if approved

---

## References

- **Supergraph Schema:** $SKILL_ROOT/.cache/supergraph-schema.graphql
- **Entity Registry:** ~/.claude/agents/_reference/_shared/graphql/entity-registry.json
- **Platform Standards:** ~/.claude/agents/_reference/_shared/graphql/standards/standard-components.md
- **Federation Documentation:** https://www.apollographql.com/docs/federation/

---

**Proposal Status:** DRAFT
**Next Steps:** Submit to Platform GraphQL Team for review
```

**Save to:** `standards_proposals/STANDARD-COMPONENT-PROPOSAL-{{ComponentName}}.md`

## Output

### FINAL-VALIDATION-REPORT.md

```markdown
# Final Validation Report

**Schema:** schema.graphql
**Service:** {{SERVICE_NAME}}
**Generated:** {{TIMESTAMP}}
**Validation Version:** 2.35

---

## Validation Summary

**Overall Status:** {{PASS|WARN|FAIL}}

### Checklist Results

| Check | Status | Details |
|-------|--------|---------|
| Field Naming Consistency | {{✅|⚠️|❌}} | {{Details}} |
| Proper Scalar Types | {{✅|⚠️|❌}} | {{Details}} |
| Standard Components | {{✅|⚠️|❌}} | {{Details}} |
| Required Definitions | {{✅|⚠️|❌}} | {{Details}} |
| Federation 2 Compliance | {{✅|⚠️|❌}} | {{Details}} |
| Composition Validation | {{✅|⚠️|❌}} | {{Details}} |
| Enum Enforcement | {{✅|⚠️|❌}} | {{Details}} |
| DataLoader Patterns | {{✅|⚠️|❌}} | {{Details}} |
| Output Location | {{✅|⚠️|❌}} | {{Details}} |
| Breaking Changes | {{✅|⚠️|❌}} | {{Details}} |
| Migration Coordination | {{✅|⚠️|❌}} | {{Details}} |

**Total Checks:** 11
**Passed:** {{PASS_COUNT}}
**Warnings:** {{WARN_COUNT}}
**Failed:** {{FAIL_COUNT}}

---

## Standard Component Proposals Generated

**Total Proposals:** {{PROPOSAL_COUNT}}

{{for each proposal}}
### {{ComponentName}}

- **Type:** {{Enum|Scalar}}
- **Qualification Score:** {{Score}}/6
- **Status:** {{CANDIDATE|NEEDS_REVIEW|NOT_QUALIFIED}}
- **File:** standards_proposals/STANDARD-COMPONENT-PROPOSAL-{{ComponentName}}.md

{{if CANDIDATE}}
✅ **RECOMMENDED for platform standardization**
- Meets all 6 qualification criteria
- Used by {{Count}} subgraphs
- Migration timeline: 8-12 months
{{/if}}

{{if NEEDS_REVIEW}}
⚠️ **MANUAL REVIEW REQUIRED**
- Auto-score: {{AutoScore}}/3
- Manual criteria need evaluation
- Potential candidate if criteria met
{{/if}}

{{/for}}

---

## Next Steps

{{if STATUS == "PASS"}}
### ✅ Ready for Deployment

1. Review generated proposals in `standards_proposals/`
2. Submit proposals to Platform GraphQL Team
3. Deploy schema to staging environment
4. Run integration tests
5. Deploy to production

{{else if STATUS == "WARN"}}
### ⚠️ Review Required

1. Address {{WARN_COUNT}} warnings
2. Review standard component proposals
3. Fix high-priority issues
4. Re-run validation
5. Proceed to deployment after review

{{else}}
### ❌ Blocked - Fix Issues

1. Fix {{FAIL_COUNT}} critical failures
2. Re-run validation
3. Do NOT deploy until all failures resolved

**Critical Issues:**
{{FAILURE_LIST}}
{{/if}}

---

## Deployment Checklist

Before deploying to production:

- [ ] All validation checks passed
- [ ] Composition validation successful
- [ ] Federation tests passing
- [ ] Standard component proposals submitted
- [ ] Documentation updated
- [ ] Rollback plan documented
- [ ] Stakeholders notified
- [ ] Deployment window scheduled

---

**Report Generated:** {{TIMESTAMP}}
**Command:** `/graphql:generate-final-validation`
```

## Example Usage

**Standalone validation:**
```bash
# Run final validation
/graphql:generate-final-validation schema.graphql

# With service name
/graphql:generate-final-validation schema.graphql --service-name product-service

# Output:
# - FINAL-VALIDATION-REPORT.md
# - standards_proposals/ (if proposals generated)
```

**From seph-migrate-to-graphql skill:**
```bash
# Automatically invoked at Stage 9
/seph-migrate-to-graphql sephora/product-service
# Stage 9 calls: /graphql:generate-final-validation schema.graphql
```

## Integration with Workflow

This command maps to **Stage 9** in the seph-migrate-to-graphql pipeline:

1. Steps 1-12: Schema generation, validation, implementation, testing, composition
2. **Stage 9: Final validation & proposals** ← THIS COMMAND
3. Stages 7-9: Migration planning, security analysis, delivery

**Outputs consumed by:**
- Stage 7: Migration roadmap (includes validation status)
- Stage 7: Migration planning (checks validation passed)
- Manual: Platform team (reviews proposals)

## Best Practices

1. **Run as final gate before deployment:**
   - Validates all prior steps completed
   - Catches issues before production
   - Generates deployment checklist

2. **Review all proposals:**
   - Not all proposals will be approved
   - Platform team has final say
   - Use custom components while pending

3. **Address failures immediately:**
   - FAIL status blocks deployment
   - WARN status requires review
   - PASS status allows deployment

4. **Track proposal status:**
   - Update CHANGELOG.md with decisions
   - Document submission dates
   - Follow up on pending approvals

5. **Integrate with CI/CD:**
   - Run in PR pipeline
   - Block merge on failures
   - Generate proposals automatically