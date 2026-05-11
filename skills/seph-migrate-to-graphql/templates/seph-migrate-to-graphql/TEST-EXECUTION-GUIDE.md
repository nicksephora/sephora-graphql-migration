# Test Execution Guide

## Quick Start

```bash
# Run all tests
npm test                    # TypeScript/Jest
./gradlew test              # Java/Gradle

# Run with coverage
npm run test:ci             # TypeScript
./gradlew test jacocoTestReport  # Java

# Watch mode (development)
npm run test:watch          # TypeScript
```

## Test Categories

### 1. Resolver Unit Tests
**Location:** `__tests__/resolvers/` (TypeScript) or `src/test/java/.../resolvers/` (Java)

**Purpose:** Test resolvers in isolation with mocked dependencies

**Run:**
```bash
npm run test:unit           # TypeScript
./gradlew test --tests '*Resolver*'  # Java
```

**Coverage Target:** 100% of resolvers

---

### 2. Integration Tests
**Location:** `__tests__/integration/`

**Purpose:** Test full GraphQL operations end-to-end

**Run:**
```bash
npm run test:integration    # TypeScript
./gradlew integrationTest   # Java
```

**Coverage Target:** All critical user flows

---

### 3. Federation Tests
**Location:** `__tests__/federation/`

**Purpose:** Test entity resolution and federation directives

**Run:**
```bash
npm run test:federation     # TypeScript
./gradlew test --tests '*Federation*'  # Java
```

**Coverage Target:** All owned entities with @key

---

### 4. Performance Tests
**Location:** `__tests__/performance/`

**Purpose:** Test query complexity limits and DataLoader batching

**Run:**
```bash
npm run test:performance    # TypeScript
```

**Validates:**
- Query complexity limits enforced
- DataLoader batching works correctly
- N+1 queries prevented

---

### 5. Security Tests
**Location:** `__tests__/security/`

**Purpose:** Test authorization directives and PII protection

**Run:**
```bash
npm run test:security       # TypeScript
```

**Validates:**
- @protected directives enforced
- Unauthorized access denied
- PII masking in logs

---

## CI/CD Integration

### GitHub Actions

```yaml
- name: Run tests
  run: npm run test:ci

- name: Upload coverage
  uses: codecov/codecov-action@v3
  with:
    files: ./coverage/lcov.info
```

### GitLab CI

```yaml
test:
  script:
    - npm run test:ci
  artifacts:
    reports:
      coverage_report:
        coverage_format: cobertura
        path: coverage/cobertura-coverage.xml
```

---

## Coverage Thresholds

- **Branches:** 80%
- **Functions:** 90%
- **Lines:** 90%
- **Statements:** 90%

Thresholds configured in `jest.config.js` (TypeScript) or `build.gradle.kts` (Java).

---

## Debugging Tests

### TypeScript/Jest

```bash
# Run single test file
npm test User.test.ts

# Run tests matching pattern
npm test -- --testNamePattern="should fetch user"

# Debug with Node inspector
node --inspect-brk node_modules/.bin/jest --runInBand
```

### Java/JUnit

```bash
# Run single test class
./gradlew test --tests UserResolverTest

# Run single test method
./gradlew test --tests UserResolverTest.shouldFetchUserById

# Debug with Gradle
./gradlew test --debug-jvm
```

---

## Test Data

### Fixtures

Realistic test data generated using `@faker-js/faker` (TypeScript) or `java-faker` (Java).

**Location:** `__tests__/fixtures/` (TypeScript) or `src/test/java/.../fixtures/` (Java)

**Usage:**
```typescript
import { fixtures } from '../fixtures';

const user = fixtures.user();  // Random realistic user
const users = generateMany(fixtures.user, 10);  // 10 users
```

### Mocks

DataSource and DataLoader mocks provided in `__tests__/test-utils/`.

---

## Best Practices

1. **AAA Pattern:** Arrange-Act-Assert in every test
2. **One Assertion Per Test:** Focus tests on single behavior
3. **Descriptive Names:** Test names should describe expected behavior
4. **Realistic Data:** Use faker for test data, never hardcode
5. **Cleanup:** Reset mocks in `beforeEach`, cleanup in `afterAll`
6. **Isolation:** Each test should run independently

---

## Troubleshooting

### Tests fail with "Cannot find module"
- Run `npm install` or `./gradlew build`
- Check import paths match actual file structure

### Federation tests fail
- Ensure `@apollo/subgraph` is installed
- Verify schema has proper federation directives

### Coverage below threshold
- Run `npm test -- --coverage` to see coverage report
- Add tests for uncovered branches

---

## Next Steps

1. Run `npm test` to verify all tests pass
2. Check coverage report: `npm test -- --coverage`
3. Add custom tests for business-specific logic
4. Configure CI/CD pipeline with test scripts
