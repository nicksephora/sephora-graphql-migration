---
description: Validate GraphQL schema for federation compliance, type safety, and standard components (Stage 4)
model: opus
allowed-tools: [Read, Write, Grep, Glob, Bash, AskUserQuestion, Skill]
---

## Path Resolution

Set `SKILL_ROOT` to the absolute path of the `seph-migrate-to-graphql` skill directory (grandparent of this command file). You know the absolute path of this file — go up two levels.

```bash
export SKILL_ROOT="<absolute-path-two-levels-up-from-this-command-file>"
```


# GraphQL Schema Validation & Refinement (Stage 4)

Comprehensive validation of GraphQL schema against Sephora Enterprise standards, federation requirements, and type safety best practices.

**16 Validation Rules:**
- **Rules 1-9**: Core federation, type safety, and standard component validation
- **Rules 10-16**: Enhanced validation from v2.41 (production learnings from cart-service migration)

## Purpose

Execute **Stage 4** validation from the seph-migrate-to-graphql pipeline: Schema Validation & Refinement.

**When to use:**
- Validate a generated or existing GraphQL schema
- Check federation compliance (Fed 2.x)
- Enforce type safety patterns
- Validate standard component usage
- Auto-fix common issues where applicable
- Apply production-tested validation rules

**Standalone usage:**
```bash
/graphql:validate-schema path/to/schema.graphql
```

**From skill:** Called automatically by `/seph-migrate-to-graphql` at Stage 4

## Input Requirements

**Required:**
- Path to GraphQL schema file (`.graphql`, `.graphqls`, or `.gql`)
  - Provided as argument: `/graphql:validate-schema schema.graphql` or `/graphql:validate-schema schema.graphqls`
  - Or detected in current directory
  - **Note:** Java/DGS projects use `.graphqls` extension (required by DGS framework)

**Optional:**
- Output directory for validation report (defaults to current directory)

## Validation Checks

### 1. Field Naming Consistency

**Check for:**
- Consistent field naming patterns across types
- Entity @key field alignment (e.g., use `storeId` if MDMLocation uses `@key(fields: "storeId")`)
- Foreign key reference consistency (match database column names or API field names)
- Cross-type consistency (same field name for same concept)

**Validation rules:**
```graphql
# ✅ GOOD: Matches MDMLocation @key
type LocationAvailability {
  storeId: ID!  # Consistent with MDMLocation @key(fields: "storeId")
}

# ⚠️ CONSIDER: Inconsistent with entity key
type LocationAvailability {
  locationId: ID!  # Inconsistent naming
}
```

**Auto-fix when high confidence:**
- Rename fields to match established patterns
- Check entity registry for @key field names
- Preserve backward compatibility for existing production types

**Implementation:**
```bash
# Load entity registry
ENTITY_REGISTRY="~/.claude/agents/_reference/_shared/graphql/entity-registry.json"

# Check for entity key fields
grep -E "@key\(fields:" schema.graphql | while read -r line; do
  # Extract entity name and key fields
  ENTITY=$(echo "$line" | grep -oP 'type \K\w+')
  KEY_FIELDS=$(echo "$line" | grep -oP '@key\(fields: "\K[^"]+')

  # Find types referencing this entity
  grep -n "$ENTITY" schema.graphql | while read -r ref; do
    echo "✓ Checking consistency for $ENTITY entity (key: $KEY_FIELDS)"
  done
done
```

### 2. Proper Scalar Types

**Check for:**
- Date-only fields using `Date!` scalar (birthdate, arrivalDate, deadline)
- Timestamp fields using `DateTime!` scalar (createdAt, updatedAt, publishedAt)
- Avoid bare `String!` for temporal data

**Validation rules:**
```graphql
# ✅ GOOD: Type-safe date
type InventorySupply {
  arrivalDate: Date!
}

# ⚠️ CONSIDER: String for temporal data
type InventorySupply {
  arrivalDate: String!  # Less type-safe
}
```

**Auto-fix when high confidence:**
```bash
# Detect temporal field patterns
grep -E "(date|Date|timestamp|Timestamp|createdAt|updatedAt)" schema.graphql | \
  grep "String" | while read -r line; do
  FIELD=$(echo "$line" | grep -oP '\w+(?=:)')

  # Suggest Date or DateTime based on field name
  if echo "$FIELD" | grep -qE "^(created|updated|published|modified)"; then
    echo "⚠️  Consider DateTime! for $FIELD (timestamp field)"
  elif echo "$FIELD" | grep -qE "date|Date"; then
    echo "⚠️  Consider Date! for $FIELD (date-only field)"
  fi
done
```

