---
description: Detect custom scalar and enum opportunities in migration analysis (Stage 2.5)
model: opus
allowed-tools: [Read, Write, Grep, Glob, Bash, AskUserQuestion]
---

## Path Resolution

Set `SKILL_ROOT` to the absolute path of the `seph-migrate-to-graphql` skill directory (grandparent of this command file). You know the absolute path of this file — go up two levels.

```bash
export SKILL_ROOT="<absolute-path-two-levels-up-from-this-command-file>"
```

> **TODO (PR B follow-up)**: This command references `$SKILL_ROOT/graph_context/sephora-standards.json` in several bash snippets. That JSON file is not produced by any current sync command — it predates the PR A/B split and was likely an aborted feature. After PR A, the canonical scalar/enum source is `~/.claude/agents/_reference/_shared/graphql/standards/standard-components.md` (Markdown, not JSON). The bash snippets below need to be rewritten to extract scalar/enum names by parsing standard-components.md (e.g., `grep -E '^scalar |^enum '`) instead of `jq` against a non-existent JSON file. Until that rewrite, this command will fail at the standards-loading step.


# Detect Scalar/Enum Opportunities (Stage 2, Step 2.5)

Analyze codebase and API specifications to identify opportunities for custom GraphQL scalars and standard enums.

## Purpose

Execute **Stage 2.5** from the seph-migrate-to-graphql pipeline: Detect New Scalar/Enum Opportunities.

**When to use:**
- After codebase analysis (Stage 2) completes
- Need to identify repeated patterns suitable for custom scalars
- Want to standardize status/category fields with enums
- Improving type safety and validation in GraphQL schema

**Integration:** Typically called by `/seph-migrate-to-graphql` after Stage 2 analysis is complete.

## Input Requirements

**Required:**
- Analysis results from Stage 2 (codebase analysis, OpenAPI spec, or GraphQL schema)
- Can be provided as JSON file or loaded from cache

**Optional:**
- Repository path (defaults to current working directory)
- Analysis source (graphql/openapi/code)

## Detection Strategy

### Phase 1: Custom Scalar Opportunities

Scan for patterns that would benefit from custom scalar types:

#### Date/Time Patterns
Look for fields with date/time semantics:
- `createdAt`, `updatedAt`, `timestamp`, `scheduledDate`
- String formats: ISO 8601, Unix timestamp, custom formats
- **Recommended scalars:** `DateTime`, `Date`, `Time`, `Duration`, `Timestamp`

```typescript
// Before (String)
createdAt: String  // "2026-03-30T10:15:00Z"

// After (Custom Scalar)
createdAt: DateTime  // Type-safe, validated ISO 8601
```

#### Format-Validated Strings
Identify domain-specific string formats:
- **SKU patterns:** `sku`, `productCode`, `itemNumber`
- **Tracking numbers:** `trackingNumber`, `shipmentId`, `orderNumber`
- **Coupon codes:** `couponCode`, `promoCode`, `discountCode`
- **Email addresses:** `email`, `contactEmail`
- **Phone numbers:** `phone`, `phoneNumber`, `mobile`
- **URLs:** `url`, `imageUrl`, `websiteUrl`

**Recommended scalars:** `SKU`, `TrackingNumber`, `CouponCode`, `Email`, `PhoneNumber`, `URL`

```typescript
// Before (String)
sku: String  // "123456789"

// After (Custom Scalar)
sku: SKU  // Validates format, prevents invalid SKUs
```

#### Numeric Constraints
Find numeric fields with business constraints:
- **Quantities:** `quantity`, `count`, `stock`, `available`
- **Percentages:** `discountPercent`, `taxRate`, `completion`
- **Ratings:** `rating`, `score`, `stars`
- **Prices/Money:** `price`, `amount`, `total`, `subtotal`

**Recommended scalars:** `PositiveInt`, `Percentage`, `Rating`, `Money`

```typescript
// Before (Int or Float)
discountPercent: Float  // Could be -10 or 150 (invalid)

// After (Custom Scalar)
discountPercent: Percentage  // Validates 0-100 range
```

