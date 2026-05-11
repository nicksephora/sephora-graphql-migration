---
description: Generate complete, executable test suites for GraphQL services (Stage 6)
model: opus
allowed-tools: [Read, Write, Grep, Glob, Bash, AskUserQuestion]
---

## Path Resolution

Set `SKILL_ROOT` to the absolute path of the `seph-migrate-to-graphql` skill directory (grandparent of this command file). You know the absolute path of this file — go up two levels.

```bash
export SKILL_ROOT="<absolute-path-two-levels-up-from-this-command-file>"
```


# Command: `/graphql:generate-executable-tests`

## Purpose
Generate complete, executable test suites for GraphQL services that can run immediately without modification. Automatically detects framework and generates resolver tests, integration tests, federation tests, performance tests, and security tests with fixtures, utilities, and CI/CD configuration.

## Usage

```bash
/graphql:generate-executable-tests --schema-path <path> [--framework <framework>] [--output-dir <dir>]
```

### Parameters

- `--schema-path` (required) - Path to GraphQL schema file (e.g., `schema.graphql`)
- `--framework` (optional) - Target framework: `typescript`, `java`, `python`, `rust` (default: auto-detect)
- `--test-framework` (optional) - Test framework: `jest`, `vitest`, `junit5`, `pytest`, `cargo` (default: auto-detect)
- `--output-dir` (optional) - Test output directory (default: `__tests__/` for TS, `src/test/` for Java)
- `--coverage-threshold` (optional) - Minimum coverage percentage (default: 90% functions, 80% branches)

### Examples

```bash
# Auto-detect framework and generate tests
/graphql:generate-executable-tests --schema-path schema.graphql

# Explicit TypeScript/Jest
/graphql:generate-executable-tests --schema-path schema.graphql --framework typescript --test-framework jest

# Java/JUnit5 with custom output
/graphql:generate-executable-tests --schema-path schema.graphql --framework java --output-dir src/test/java

# Custom coverage thresholds
/graphql:generate-executable-tests --schema-path schema.graphql --coverage-threshold 95
```

## What It Does

### 1. Framework Detection

**Auto-detect from project files:**
- **TypeScript**: package.json present → Jest or Vitest
- **Java**: build.gradle/pom.xml present → JUnit 5
- **Python**: requirements.txt/pyproject.toml present → pytest
- **Rust**: Cargo.toml present → cargo test

**Test framework selection:**
- TypeScript: Jest 30.x (default) or Vitest
- Java: JUnit 5 + DGS Test
- Python: pytest with Strawberry test utilities
- Rust: cargo test with async-graphql test utilities

### 2. Test Categories Generated

**5 test categories** with complete implementations:

1. **Resolver Unit Tests** (`__tests__/resolvers/`)
   - Test each resolver in isolation
   - Mock all dependencies (DataSources, Loaders)
   - 100% resolver coverage target
   - AAA pattern (Arrange-Act-Assert)

2. **Integration Tests** (`__tests__/integration/`)
   - Full GraphQL operation execution
   - Test complete query/mutation flows
   - Validate response structure
   - Error handling scenarios

3. **Federation Tests** (`__tests__/federation/`)
   - Entity resolution via `_entities` query
   - Batch entity loading validation
   - Cross-service query patterns
   - Reference resolver tests

4. **Performance Tests** (`__tests__/performance/`)
   - Query complexity limit validation
   - DataLoader batching verification
   - Response time benchmarks
   - Concurrent request handling

5. **Security Tests** (`__tests__/security/`)
   - Authorization directive enforcement
   - PII masking validation
   - Authentication requirement tests
   - Rate limiting compliance

### 3. Test Infrastructure