**Include scalars conditionally:**
```graphql
# Only add if temporal fields are present
scalar Date
scalar DateTime
```

### 3. Standard Components Validation (MANDATORY)

**Run `/validate-standard-components` on schema:**

```bash
# Execute standard components validation skill
/validate-standard-components schema.graphql
```

**Checks:**
- Custom enums duplicating Sephora Enterprise standards
- Custom scalars duplicating platform standards
- Opportunity to use StandardLocale, StandardCountry, StandardChannel, etc.

**Actions:**
- **FAIL** if custom types duplicate platform standards
- Replace custom duplicates with standard equivalents
- Document which standard components are used
- Document which custom types were replaced

**Example replacements:**
```graphql
# BEFORE (custom duplicate)
enum OrderStatus {
  PENDING
  PROCESSING
  SHIPPED
}

# AFTER (use platform standard)
# Import from platform:
# StandardOrderStatus (already in supergraph)
```

### 4. Entity Reference Validation

**Verify:**
- Entities exist in supergraph
- @key fields match entity registry
- NO @external directives (Federation 2.x)
- Composite keys format: `@key(fields: "field1 field2")`

**Check against entity registry:**
```bash
# Load entity registry
cat ~/.claude/agents/_reference/_shared/graphql/entity-registry.json | jq -r '.entities[].name'

# For each entity reference in schema
grep -oP 'type \K\w+(?=.*@key)' schema.graphql | while read -r entity; do
  # Check if entity exists in registry
  if ! grep -q "\"name\": \"$entity\"" ~/.claude/agents/_reference/_shared/graphql/entity-registry.json; then
    echo "❌ Entity $entity not found in registry"
  else
    echo "✓ Entity $entity validated"
  fi
done
```

### 5. Specific ID Field Validation

**Replace generic `id` with specific IDs:**
- `productId`, `storeId`, `clientId`, etc.
- Match ID field names to entity types
- **Customer/user identifiers**: Always use `clientId` (not profileId, customerId, atgId)

**Auto-fix:**
```bash
# Find generic id fields
grep -n "^\s*id: ID!" schema.graphql | while read -r line; do
  LINE_NUM=$(echo "$line" | cut -d: -f1)

  # Get parent type
  TYPE=$(sed -n "1,${LINE_NUM}p" schema.graphql | grep -oP 'type \K\w+' | tail -1)

  # Suggest specific ID based on type
  SPECIFIC_ID=$(echo "$TYPE" | sed 's/\(.*\)/\L\1Id/')
  echo "⚠️  Line $LINE_NUM: Consider renaming 'id' to '$SPECIFIC_ID' in $TYPE"
done
```

### 6. String Type Detection (Enum Enforcement)

**Find String fields that should be enums:**
- Fields with known finite values (status, type, channel)
- Classification fields
- Format-validated strings

**Check for standard enums first:**
```bash
# Check if platform standard exists before creating custom enum
grep -E "status|Status|type|Type|channel|Channel" schema.graphql | \
  grep "String" | while read -r line; do

  FIELD=$(echo "$line" | grep -oP '\w+(?=:)')

  # Check if standard enum exists
  if grep -q "Standard.*${FIELD}" ~/.claude/agents/_reference/_shared/graphql/standards/standard-components.md; then
    echo "✓ Use platform standard for $FIELD"
  else
    echo "⚠️  Consider creating enum for $FIELD (or check if standard exists)"
  fi
done
```

### 7. Deprecated Entity Detection

**Check for deprecated entities:**
- Store → MDMLocation
- Legacy naming patterns

```bash
# Check for deprecated entities
if grep -q "type Store" schema.graphql; then
  if ! grep -q "@deprecated" schema.graphql; then
    echo "⚠️  Consider using MDMLocation instead of Store (modern entity)"
  fi
fi
```

### 8. Federation 2 Directive Validation

**Verify:**
- Use `type` with `@key` (not `extend type` - deprecated in Fed 2)
- NO @external directives
- @key on all entity references
- Type-level descriptions present