#### Business Formats
Domain-specific validation patterns:
- **Hex colors:** `color`, `backgroundColor`, `brandColor`
- **IP addresses:** `ipAddress`, `clientIp`
- **JSON blobs:** `metadata`, `attributes`, `config`
- **Base64:** `encodedData`, `attachment`

**Recommended scalars:** `HexColor`, `IPAddress`, `JSON`, `Base64`

### Phase 2: Standard Enum Opportunities

Scan for fields with fixed value sets:

#### Status Fields
Look for status/state patterns:
- **Inventory:** `AVAILABLE`, `OUT_OF_STOCK`, `BACKORDERED`, `DISCONTINUED`
- **Fulfillment:** `PENDING`, `PROCESSING`, `SHIPPED`, `DELIVERED`, `CANCELLED`
- **Order:** `CREATED`, `CONFIRMED`, `FULFILLED`, `RETURNED`
- **Payment:** `PENDING`, `AUTHORIZED`, `CAPTURED`, `FAILED`, `REFUNDED`
- **Approval:** `DRAFT`, `PENDING_REVIEW`, `APPROVED`, `REJECTED`

**Detection heuristics:**
- Field names ending in `Status` or `State`
- String fields with limited distinct values (< 10)
- Documentation mentioning "possible values"

```typescript
// Before (String)
orderStatus: String  // "pending", "shipped", "DeliVERed" (inconsistent)

// After (Enum)
enum OrderStatus {
  PENDING
  PROCESSING
  SHIPPED
  DELIVERED
  CANCELLED
}

orderStatus: OrderStatus  // Type-safe, prevents typos
```

#### Category/Type Fields
Classify entities by type:
- **Location types:** `STORE`, `WAREHOUSE`, `DISTRIBUTION_CENTER`
- **Discount types:** `PERCENTAGE`, `FIXED_AMOUNT`, `BUY_X_GET_Y`
- **Product types:** `STANDARD`, `BUNDLE`, `DIGITAL`, `GIFT_CARD`
- **Channel types:** `WEB`, `MOBILE_APP`, `RETAIL_STORE`, `CALL_CENTER`

**Detection heuristics:**
- Field names ending in `Type` or `Category`
- Mutually exclusive classifications
- Values from controlled vocabulary

#### Priority/Severity Levels
Ordered classifications:
- **Priority:** `LOW`, `MEDIUM`, `HIGH`, `CRITICAL`
- **Severity:** `MINOR`, `MODERATE`, `MAJOR`, `CRITICAL`
- **Risk:** `LOW`, `MEDIUM`, `HIGH`

**Detection heuristics:**
- Field names containing `priority`, `severity`, `risk`, `level`
- Ordinal values (1-5 stars, P0-P4 priorities)

### Phase 3: Platform Standards Check

Before recommending new scalars/enums, check Sephora platform standards:

```bash
# Load standard scalars
STANDARD_SCALARS=$(jq -r '.scalars[].name' $SKILL_ROOT/graph_context/sephora-standards.json)

# Load standard enums
STANDARD_ENUMS=$(jq -r '.enums[].name' $SKILL_ROOT/graph_context/sephora-standards.json)

# Check if opportunity already exists as platform standard
if echo "$STANDARD_SCALARS" | grep -q "^$PROPOSED_SCALAR$"; then
  echo "✅ Use existing platform scalar: $PROPOSED_SCALAR"
else
  echo "💡 Propose new scalar: $PROPOSED_SCALAR"
fi
```

**Platform standards to prefer:**
- Use `DateTime` over custom date scalars
- Use `Money` over `Price` or `Amount`
- Use `ID` for all identifiers (never String)
- Use `StandardChannel` enum for channel fields
- Check `validate-standard-components` skill output

## Analysis Steps

### 1. Load Analysis Results

```bash
# From cache or provided file
if [ -f "$CACHE_FILE" ]; then
  ANALYSIS=$(cat "$CACHE_FILE")
else
  echo "❌ No analysis found - run Stage 2 first"
  exit 1
fi

# Extract data models
DATA_MODELS=$(echo "$ANALYSIS" | jq -r '.dataModels[]')
```

