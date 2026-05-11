---
description: Generate security and compliance validation for GraphQL schemas (Stage 8)
model: opus
allowed-tools: [Read, Write, Grep, Glob, Bash, AskUserQuestion]
---

## Path Resolution

Set `SKILL_ROOT` to the absolute path of the `seph-migrate-to-graphql` skill directory (grandparent of this command file). You know the absolute path of this file — go up two levels.

```bash
export SKILL_ROOT="<absolute-path-two-levels-up-from-this-command-file>"
```


# Command: `/graphql:generate-security-validation`

## Purpose
Standalone security and compliance validation for GraphQL schemas. Scans for PII fields, validates CCPA compliance, generates authorization recommendations, and creates data masking utilities.

## Usage

```bash
/graphql:generate-security-validation --schema-path <path> --subgraph-name <name> [--strict-mode] [--output-dir <dir>]
```

### Parameters

- `--schema-path` (required) - Path to GraphQL schema file (e.g., `schema.graphql`)
- `--subgraph-name` (required) - Subgraph identifier for context ID assignment
- `--strict-mode` (optional) - Enable FAIL status for any PII detection (default: false)
- `--output-dir` (optional) - Directory for generated reports (default: `security-validation/`)

### Examples

```bash
# Basic validation
/graphql:generate-security-validation --schema-path schema.graphql --subgraph-name user-service

# Strict mode (FAIL on any PII)
/graphql:generate-security-validation --schema-path schema.graphql --subgraph-name user-service --strict-mode

# Custom output directory
/graphql:generate-security-validation --schema-path schema.graphql --subgraph-name user-service --output-dir ./security/
```

## What It Does

### 1. PII Detection (25+ Patterns)

**High-Risk PII** (RESTRICTED access):
- `ssn`, `socialSecurity`, `socialSecurityNumber`
- `creditCard`, `cardNumber`, `cvv`, `securityCode`
- `driversLicense`, `passport`
- `bankAccount`, `routingNumber`
- `medicalInfo`, `healthData`

**Standard PII** (PROTECTED access):
- `email`, `emailAddress`
- `phone`, `phoneNumber`, `mobileNumber`
- `firstName`, `lastName`, `fullName`
- `address`, `street`, `city`, `zipCode`, `zip`
- `birthDate`, `dateOfBirth`, `dob`
- `ipAddress`, `deviceId`

**Retail-Specific PII** (STANDARD access):
- `loyaltyNumber`, `rewardsId`, `loyaltyAccount`
- `purchaseHistory`, `orders`
- `wishlist`, `favorites`
- `beautyProfile`, `skinType`, `skinConcerns`, `allergies`

### 2. CCPA Compliance Validation

**Right to Know (Transparency)**:
- Verify query exists for user data retrieval (e.g., `user(id: ID!): User`)
- Check that PII fields have descriptions
- Validate `@contact` directive with privacy team info

**Right to Delete (Data Deletion)**:
- Check for `deleteUser` mutation
- Verify cascading deletion coverage (related entities)
- Document retention requirements

**Right to Opt-Out (Sale of Personal Information)**:
- Detect `ccpaOptOut` field and mutation
- Validate opt-out date tracking
- Check third-party data sharing restrictions

**Data Security**:
- Verify authorization directives on sensitive fields (`@policy`)
- Validate `@pii` classification levels on PII fields
- Validate access control patterns

### 3. Authorization Recommendations

Generates directive suggestions by PII level:

- **PUBLIC**: No directives needed
- **INTERNAL**: `@policy(policies: [["loggedIn"]])`
- **STANDARD**: `@policy(policies: [["loggedIn"]])` + `@pii(level: STANDARD)`
- **RESTRICTED**: `@policy(policies: [["loggedIn"]])` + `@pii(level: RESTRICTED)`
- **REGULATED**: `@policy(policies: [["loggedIn"]])` + `@pii(level: REGULATED)`

**Note**:
- Sephora uses `@policy` directive imported from Federation (not `@requiresScopes`)
- The `@policy` directive uses double-array bracket notation for policy names
- **Sephora Policies** (in order of restriction):
  - `@authenticated` - All users (logged in + anonymous). Use instead of `@requiresScopes(scopes: [["client"]])`
  - `@policy(policies: [["loggedIn"]])` - **DEFAULT** for authenticated users
  - `@policy(policies: [["recognized2"]])` - Alternative (requires engineering review)
  - `@policy(policies: [["recognized3"]])` - Alternative (requires engineering review)