**Fixtures** (`__tests__/fixtures/`):
```typescript
// Auto-generated using @faker-js/faker
export const fixtures = {
  user: () => ({
    id: faker.string.uuid(),
    email: faker.internet.email(),
    firstName: faker.person.firstName(),
    lastName: faker.person.lastName(),
    createdAt: faker.date.past().toISOString()
  }),

  createUserInput: () => ({
    email: faker.internet.email(),
    firstName: faker.person.firstName(),
    lastName: faker.person.lastName()
  })
};

export const generateMany = <T>(generator: () => T, count: number): T[] => {
  return Array.from({ length: count }, generator);
};
```

**Test Utilities** (`__tests__/test-utils/`):
```typescript
// mockContext.ts - Mock GraphQL context
export const mockContext = (overrides = {}): GraphQLContext => ({
  dataSources: {},
  loaders: {},
  user: null,
  requestId: 'test-request-id',
  ...overrides
});

// createTestServer.ts - Apollo Server test instance
export async function createTestServer() {
  const schema = buildSubgraphSchema({ typeDefs, resolvers });
  const server = new ApolloServer({ schema });
  await server.start();
  return server;
}
```

### 4. CI/CD Integration

**Jest Configuration** (`jest.config.js`):
```javascript
module.exports = {
  preset: 'ts-jest',
  testEnvironment: 'node',
  roots: ['<rootDir>/__tests__'],
  collectCoverageFrom: ['src/**/*.ts', '!src/generated/**'],
  coverageThresholds: {
    global: {
      branches: 80,
      functions: 90,
      lines: 90,
      statements: 90
    }
  }
};
```

**GitHub Actions** (`.github/workflows/test.yml`):
```yaml
name: Tests
on: [push, pull_request]

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with:
          node-version: 20
      - run: npm ci
      - run: npm run test:ci
      - run: npm run test:coverage
```

**GitLab CI** (`.gitlab-ci.yml`):
```yaml
test:
  stage: test
  image: node:20
  script:
    - npm ci
    - npm run test:ci
  coverage: '/All files[^|]*\|[^|]*\s+([\d\.]+)/'
  artifacts:
    reports:
      coverage_report:
        coverage_format: cobertura
        path: coverage/cobertura-coverage.xml
```

### 5. Package Scripts

**package.json scripts** (TypeScript):
```json
{
  "scripts": {
    "test": "jest",
    "test:watch": "jest --watch",
    "test:ci": "jest --ci --coverage --maxWorkers=2",
    "test:coverage": "jest --coverage",
    "test:unit": "jest __tests__/resolvers",
    "test:integration": "jest __tests__/integration",
    "test:federation": "jest __tests__/federation",
    "test:performance": "jest __tests__/performance",
    "test:security": "jest __tests__/security"
  }
}
```

**build.gradle scripts** (Java):
```groovy
test {
    useJUnitPlatform()
    testLogging {
        events "passed", "skipped", "failed"
    }
}

jacocoTestReport {
    reports {
        xml.required = true
        html.required = true
    }
}

jacocoTestCoverageVerification {
    violationRules {
        rule {
            limit {
                minimum = 0.90
            }
        }
    }
}
```

## Generated Test Examples

### TypeScript/Jest: Resolver Unit Test

```typescript
import { userResolvers } from '../../src/resolvers/User';
import { mockContext } from '../test-utils/mockContext';
import { fixtures } from '../fixtures';

describe('User Resolvers', () => {
  describe('Query.user', () => {
    it('should fetch user by ID', async () => {
      // Arrange
      const userId = 'user-123';
      const expectedUser = fixtures.user();
      expectedUser.id = userId;

      const mockDataSource = {
        getUserById: jest.fn().mockResolvedValue(expectedUser)
      };

      const context = mockContext({
        dataSources: { users: mockDataSource }
      });

      // Act
      const result = await userResolvers.Query.user(
        {},
        { id: userId },
        context,
        {} as any
      );

      // Assert
      expect(result).toEqual(expectedUser);
      expect(mockDataSource.getUserById).toHaveBeenCalledWith(userId);
      expect(mockDataSource.getUserById).toHaveBeenCalledTimes(1);
    });
  });
});
```