### 2. Scan for Scalar Patterns

```bash
# Date/Time fields
DATE_FIELDS=$(echo "$DATA_MODELS" | jq -r '
  .. |
  select(type == "object" and .name? and .type?) |
  select(.name | test("(created|updated|timestamp|date|time)"; "i")) |
  {type: .name, field: .name, currentType: .type}
')

# Format-validated strings
FORMAT_FIELDS=$(echo "$DATA_MODELS" | jq -r '
  .. |
  select(type == "object" and .name? and .type? == "string") |
  select(.name | test("(sku|email|phone|url|tracking|coupon)"; "i")) |
  {type: .name, field: .name, pattern: .format}
')

# Numeric constraints
NUMERIC_FIELDS=$(echo "$DATA_MODELS" | jq -r '
  .. |
  select(type == "object" and .name? and (.type? == "integer" or .type? == "number")) |
  select(.name | test("(quantity|percent|rating|price|amount)"; "i")) |
  {type: .name, field: .name, currentType: .type}
')
```

### 3. Scan for Enum Patterns

```bash
# Status fields
STATUS_FIELDS=$(echo "$DATA_MODELS" | jq -r '
  .. |
  select(type == "object" and .name? and .type? == "string") |
  select(.name | test("status|state"; "i")) |
  {type: .name, field: .name, possibleValues: .enum?}
')

# Category/Type fields
CATEGORY_FIELDS=$(echo "$DATA_MODELS" | jq -r '
  .. |
  select(type == "object" and .name? and .type? == "string") |
  select(.name | test("type|category|kind"; "i")) |
  {type: .name, field: .name, possibleValues: .enum?}
')
```

### 4. Analyze Field Usage

For each detected pattern:
- **Count occurrences** across all types
- **Extract distinct values** (for potential enums)
- **Identify services impacted** (which types use this field)
- **Calculate reuse benefit** (fields saved by using scalar/enum)

```bash
# Count SKU field usage
SKU_COUNT=$(echo "$DATA_MODELS" | jq -r '.. | select(.name? == "sku") | .name' | wc -l)
SKU_TYPES=$(echo "$DATA_MODELS" | jq -r '.. | select(.name? == "sku") | .type' | sort -u)

echo "SKU field usage:"
echo "  Occurrences: $SKU_COUNT"
echo "  Types using SKU: $SKU_TYPES"
```

### 5. Check Against Platform Standards

```bash
# Load Sephora standards
if [ -f "$SKILL_ROOT/graph_context/sephora-standards.json" ]; then
  PLATFORM_SCALARS=$(jq -r '.scalars[].name' $SKILL_ROOT/graph_context/sephora-standards.json)
  PLATFORM_ENUMS=$(jq -r '.enums[].name' $SKILL_ROOT/graph_context/sephora-standards.json)
else
  echo "⚠️  Sephora standards not found - recommendations may duplicate existing types"
fi

# Check overlap
for scalar in $PROPOSED_SCALARS; do
  if echo "$PLATFORM_SCALARS" | grep -q "^$scalar$"; then
    echo "  ✅ $scalar - Use existing platform scalar"
  else
    echo "  💡 $scalar - Propose as new platform scalar"
  fi
done
```

### 6. Generate Recommendations

For each opportunity:
- **Scalar/Enum name**
- **Pattern detected** (field name pattern)
- **Format/validation rules**
- **Example values** (3-5 examples)
- **Services impacted** (which services have these fields)
- **Reuse benefit** (fields unified, validation added, type safety gained)
- **Platform status** (existing standard vs. new proposal)

## Output

Generate `SCALAR-ENUM-OPPORTUNITIES.md` with:

```markdown
# Scalar & Enum Opportunities

## Summary
- **Custom Scalars Detected**: 8
- **Standard Enums Detected**: 5
- **Platform Standards Used**: 3
- **New Proposals**: 10
- **Total Fields Impacted**: 47

---

## Custom Scalar Opportunities

### 1. DateTime (Platform Standard - Use Existing)

**Pattern**: Date/time fields (createdAt, updatedAt, timestamp)

**Current Type**: String

**Proposed Type**: `DateTime` (ISO 8601 format)

**Validation**:
- Must be valid ISO 8601 format
- Examples: `2026-03-30T10:15:00Z`, `2026-03-30T10:15:00-07:00`

**Fields Impacted** (12):
- `Product.createdAt` (String → DateTime)
- `Product.updatedAt` (String → DateTime)
- `Order.createdAt` (String → DateTime)
- `Order.deliveryDate` (String → DateTime)
- `Campaign.startDate` (String → DateTime)
- `Campaign.endDate` (String → DateTime)
- ...

**Services Impacted**: product-service, order-service, promo-service

**Benefits**:
- ✅ Type-safe date handling
- ✅ Automatic timezone conversion
- ✅ Prevents invalid date formats
- ✅ **Platform standard** - Already available

**Recommendation**: **HIGH PRIORITY** - Use existing `DateTime` scalar from platform

---

### 2. SKU (New Proposal)

**Pattern**: Product SKU fields (sku, productCode, itemNumber)

**Current Type**: String

**Proposed Type**: `SKU` (custom scalar)

**Validation**:
- Format: 9-13 digit numeric string
- Examples: `123456789`, `1234567890123`

**Fields Impacted** (8):
- `Product.sku` (String → SKU)
- `OrderItem.sku` (String → SKU)
- `InventorySupply.sku` (String → SKU)
- `ProductVariant.sku` (String → SKU)
- ...

**Services Impacted**: product-service, order-service, inventory-service, cart-service

**Benefits**:
- ✅ Validates SKU format at API boundary
- ✅ Prevents invalid SKUs from entering system
- ✅ Type safety across 4 services
- ✅ Unified validation logic

**Recommendation**: **HIGH PRIORITY** - Propose as new platform scalar

**Implementation**:
```typescript
import { GraphQLScalarType, Kind } from 'graphql';