**Check:**
```bash
# Check for Federation 1.x patterns
if grep -q "extend type.*@key" schema.graphql; then
  echo "❌ Use 'type' instead of 'extend type' for Federation 2.x"
fi

if grep -q "@external" schema.graphql; then
  echo "❌ Remove @external directives (not needed in Federation 2.x)"
fi

# Check for type descriptions
grep "^type \w+" schema.graphql | while read -r line; do
  TYPE=$(echo "$line" | grep -oP 'type \K\w+')

  # Check if previous line is a description
  LINE_NUM=$(grep -n "^type $TYPE" schema.graphql | cut -d: -f1)
  PREV_LINE=$(sed -n "$((LINE_NUM-1))p" schema.graphql)

  if ! echo "$PREV_LINE" | grep -q '"""'; then
    echo "⚠️  Add description for type $TYPE"
  fi
done
```

### 9. Field Extension Validation

**Verify (Federation 2.11+):**
- Fields added to entities are ONLY in extending subgraph
- Owning subgraph doesn't pre-declare extended fields
- Input/output types exist only where needed

```bash
# Check for field extensions
grep -A 10 "type.*@key" schema.graphql | \
  grep -v "@key" | \
  grep -E "^\s+\w+:" | while read -r field; do

  FIELD_NAME=$(echo "$field" | grep -oP '\w+(?=:)')
  echo "✓ Field extension: $FIELD_NAME"
done
```

---

## Enhanced Validation Rules (v2.41 - Production Learnings)

The following 7 validation rules were added based on cart-service production migration learnings.

### 10. Custom Directive Definition Check (ERROR)

**Critical:** Directives must be defined in schema before usage.

**Check for:**
- Usage of `@contact`, `@pii`, or other custom directives
- Missing directive definitions before first usage
- Federation directives properly imported via `@link` (including `@policy`)

**Validation:**
```bash
# Extract all directives used in schema
USED_DIRECTIVES=$(grep -oE '@\w+' schema.graphql | sort -u | sed 's/@//')

# Check each directive is either:
# 1. Defined with "directive @name" declaration
# 2. Imported via @link directive

for directive in $USED_DIRECTIVES; do
  # Skip federation built-ins
  if [[ "$directive" =~ ^(key|shareable|override|external|provides|requires|inaccessible|tag|link)$ ]]; then
    continue
  fi

  # Check if defined
  if ! grep -q "directive @${directive}" schema.graphql; then
    echo "🔴 ERROR: Directive @${directive} used but not defined"
    echo "   Fix: Add directive definition before first usage"
  fi
done
```

**Auto-fix:**
```graphql
# Add missing directive definitions at top of schema
directive @contact(
  name: String!
  url: String
  description: String
) on SCHEMA

directive @pii(
  """PII classification level"""
  level: PIILevel!
) on FIELD_DEFINITION | ARGUMENT_DEFINITION | INPUT_FIELD_DEFINITION

enum PIILevel {
  PUBLIC
  INTERNAL
  STANDARD
  RESTRICTED
  REGULATED
}
```

**Impact:** **HIGH** - Prevents runtime errors from undefined directives

---

### 11. Minimal Import Strategy (WARN)

**Only import federation directives actually used in schema.**

**Check for:**
- Over-importing directives via `@link`
- Importing entire federation spec when only using `@key` and `@shareable`
- Unused directives in import list

**Validation:**
```bash
# Get imported directives from @link
IMPORTED=$(grep -oP '@link.*import:\s*\[\K[^\]]+' schema.graphql | tr -d '"' | tr ',' '\n' | grep '@' | sed 's/@//')

# Get actually used directives
USED=$(grep -oE '@(key|shareable|override|external|provides|requires|inaccessible|tag)\b' schema.graphql | sed 's/@//' | sort -u)

# Find unused imports
for directive in $IMPORTED; do
  if ! echo "$USED" | grep -q "^${directive}$"; then
    echo "⚠️  WARNING: Imported @${directive} but never used"
    echo "   Fix: Remove from @link import list"
  fi
done
```

**Best practice:**
```graphql
# ✅ GOOD: Import only what's used
extend schema
  @link(url: "https://specs.apollo.dev/federation/v2.9", import: ["@key", "@shareable"])

# ⚠️ WARN: Over-importing
extend schema
  @link(url: "https://specs.apollo.dev/federation/v2.9", import: ["@key", "@shareable", "@override", "@external", "@provides", "@requires"])
  # Only @key and @shareable are actually used
```