### 4. Data Masking Utilities

Generates framework-specific masking code:

**TypeScript/Apollo Server**:
```typescript
// masking-utilities.ts
export const maskPII = {
  email: (email: string): string => {...},
  ssn: (ssn: string): string => {...},
  creditCard: (cc: string): string => {...},
  phone: (phone: string): string => {...},
  name: (name: string): string => {...},
  loyaltyNumber: (num: string): string => {...}
};

export function maskObject(obj: any): any {...}
```

**Java/DGS**:
```java
// PIIMasking.java
public class PIIMasking {
  public static String maskEmail(String email) {...}
  public static String maskSSN(String ssn) {...}
  public static String maskCreditCard(String cc) {...}
  public static String maskPhone(String phone) {...}
  public static String maskName(String name) {...}
  public static String maskLoyaltyNumber(String num) {...}
}
```

**Python/Strawberry**:
```python
# pii_masking.py
def mask_email(email: str) -> str: ...
def mask_ssn(ssn: str) -> str: ...
def mask_credit_card(cc: str) -> str: ...
def mask_phone(phone: str) -> str: ...
def mask_name(name: str) -> str: ...
def mask_loyalty_number(num: str) -> str: ...
```

**Rust/async-graphql**:
```rust
// pii_masking.rs
pub fn mask_email(email: &str) -> String {...}
pub fn mask_ssn(ssn: &str) -> String {...}
pub fn mask_credit_card(cc: &str) -> String {...}
pub fn mask_phone(phone: &str) -> String {...}
pub fn mask_name(name: &str) -> String {...}
pub fn mask_loyalty_number(num: &str) -> String {...}
```

## Generated Artifacts

### `SECURITY-VALIDATION-REPORT.md`

Executive summary with deployment recommendation:

```markdown
# Security Validation Report

## Executive Summary
- **Total PII fields detected**: 42
- **High-Risk PII**: 3 (ssn, creditCard, medicalInfo)
- **Standard PII**: 28 (email, phone, name, address)
- **Retail-Specific PII**: 11 (loyaltyNumber, beautyProfile, purchaseHistory)
- **Authorization Coverage**: 67% (28/42 fields protected)
- **CCPA Compliance Score**: 75% (3/4 requirements met)
- **Overall Security Score**: 71/100
- **Status**: ⚠️ WARN - Address P1 issues before production

## Critical Issues (Production Blockers)

### 🔴 P0: Payment Card Data Detection
- **Fields**: `User.creditCardNumber`, `Order.cardNumber`
- **Action**: Remove fields, use tokenization (Stripe, Braintree)
- **Impact**: PCI-DSS non-compliance, data breach risk
- **Timeline**: Immediate

###🔴 P0: High-Risk PII Missing Classification
- **Fields**: `User.ssn` (no @pii directive)
- **Action**: Add `@pii(level: RESTRICTED)` directive
- **Impact**: PII classification violation, compliance risk
- **Timeline**: Before production

## High Priority Issues

### ⚠️ P1: Missing Authorization Directives
- **Fields**: 14 PII fields without @policy
- **Fix**: Add `@policy(policies: [["loggedIn"]])` to standard PII
- **Timeline**: This sprint

### ⚠️ P1: Missing CCPA Opt-Out
- **Missing**: `ccpaOptOut` field and `setCCPAOptOut` mutation
- **Impact**: CCPA non-compliance for California users
- **Timeline**: This sprint

## Compliance Status

### CCPA (California Consumer Privacy Act)
| Requirement | Status | Notes |
|-------------|--------|-------|
| Right to Know | ✅ PASS | user(id: ID!) query exists |
| Right to Delete | ❌ FAIL | Missing deleteUser mutation |
| Right to Opt-Out | ❌ FAIL | No ccpaOptOut field |
| Non-Discrimination | ✅ PASS | No premium tiers |
| Data Security | ⚠️ WARN | Missing directives on 14 fields |

**Score**: 75% (3/4 requirements met)

### State Privacy Laws (VA, CO, CT, UT)
| Requirement | Status | Notes |
|-------------|--------|-------|
| Consent Management | ⚠️ WARN | Partial (email only) |
| Opt-Out Targeting | ❌ FAIL | No ccpaOptOut field |
| Data Minimization | ✅ PASS | Schema is minimal |
| Purpose Limitation | ✅ PASS | Clear field purposes |

### PCI-DSS (Payment Card Industry)
| Requirement | Status | Notes |
|-------------|--------|-------|
| No Card Storage | ❌ FAIL | creditCardNumber detected |
| Tokenization | ❌ FAIL | Use tokens only |
| Encryption | ⚠️ WARN | Missing @encrypted |
| Access Control | ⚠️ WARN | Missing @policy |

## Recommendations

### Priority Matrix
| Priority | Issue | Impact | Effort | Timeline |
|----------|-------|--------|--------|----------|
| P0 | Remove credit card fields | High | 2h | Immediate |
| P0 | Add SSN encryption | High | 4h | This week |
| P1 | Add @protected directives | Med | 2h | This sprint |
| P1 | Implement CCPA opt-out | Med | 4h | This sprint |
| P2 | Add deleteUser mutation | Med | 8h | Next sprint |

## Next Steps
1. ⛔ Fix P0 issues immediately (credit card removal, SSN encryption)
2. 📋 Schedule P1 fixes for this sprint (authorization, CCPA opt-out)
3. 🔍 Security review before production launch
4. 📄 Legal review of CCPA compliance implementation

## Deployment Recommendation
⚠️ **WARN** - Address P0 and P1 issues before production deployment.
```