### TypeScript/Jest: Integration Test

```typescript
import { gql } from 'graphql-tag';
import { createTestServer } from '../test-utils/createTestServer';

describe('User Integration Tests', () => {
  let server: ApolloServer;

  beforeAll(async () => {
    server = await createTestServer();
  });

  afterAll(async () => {
    await server.stop();
  });

  it('should fetch user with all fields', async () => {
    const query = gql`
      query GetUser($userId: ID!) {
        user(id: $userId) {
          id
          email
          firstName
          lastName
        }
      }
    `;

    const response = await server.executeOperation({
      query,
      variables: { userId: 'user-123' }
    });

    expect(response.body.kind).toBe('single');
    if (response.body.kind === 'single') {
      expect(response.body.singleResult.errors).toBeUndefined();
      expect(response.body.singleResult.data?.user).toMatchObject({
        id: 'user-123',
        email: expect.stringMatching(/^[\w.-]+@[\w.-]+\.\w+$/),
        firstName: expect.any(String),
        lastName: expect.any(String)
      });
    }
  });
});
```

### TypeScript/Jest: Federation Test

```typescript
import { gql } from 'graphql-tag';
import { createTestServer } from '../test-utils/createTestServer';

describe('Federation Entity Resolution', () => {
  it('should resolve User entity by ID', async () => {
    const query = gql`
      query($_representations: [_Any!]!) {
        _entities(representations: $_representations) {
          ... on User {
            id
            email
            firstName
          }
        }
      }
    `;

    const representations = [
      { __typename: 'User', id: 'user-123' }
    ];

    const response = await server.executeOperation({
      query,
      variables: { _representations: representations }
    });

    expect(response.body.kind).toBe('single');
    if (response.body.kind === 'single') {
      expect(response.body.singleResult.errors).toBeUndefined();
      expect(response.body.singleResult.data?._entities).toHaveLength(1);
      expect(response.body.singleResult.data?._entities[0]).toMatchObject({
        id: 'user-123',
        email: expect.any(String)
      });
    }
  });
});
```

### Java/JUnit5: Resolver Test

```java
@SpringBootTest
@DgsAutoConfiguration
class UserResolverTest {

    @Autowired
    DgsQueryExecutor queryExecutor;

    @MockBean
    UserDataSource userDataSource;

    @Test
    void shouldFetchUserById() {
        // Arrange
        String userId = "user-123";
        User expectedUser = User.builder()
            .id(userId)
            .email("test@example.com")
            .firstName("John")
            .lastName("Doe")
            .build();

        when(userDataSource.getUserById(userId))
            .thenReturn(Mono.just(expectedUser));

        // Act
        User user = queryExecutor.executeAndExtractJsonPath(
            "query { user(id: \"" + userId + "\") { id email firstName lastName } }",
            "data.user"
        );

        // Assert
        assertThat(user).isNotNull();
        assertThat(user.getId()).isEqualTo(userId);
        assertThat(user.getEmail()).isEqualTo("test@example.com");
        verify(userDataSource, times(1)).getUserById(userId);
    }
}
```

### Python/pytest: Resolver Test

```python
import pytest
from unittest.mock import AsyncMock, MagicMock
from src.resolvers.user import user_resolver
from tests.fixtures import create_user

@pytest.mark.asyncio
async def test_user_query():
    # Arrange
    user_id = "user-123"
    expected_user = create_user(id=user_id)

    mock_data_source = AsyncMock()
    mock_data_source.get_user_by_id.return_value = expected_user

    context = MagicMock()
    context.data_sources = {"users": mock_data_source}

    # Act
    result = await user_resolver(
        root=None,
        info=MagicMock(context=context),
        id=user_id
    )

    # Assert
    assert result == expected_user
    mock_data_source.get_user_by_id.assert_called_once_with(user_id)
```

## Coverage Thresholds

**Default targets:**
- **Functions**: 90%
- **Branches**: 80%
- **Lines**: 90%
- **Statements**: 90%