**Impact:** **MEDIUM** - Cleaner schema, avoid confusion

---

### 12. Duplicate Type Detection (WARN)

**Detect types with >80% field overlap that should be merged.**

**Check for:**
- Multiple types with similar field sets
- DRY violations (Address, AddressInput, ShippingAddress, BillingAddress)
- Opportunity to consolidate types

**Validation:**
```bash
# Extract all types and their fields
grep -A 20 "^type " schema.graphql | while IFS= read -r line; do
  if [[ "$line" =~ ^type\ ([A-Za-z]+) ]]; then
    CURRENT_TYPE="${BASH_REMATCH[1]}"
    FIELDS=""
  elif [[ "$line" =~ ^\ \ ([a-z][A-Za-z]+): ]]; then
    FIELDS="$FIELDS ${BASH_REMATCH[1]}"
  elif [[ "$line" == "}" && -n "$CURRENT_TYPE" ]]; then
    echo "$CURRENT_TYPE|$FIELDS"
    CURRENT_TYPE=""
  fi
done > /tmp/types.txt

# Compare types for similarity
# (Simplified - production would calculate Jaccard similarity)
```

**Examples:**
```graphql
# ⚠️ WARN: 85% field overlap between Address types
type ShippingAddress {
  street: String!
  city: String!
  state: String!
  postalCode: String!
  country: StandardCountry!
}

type BillingAddress {
  street: String!
  city: String!
  state: String!
  postalCode: String!
  country: StandardCountry!
  taxId: String  # Only difference
}

# ✅ BETTER: Single type with optional fields
type Address {
  street: String!
  city: String!
  state: String!
  postalCode: String!
  country: StandardCountry!
  taxId: String  # Optional for billing
  addressType: AddressType!
}

enum AddressType {
  SHIPPING
  BILLING
}
```

**Impact:** **MEDIUM** - Reduces schema bloat, improves maintainability

---

### 13. Service Boundary Validation (WARN)

**Queries should belong to the owning service, not extending services.**

**Check for:**
- Queries in extending subgraph that should be in owning subgraph
- Service boundary violations
- Data ownership clarity

**Validation:**
```bash
# Load entity registry
ENTITY_REGISTRY="~/.claude/agents/_reference/_shared/graphql/entity-registry.json"

# For each Query field, check if it queries an entity
grep -A 1 "type Query" schema.graphql | grep -E "^\s+\w+.*:" | while read -r query; do
  QUERY_NAME=$(echo "$query" | grep -oP '^\s+\K\w+')
  RETURN_TYPE=$(echo "$query" | grep -oP ':\s*\K\w+')

  # Check if return type is an entity
  OWNER=$(jq -r ".entities[] | select(.name == \"$RETURN_TYPE\") | .owner" "$ENTITY_REGISTRY" 2>/dev/null)

  if [[ -n "$OWNER" && "$OWNER" != "$CURRENT_SERVICE" ]]; then
    echo "⚠️  WARNING: Query $QUERY_NAME returns $RETURN_TYPE (owned by $OWNER)"
    echo "   Consider: Move query to $OWNER service or use federation to extend"
  fi
done
```

**Example:**
```graphql
# ⚠️ WARN: inventory-service querying Product (owned by product-service)
type Query {
  # This query belongs in product-service, not inventory-service
  productDetails(productId: ID!): Product

  # ✅ GOOD: Query for owned entity
  inventorySupply(productId: ID!, storeId: ID!): InventorySupply
}
```

**Impact:** **MEDIUM** - Clarifies service boundaries, prevents coupling

---

### 14. Platform Standard Detection (INFO)

**Identify custom scalars/enums that should become platform standards.**

**Check for:**
- Custom Email/PhoneNumber/URL scalars (high platform potential)
- Custom Percentage/Currency scalars (high platform potential)
- Cross-cutting enums used across business domains (HIGH priority)
- Domain-specific enums with reusability potential

**Cross-Cutting Enum Patterns (Auto-Propose):**
- `AvailabilityStatus`, `Availability`, `InventoryStatus` - Inventory/fulfillment
- `DiscountType`, `PromoType`, `PromotionType` - Pricing/promotions
- `PaymentStatus`, `PaymentMethod`, `PaymentType` - Payments
- `FulfillmentStatus`, `ShippingStatus`, `DeliveryStatus` - Fulfillment
- `OrderStatus`, `CartStatus`, `CheckoutStatus` - Commerce
- `NotificationType`, `AlertType`, `MessageType` - Notifications
- `AddressType`, `LocationType` - Geography
- `CustomerType`, `AccountType`, `UserType` - Identity