### `security-summary.json`

Machine-readable output for CI/CD integration:

```json
{
  "status": "WARN",
  "pii_detection": {
    "total_fields": 42,
    "high_risk": 3,
    "standard": 28,
    "retail_specific": 11,
    "fields_by_type": {
      "ssn": ["User.ssn"],
      "creditCard": ["User.creditCardNumber", "Order.cardNumber"],
      "email": ["User.email", "User.contactEmail"],
      "phone": ["User.phone", "User.mobileNumber"],
      "loyaltyNumber": ["User.loyaltyAccount.number"]
    }
  },
  "authorization_coverage": {
    "total_pii_fields": 42,
    "protected_fields": 28,
    "coverage_percentage": 67,
    "missing_directives": [
      "User.email",
      "User.phone",
      "User.firstName"
    ]
  },
  "ccpa_compliance": {
    "score": 75,
    "requirements": {
      "right_to_know": true,
      "right_to_delete": false,
      "right_to_opt_out": false,
      "data_security": false
    }
  },
  "critical_issues": [
    {
      "priority": "P0",
      "category": "PCI-DSS",
      "issue": "Payment card fields detected",
      "fields": ["User.creditCardNumber", "Order.cardNumber"],
      "action": "Remove fields, use tokenization"
    },
    {
      "priority": "P0",
      "category": "Encryption",
      "issue": "High-risk PII missing encryption",
      "fields": ["User.ssn"],
      "action": "Add @encrypted directive"
    }
  ],
  "deployment_recommendation": "WARN"
}
```

### `data-masking/`

Generated masking utilities by framework:

- `typescript/pii-masking.ts` - TypeScript/Apollo Server utilities
- `java/PIIMasking.java` - Java/DGS utilities
- `python/pii_masking.py` - Python/Strawberry utilities
- `rust/pii_masking.rs` - Rust/async-graphql utilities

### `directives-patch.graphql`

Suggested schema additions:

```graphql
# Security & Privacy Directives
extend schema
  @link(url: "https://specs.apollo.dev/federation/v2.9",
        import: ["@key", "@shareable", "@requires", "@provides", "@inaccessible", "@tag", "@policy", "@authenticated"])

directive @pii(
  """PII classification level"""
  level: PIILevel!
) on FIELD_DEFINITION | ARGUMENT_DEFINITION | INPUT_FIELD_DEFINITION

enum PIILevel {
  PUBLIC      # Public information, no restrictions
  INTERNAL    # Internal use, requires authentication
  STANDARD    # Standard PII, user can access own data
  RESTRICTED  # High-risk PII, admin access only
  REGULATED   # PCI/HIPAA, compliance access only
}

# Apply to schema
extend type User @key(fields: "id") {
  # High-risk PII
  ssn: String
    @policy(policies: [["loggedIn"]])
    @pii(level: RESTRICTED)

  # Standard PII
  email: String!
    @policy(policies: [["loggedIn"]])
    @pii(level: STANDARD)

  firstName: String!
    @policy(policies: [["loggedIn"]])
    @pii(level: STANDARD)

  phoneNumber: String
    @policy(policies: [["loggedIn"]])
    @pii(level: STANDARD)

  # CCPA compliance
  ccpaOptOut: Boolean!
    @policy(policies: [["loggedIn"]])
  ccpaOptOutDate: DateTime
}

# CCPA Mutations
extend type Mutation {
  """
  Delete user account and all associated personal information.
  CCPA Compliance: Completes deletion within 45 days.
  Retention: Transaction records kept for 7 years (IRS requirement).
  """
  deleteUser(id: ID!): UserDeletionResult!
    @policy(policies: [["loggedIn"]])

  """
  Set CCPA opt-out status for sale of personal information.
  When true, data cannot be shared with third parties for marketing.
  """
  setCCPAOptOut(userId: ID!, optOut: Boolean!): User!
    @policy(policies: [["loggedIn"]])

  """
  Create NCR cart for in-store checkout.
  Available to all users (logged in + anonymous).
  """
  createNcrCart(input: NcrCartInput!): Cart!
    @authenticated
}

type UserDeletionResult {
  success: Boolean!
  deletionRequestId: ID!
  estimatedCompletionDate: DateTime!
  retainedData: [RetainedDataReason!]!
}

enum RetainedDataReason {
  TAX_COMPLIANCE      # IRS 7-year retention
  LEGAL_HOLD          # Active litigation
  FRAUD_PREVENTION    # Security investigation
  WARRANTY_SUPPORT    # Product warranty period
}
```

## Validation Status

**✅ PASS** - All checks passed, ready for deployment
- All PII fields identified and categorized
- Authorization directives applied to all HIGH/CRITICAL PII
- CCPA compliance requirements met (4/4)
- No high-risk PII without encryption
- Data masking utilities generated

**⚠️ WARN** - Warnings detected, review required before deployment
- Some PII fields missing authorization directives
- CCPA compliance partially met (2-3/4 requirements)
- Recommended improvements available

**❌ FAIL** - Critical failures, DO NOT deploy
- Payment card data detected in schema (PCI-DSS violation)
- High-risk PII without `@pii` classification (compliance violation)
- Missing critical CCPA requirements (0-1/4 met)
- Production blockers present

## Integration with Workflow

This command is automatically invoked by `/seph-migrate-to-graphql` at Stage 8.

Can also be run standalone:
```bash
/graphql:generate-security-validation --schema-path path/to/schema.graphql --subgraph-name my-service
```

## Requirements

- GraphQL schema file (`.graphql`)
- Node.js 18+ (for masking utility generation)
- Write access to output directory

## Success Criteria

- All PII fields identified and categorized by sensitivity level
- CCPA compliance status calculated (0-100% score)
- Authorization directives recommended for all HIGH/CRITICAL PII
- Data masking utilities generated for target framework
- Security validation report generated with deployment recommendation
- No production blockers (P0 issues) present

## Version History

- **v1.3** (2026-04-06) - Policy hierarchy and @authenticated directive
  - Added `@authenticated` directive for all users (replaces `@requiresScopes(scopes: [["client"]])`)
  - Documented Sephora policy hierarchy: `@authenticated` < `loggedIn` < `recognized2` < `recognized3`
  - Default recommendation: `@policy(policies: [["loggedIn"]])` for authenticated users
  - Note `recognized2` and `recognized3` as alternatives requiring engineering review

- **v1.2** (2026-04-06) - Aligned with actual Sephora implementation
  - Removed `@encrypted` directive (not used at Sephora)
  - Updated all examples to use actual Sephora policy pattern: `[["loggedIn"]]`
  - Removed fake policies (UserRead, UserWrite, AdminOnly, etc.)
  - `@policy` imported from Federation, not custom-defined
  - Updated to reflect cart-service actual implementation

- **v1.1** (2026-04-02) - Sephora @policy directive integration
  - Changed authorization directive from `@requiresScopes`/`@protected` to `@policy`
  - Updated all examples to use `@policy(policies: [["PolicyName"]])`
  - Policy names: "loggedIn", "recognized2", "recognized3"
  - Integrates with Sephora enterprise authorization system

- **v1.0** (2026-03-31) - Initial release
  - 25+ PII detection patterns (USA retail context)
  - CCPA compliance validation (4 requirements)
  - State privacy law checks (VA, CO, CT, UT)
  - PCI-DSS validation
  - Authorization recommendations by PII level
  - Data masking utilities for 4 frameworks (TypeScript, Java, Python, Rust)
  - Machine-readable JSON output for CI/CD
  - Deployment recommendation (PASS/WARN/FAIL)