**Resolver coverage**: 100% (all queries, mutations, field resolvers must be tested)

**Federation coverage**: 100% of entities with @key must have entity resolution tests

## Generated Artifacts

### Directory Structure (TypeScript)

```
__tests__/
├── resolvers/
│   ├── User.test.ts
│   ├── Product.test.ts
│   └── Order.test.ts
├── integration/
│   ├── user.integration.test.ts
│   ├── product.integration.test.ts
│   └── order.integration.test.ts
├── federation/
│   ├── entity-resolution.test.ts
│   ├── batch-loading.test.ts
│   └── cross-service.test.ts
├── performance/
│   ├── query-complexity.test.ts
│   ├── dataloader-batching.test.ts
│   └── response-time.test.ts
├── security/
│   ├── authorization.test.ts
│   ├── pii-masking.test.ts
│   └── rate-limiting.test.ts
├── fixtures/
│   └── index.ts
└── test-utils/
    ├── mockContext.ts
    └── createTestServer.ts

jest.config.js
.github/workflows/test.yml
package.json (updated with test scripts)
```

### Directory Structure (Java)

```
src/test/java/com/sephora/service/
├── resolvers/
│   ├── UserResolverTest.java
│   ├── ProductResolverTest.java
│   └── OrderResolverTest.java
├── integration/
│   ├── UserIntegrationTest.java
│   └── ProductIntegrationTest.java
├── federation/
│   └── EntityResolutionTest.java
├── performance/
│   └── QueryComplexityTest.java
├── security/
│   └── AuthorizationTest.java
└── fixtures/
    └── TestFixtures.java

build.gradle (updated with test configuration)
```

### `TEST-EXECUTION-GUIDE.md`

Comprehensive guide with:
- Quick start commands
- Test category descriptions
- Coverage requirements
- Debugging tips
- CI/CD integration examples
- Troubleshooting common issues

## Framework-Specific Features

### TypeScript/Jest
- `@faker-js/faker` for realistic test data
- `@apollo/server` test utilities
- `graphql-tag` for query definitions
- Coverage reports in HTML and LCOV formats

### Java/JUnit5
- Netflix DGS test framework
- Mockito for mocking
- AssertJ for fluent assertions
- JaCoCo for coverage reporting

### Python/pytest
- `pytest-asyncio` for async tests
- `pytest-mock` for mocking
- Strawberry test utilities
- `pytest-cov` for coverage

### Rust/cargo test
- `async-graphql` test utilities
- `tokio::test` for async tests
- Built-in mocking with traits
- `cargo-tarpaulin` for coverage

## Integration with Workflow

This command is automatically invoked by `/seph-migrate-to-graphql` at Stage 6.

Can also be run standalone:
```bash
/graphql:generate-executable-tests --schema-path path/to/schema.graphql
```

## Requirements

- GraphQL schema file (`.graphql`)
- Project uses supported framework (TypeScript, Java, Python, Rust)
- Write access to test directory

## Success Criteria

- All test categories generated (5 categories)
- Test configuration files created (jest.config.js, build.gradle, etc.)
- Test utilities and fixtures generated
- Coverage thresholds configured (90% functions, 80% branches)
- CI/CD workflow files created
- Package scripts updated
- Tests executable immediately with `npm test` / `./gradlew test` / `pytest` / `cargo test`
- TEST-EXECUTION-GUIDE.md generated

## Version History

- **v1.0** (2026-03-31) - Initial release
  - Auto-framework detection (TypeScript, Java, Python, Rust)
  - 5 test categories (resolver, integration, federation, performance, security)
  - Complete test infrastructure (fixtures, utilities, mocks)
  - CI/CD integration (GitHub Actions, GitLab CI)
  - Coverage thresholds (90% functions, 80% branches)
  - Executable tests with zero configuration
  - TEST-EXECUTION-GUIDE.md with comprehensive documentation