**Validation:**
```bash
# Detect custom scalars that may be platform candidates
grep "^scalar " schema.graphql | while read -r line; do
  SCALAR=$(echo "$line" | awk '{print $2}')

  # Check if this is a common pattern
  case "$SCALAR" in
    Email|EmailAddress|PhoneNumber|Phone|URL|URI|Percentage|Percent)
      echo "ℹ️  INFO: HIGH PRIORITY - Propose $SCALAR as platform standard"
      echo "   Action: Auto-generate STANDARD-COMPONENT-PROPOSAL-${SCALAR}.md"
      ;;
  esac
done

# Detect cross-cutting enums with high platform potential
grep "^enum " schema.graphql | while read -r line; do
  ENUM=$(echo "$line" | awk '{print $2}')

  # HIGH PRIORITY: Cross-cutting business domain enums
  case "$ENUM" in
    Availability*|Inventory*Status|Stock*)
      echo "🔴 CRITICAL: $ENUM is cross-cutting (inventory/fulfillment domain)"
      echo "   Action: Auto-generate STANDARD-COMPONENT-PROPOSAL-${ENUM}.md"
      echo "   Estimated services: 7+ (cart, product, inventory, fulfillment, search, store-ops)"
      ;;
    Discount*|Promo*Type|Promotion*)
      echo "🔴 CRITICAL: $ENUM is cross-cutting (pricing/promotions domain)"
      echo "   Action: Auto-generate STANDARD-COMPONENT-PROPOSAL-${ENUM}.md"
      echo "   Estimated services: 7+ (cart, promotions, pricing, loyalty, orders, analytics)"
      ;;
    Payment*|Billing*)
      echo "🔴 CRITICAL: $ENUM is cross-cutting (payment domain)"
      echo "   Action: Auto-generate STANDARD-COMPONENT-PROPOSAL-${ENUM}.md"
      echo "   Estimated services: 5+ (cart, order, payment, refund, fraud)"
      ;;
    Fulfillment*|Shipping*|Delivery*)
      echo "🔴 CRITICAL: $ENUM is cross-cutting (fulfillment domain)"
      echo "   Action: Auto-generate STANDARD-COMPONENT-PROPOSAL-${ENUM}.md"
      echo "   Estimated services: 5+ (order, fulfillment, shipping, tracking, returns)"
      ;;
    Order*|Cart*|Checkout*)
      echo "🟡 HIGH: $ENUM may be cross-cutting (commerce domain)"
      echo "   Consider: Platform standard if shared by cart, order, checkout services"
      ;;
    Notification*|Alert*|Message*)
      echo "🟡 HIGH: $ENUM may be cross-cutting (notifications domain)"
      echo "   Consider: Platform standard if shared by 3+ notification channels"
      ;;
    Address*|Location*)
      echo "🟡 MEDIUM: $ENUM may be cross-cutting (geography domain)"
      echo "   Consider: Check if MDM Location Team owns this"
      ;;
    *Status|*Type|*Category|*Priority)
      echo "ℹ️  INFO: $ENUM may be reusable across services"
      echo "   Review: Determine if used in 3+ services (propose if yes)"
      ;;
  esac
done
```

**Auto-Generate Proposals:**
When cross-cutting enums detected, automatically generate comprehensive proposal:
```markdown
# STANDARD-COMPONENT-PROPOSAL-AvailabilityStatus.md

**Date**: {current_date}
**Proposer**: {service_name} GraphQL migration
**Component Type**: Enum
**Priority**: P1 (High - cross-service reusability)

## Executive Summary
Propose `AvailabilityStatus` as platform standard for inventory availability.

**Rationale**: Cross-cutting concern used by cart, product, inventory, fulfillment, search, store-ops.

## Proposed Definition
```graphql
enum AvailabilityStatus {
  IN_STOCK
  OUT_OF_STOCK
  LOW_STOCK
  PRE_ORDER
  BACKORDERED
  DISCONTINUED
  COMING_SOON
}
```

## Business Use Cases
[Auto-populated from schema analysis]

## Cross-Service Impact
[Estimated 7+ services]

## Industry Patterns
[Reference: BigCommerce, Shopify, Adobe Commerce]
```