export const SKUScalar = new GraphQLScalarType({
  name: 'SKU',
  description: 'Sephora product SKU (9-13 digit numeric string)',
  serialize(value: unknown): string {
    if (typeof value !== 'string') {
      throw new Error('SKU must be a string');
    }
    if (!/^\d{9,13}$/.test(value)) {
      throw new Error('SKU must be 9-13 digits');
    }
    return value;
  },
  parseValue(value: unknown): string {
    if (typeof value !== 'string') {
      throw new Error('SKU must be a string');
    }
    if (!/^\d{9,13}$/.test(value)) {
      throw new Error('SKU must be 9-13 digits');
    }
    return value;
  },
  parseLiteral(ast): string {
    if (ast.kind !== Kind.STRING) {
      throw new Error('SKU must be a string');
    }
    if (!/^\d{9,13}$/.test(ast.value)) {
      throw new Error('SKU must be 9-13 digits');
    }
    return ast.value;
  },
});
```

---

### 3. Money (Platform Standard - Use Existing)

**Pattern**: Price/amount fields (price, amount, total, subtotal)

**Current Type**: Float or Int

**Proposed Type**: `Money` (platform scalar with currency)

**Validation**:
- Decimal precision: 2 decimal places
- Currency code: ISO 4217 (USD, CAD, EUR, etc.)
- Examples: `{ amount: 29.99, currency: "USD" }`

**Fields Impacted** (15):
- `Product.price` (Float → Money)
- `Order.total` (Float → Money)
- `Order.subtotal` (Float → Money)
- `Discount.amount` (Float → Money)
- ...

**Services Impacted**: product-service, order-service, promo-service, cart-service

**Benefits**:
- ✅ Prevents floating-point precision errors
- ✅ Includes currency information
- ✅ Type-safe money operations
- ✅ **Platform standard** - Already available

**Recommendation**: **HIGH PRIORITY** - Use existing `Money` scalar from platform

---

## Standard Enum Opportunities

### 1. OrderStatus (New Proposal)

**Pattern**: Order status fields

**Current Type**: String (inconsistent casing: "pending", "SHIPPED", "Delivered")

**Proposed Enum**:
```graphql
enum OrderStatus {
  CREATED
  CONFIRMED
  PROCESSING
  SHIPPED
  DELIVERED
  CANCELLED
  RETURNED
}
```

**Distinct Values Found** (from code/spec):
- "pending", "confirmed", "processing", "shipped", "delivered", "cancelled", "returned"

**Fields Impacted** (6):
- `Order.status` (String → OrderStatus)
- `Fulfillment.status` (String → OrderStatus)
- ...

**Services Impacted**: order-service, fulfillment-service

**Benefits**:
- ✅ Prevents typos ("deliverd", "shiped")
- ✅ Enforces consistent casing (SCREAMING_SNAKE_CASE)
- ✅ Type-safe status transitions
- ✅ GraphQL introspection shows valid values

**Recommendation**: **HIGH PRIORITY** - Propose as new platform enum

---

### 2. StandardChannel (Platform Standard - Use Existing)

**Pattern**: Channel/source fields

**Current Type**: String

**Proposed Enum**: `StandardChannel` (existing platform enum)

**Platform Values**:
```graphql
enum StandardChannel {
  WEB
  MOBILE_APP
  RETAIL_STORE
  CALL_CENTER
  PARTNER
}
```

**Fields Impacted** (4):
- `Order.channel` (String → StandardChannel)
- `Customer.registrationChannel` (String → StandardChannel)
- ...

**Services Impacted**: order-service, customer-service

**Benefits**:
- ✅ **Platform standard** - Already available
- ✅ Consistent channel values across all services
- ✅ Type safety

**Recommendation**: **HIGH PRIORITY** - Use existing `StandardChannel` enum from platform

---

## Implementation Priority

### P0: Use Existing Platform Standards (3)
1. ✅ `DateTime` scalar - 12 fields across 3 services
2. ✅ `Money` scalar - 15 fields across 4 services
3. ✅ `StandardChannel` enum - 4 fields across 2 services

### P1: High-Value New Proposals (5)
1. 💡 `SKU` scalar - 8 fields across 4 services
2. 💡 `OrderStatus` enum - 6 fields across 2 services
3. 💡 `Email` scalar - 5 fields across 3 services
4. 💡 `PhoneNumber` scalar - 4 fields across 2 services
5. 💡 `Percentage` scalar - 7 fields across 3 services

### P2: Medium-Value New Proposals (2)
1. 💡 `TrackingNumber` scalar - 2 fields in fulfillment-service
2. 💡 `InventoryStatus` enum - 3 fields in inventory-service

---

## Next Steps

1. **Use platform standards** - Update schema to use existing scalars/enums (P0)
2. **Propose new standards** - Submit P1 proposals to GraphQL architecture team
3. **Implement in schema** - Add scalar/enum definitions to schema
4. **Add validation** - Implement scalar validation logic
5. **Update resolvers** - Handle scalar parsing/serialization
6. **Migration plan** - Gradual rollout strategy for breaking changes

---

## Validation with Platform Standards

Run `/validate-standard-components` to verify:
- No duplicate scalar definitions
- Consistent use of platform enums
- Proper ID scalar usage
- Standard naming conventions
```

## Example Usage

```bash
# Auto-detect from cached analysis
/graphql:detect-scalar-enum-opportunities

# Specify analysis file
/graphql:detect-scalar-enum-opportunities --analysis=analysis.json

# Specify analysis source type
/graphql:detect-scalar-enum-opportunities --source=openapi
```

## Integration with /seph-migrate-to-graphql

This command is automatically called by `/seph-migrate-to-graphql` as **Stage 2.5** after codebase analysis (Stage 2) completes.

The skill workflow:
1. Stage 2: Codebase analysis generates structured data models
2. **Stage 2.5: This command** analyzes models for scalar/enum opportunities
3. Stage 3: Schema design incorporates recommended scalars/enums

## See Also

- `/validate-standard-components` - Validate against platform standards
- `/seph-migrate-to-graphql` - Complete migration workflow
- Sephora GraphQL Standards: `$SKILL_ROOT/graph_context/sephora-standards.json`