**Output Location:**
- `{output_dir}/standards_proposals/STANDARD-COMPONENT-PROPOSAL-{ComponentName}.md`
- Includes: Business use cases, cross-service impact, migration path, industry alignment

**Impact:** **LOW** - Informational, auto-generates platform proposals for review

---

### 15. Implicit Creation Pattern (INFO)

**Prefer implicit resource creation over explicit `create*` mutations.**

**Check for:**
- `createLineItem` instead of `addLineItem`
- `createCartItem` instead of adding to cart
- Explicit creation where implicit is more natural

**Validation:**
```bash
# Find mutations with "create" prefix
grep "type Mutation" -A 50 schema.graphql | grep -E "^\s+create\w+" | while read -r mutation; do
  MUTATION_NAME=$(echo "$mutation" | grep -oP '^\s+\K\w+')

  # Check if this is adding to a collection (implicit pattern)
  if [[ "$MUTATION_NAME" =~ create(Line|Cart|Wishlist|Favorite)Item ]]; then
    SUGGESTED=${MUTATION_NAME/create/add}
    echo "ℹ️  INFO: Consider implicit pattern for $MUTATION_NAME"
    echo "   Suggestion: Rename to ${SUGGESTED} (adds implicitly)"
  fi
done
```

**UX Improvement:**
```graphql
# ⚠️ EXPLICIT: User thinks about resource lifecycle
mutation {
  createLineItem(cartId: "123", input: {...}) {
    id
  }
}

# ✅ IMPLICIT: User thinks about intent
mutation {
  addLineItem(cartId: "123", input: {...}) {
    cart {  # Returns updated cart
      lineItems { ... }
    }
  }
}
```

**Impact:** **LOW** - Better UX, more intuitive API

---

### 16. @deprecated Best Practices (INFO)

**Deprecated fields must include clear migration guidance.**

**Check for:**
- `@deprecated` without reason
- Vague deprecation messages ("use new field")
- Missing replacement field reference

**Validation:**
```bash
# Find deprecated fields
grep -n "@deprecated" schema.graphql | while IFS=: read -r line_num content; do
  # Extract deprecation reason
  REASON=$(echo "$content" | grep -oP 'reason:\s*"\K[^"]+')

  # Check for migration guidance
  if [[ -z "$REASON" ]]; then
    echo "ℹ️  INFO: Line $line_num - @deprecated missing reason"
  elif ! [[ "$REASON" =~ (Use|use|See|see|Replaced|replaced) ]]; then
    echo "ℹ️  INFO: Line $line_num - Add migration guidance to deprecation"
    echo "   Current: \"$REASON\""
  fi
done
```

**Best practices:**
```graphql
# ❌ BAD: No guidance
type Product {
  name: String! @deprecated
}

# ⚠️ VAGUE: Unclear what to use
type Product {
  name: String! @deprecated(reason: "Use new field")
}

# ✅ GOOD: Clear migration path
type Product {
  name: String! @deprecated(reason: "Use displayName instead. Migration guide: https://wiki/product-name-migration")
  displayName: String!
}
```

**Impact:** **LOW** - Better developer experience, smoother migrations

---

## Automated Fixes

**Apply high-confidence fixes:**

```graphql
# BEFORE
type InventorySupply {
  id: ID!
  locationId: ID!  # ⚠️ Consider storeId to match MDMLocation @key
  arrivalDate: String!  # ⚠️ Consider Date scalar for type safety
}

# AFTER (when high confidence)
type InventorySupply @key(fields: "productId storeId") {
  productId: ID!
  storeId: ID!  # ✅ Matches MDMLocation @key field
  arrivalDate: Date!  # ✅ Type-safe date scalar
  location: MDMLocation!
}
```

## Output

### SCHEMA-VALIDATION-REPORT.md

Generate comprehensive validation report:

```markdown
# GraphQL Schema Validation Report

**Schema**: schema.graphql
**Generated**: 2026-04-02 14:30:00 UTC
**Validation Version**: 2.41 (16 rules)

---

## Executive Summary

- **Total Issues**: 12
  - 🔴 **ERROR**: 2 (MUST fix before deployment)
  - 🟡 **WARNING**: 7 (Should review)
  - ℹ️ **INFO**: 3 (Optional improvements)

- **Auto-Fixes Applied**: 5
- **Manual Review Required**: 4

**Schema Quality Score**: 85/100

---

## Validation Rules Applied (16 Total)

### Core Validation (Rules 1-9)
1. ✅ Field Naming Consistency
2. ✅ Proper Scalar Types (Date/DateTime)
3. ✅ Standard Components Validation (MANDATORY)
4. ✅ Entity Reference Validation
5. ✅ Specific ID Field Validation
6. ✅ String Type Detection (Enum Enforcement)
7. ✅ Deprecated Entity Detection
8. ✅ Federation 2 Directive Validation
9. ✅ Field Extension Validation

### Enhanced Validation (Rules 10-16 - v2.41 Production Learnings)
10. ✅ Custom Directive Definition Check (ERROR)
11. ✅ Minimal Import Strategy (WARN)
12. ✅ Duplicate Type Detection (WARN)
13. ✅ Service Boundary Validation (WARN)
14. ✅ Platform Standard Detection (INFO)
15. ✅ Implicit Creation Pattern (INFO)
16. ✅ @deprecated Best Practices (INFO)

---

## Issues Found

### 🔴 ERROR (2)

#### 1. Custom enum duplicates platform standard
- **Location**: Line 45, `enum OrderStatus`
- **Issue**: Custom OrderStatus enum duplicates StandardOrderStatus
- **Fix**: Replace with platform standard
- **Impact**: HIGH - Federation consistency

```diff
- enum OrderStatus {
-   PENDING
-   PROCESSING
-   SHIPPED
- }
+ # Use StandardOrderStatus from platform
```

#### 2. Missing @key on entity reference
- **Location**: Line 120, `type Product`
- **Issue**: Product entity missing @key directive
- **Fix**: Add @key(fields: "productId")
- **Impact**: HIGH - Federation requirement

```diff
- type Product {
+ type Product @key(fields: "productId") {
    productId: ID!
```

### 🟡 WARNING (7)

#### 1. Generic ID field
- **Location**: Line 78, `id: ID!`
- **Issue**: Generic 'id' should be specific 'storeId'
- **Fix**: Rename to match entity type
- **Impact**: MEDIUM - Naming consistency

```diff
  type Store {
-   id: ID!
+   storeId: ID!
```

#### 2. String for temporal data
- **Location**: Line 95, `arrivalDate: String!`
- **Issue**: Should use Date scalar for type safety
- **Fix**: Replace String! with Date!
- **Impact**: MEDIUM - Type safety

```diff
- arrivalDate: String!
+ arrivalDate: Date!
```

### ℹ️ INFO (3)

#### 1. Missing type description
- **Location**: Line 45, `type Product`
- **Issue**: No description comment
- **Fix**: Add """ description """
- **Impact**: LOW - Documentation

```diff
+ """Product catalog item"""
  type Product {
```

---

## Auto-Fixes Applied (5)

1. ✅ Renamed `id` → `productId` in Product type (Line 78)
2. ✅ Renamed `locationId` → `storeId` in InventorySupply (Line 95)
3. ✅ Replaced `String!` → `Date!` for arrivalDate (Line 98)
4. ✅ Added Date scalar definition (Line 5)
5. ✅ Removed @external directives (Fed 2.x) (Lines 120, 145)

---

## Manual Review Required (4)

1. ⚠️ **OrderStatus enum** - Confirm replacement with StandardOrderStatus
2. ⚠️ **Product @key** - Verify productId is correct key field
3. ⚠️ **Store deprecation** - Consider migrating to MDMLocation
4. ⚠️ **Custom scalars** - Review if Email/PhoneNumber should use platform scalars

---

## Standard Components Used

✅ **Platform Standards:**
- StandardLocale (locale fields)
- StandardCountry (country fields)
- StandardChannel (channel fields)

⚠️ **Custom Components:**
- OrderStatus (should use StandardOrderStatus)
- AvailabilityStatus (proposal pending)

---

## Federation Compliance

✅ **Federation 2.x Requirements:**
- ✅ Using `type` with `@key` (not `extend type`)
- ✅ No @external directives
- ✅ All entity references have @key
- ✅ Type-level descriptions present

⚠️ **Recommendations:**
- Add @shareable for fields used by multiple subgraphs
- Consider @inaccessible for internal fields

---

## Schema Quality Score: 85/100

**Breakdown:**
- Type Safety: 90/100 (mostly using proper scalars)
- Federation Compliance: 95/100 (minor @key issues)
- Standard Components: 70/100 (some custom duplicates)
- Documentation: 80/100 (most types have descriptions)
- Naming Consistency: 90/100 (specific IDs used)

**Grade**: B+ (Good - Ready for review with minor fixes)

---

## Next Steps

1. ✅ Review and approve auto-fixes
2. 📋 Manually fix 2 ERROR-level issues
3. 📋 Review 7 WARNING-level issues
4. 📋 Run `/validate-standard-components` for final check
5. ✅ Run `rover supergraph compose` to validate composition
6. 📋 Update schema with approved changes
```

## Example Usage

**Standalone validation:**
```bash
# Validate a schema file
/graphql:validate-schema schema.graphql

# Output: SCHEMA-VALIDATION-REPORT.md in current directory
```

**With custom output directory:**
```bash
/graphql:validate-schema schema.graphql --output migration-package/
```

**From seph-migrate-to-graphql skill:**
```bash
# Automatically invoked at Stage 4
/seph-migrate-to-graphql sephora/seo-service
# Stage 4 calls: /graphql:validate-schema schema.graphql
```

## Integration with Workflow

This command maps to **Stage 4** in the seph-migrate-to-graphql pipeline:

1. Stages 1-3: Discovery, analysis, and schema generation
2. **Stage 4: Schema validation** ← THIS COMMAND
3. Stages 5-9: Code generation, testing, planning, security, quality gate

**Outputs consumed by:**
- Stage 5: Implementation code generation (uses validated schema)
- Stage 9: Final validation checklist (references validation report)
- Stage 7: Migration roadmap (includes validation findings)

## Error Handling

**If schema file not found:**
```
❌ Schema file not found: schema.graphql
Searching for GraphQL schemas in current directory...

Found:
- src/schema/schema.graphql
- graphql/schema.gql

Which schema file should I validate?
```

**If validation fails:**
```
❌ Schema validation failed with 2 ERROR-level issues

See SCHEMA-VALIDATION-REPORT.md for details.

Critical issues:
1. Custom OrderStatus duplicates platform standard (Line 45)
2. Missing @key on Product entity (Line 120)

Fix these issues before proceeding to Stage 5.
```

**If /validate-standard-components not available:**
```
⚠️  Standard components validation skipped - skill not available
Manually check for platform standard duplicates in:
  ~/.claude/agents/_reference/_shared/graphql/standards/standard-components.md
```

## Best Practices

1. **Always run validation before composition:**
   - Validates schema structure
   - Catches standard component duplicates
   - Ensures federation compliance

2. **Review auto-fixes before applying:**
   - High-confidence fixes are suggested
   - Manual approval recommended for breaking changes
   - Test after applying fixes

3. **Address ERROR-level issues first:**
   - Blocking issues for federation
   - Standard component duplicates
   - Missing required directives

4. **Use validation report for reviews:**
   - Share with stakeholders
   - Track quality improvements
   - Document decision rationale

5. **Integrate with CI/CD:**
   - Run validation in pre-commit hooks
   - Fail builds on ERROR-level issues
   - Track schema quality score over time

## Version History

- **v2.42** (2026-04-02) - Enhanced Rule 14: Platform Standard Detection
  - Added cross-cutting enum detection patterns (AvailabilityStatus, DiscountType, etc.)
  - Auto-generate platform standard proposals for high-priority enums
  - Classify enums by business domain (inventory, pricing, payments, fulfillment)
  - Estimate cross-service reusability (7+ services for critical enums)
  - Output comprehensive proposals to `standards_proposals/` directory
  - Learning from cart-service migration: AvailabilityStatus and DiscountType identified

- **v2.41** (2026-03-31) - Enhanced validation rules (production learnings)
  - Rule 10: Custom Directive Definition Check (ERROR)
  - Rule 11: Minimal Import Strategy (WARN)
  - Rule 12: Duplicate Type Detection (WARN)
  - Rule 13: Service Boundary Validation (WARN)
  - Rule 14: Platform Standard Detection (INFO)
  - Rule 15: Implicit Creation Pattern (INFO)
  - Rule 16: @deprecated Best Practices (INFO)

- **v2.31** (2026-03-25) - Initial release
  - Core federation validation (Rules 1-9)
  - Standard component checking
  - Auto-fix suggestions
  - Schema quality scoring