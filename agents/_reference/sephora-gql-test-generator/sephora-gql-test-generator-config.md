# Sephora GQL Test Generator Agent - Configuration

**Pipeline**: gql-migration (Stage 6 of 9)
**Agent ID**: sephora-gql-test-generator
**Phase**: generation

---

## Purpose

Generates comprehensive test suites for the GraphQL migration, including federation integration tests, resolver unit tests, performance benchmark tests, and error handling tests. Tests are executable and designed to validate the generated implementation against the schema.

## Pipeline Position

- **Input from**: Stage 5 - sephora-gql-code-generator (implementation code)
- **Output to**: Stage 7 - sephora-gql-migration-planner
- **Gate**: No

## Key Responsibilities

1. **Federation tests** - Test entity resolution, `_service` SDL exposure, `_entities` query handling
2. **Resolver tests** - Unit tests for each resolver with mocked data sources
3. **Performance tests** - Benchmark tests for query complexity limits and response time targets
4. **Error handling tests** - Validate error formatting, null propagation, and partial failure behavior
5. **Test fixtures** - Generate realistic test data based on entity registry and domain models

## Configuration Options

| Parameter | Type | Required | Default | Description |
|-----------|------|----------|---------|-------------|
| `schema_path` | string | Yes | - | Path to validated schema SDL |
| `implementation_dir` | string | Yes | - | Path to generated implementation |
| `supergraph_path` | string | No | - | Supergraph schema for federation tests |
| `entity_registry_path` | string | No | - | Entity registry for test data generation |
| `test_framework` | string | No | jest | Target test framework |
| `include_federation_tests` | boolean | No | true | Generate federation tests |
| `include_performance_tests` | boolean | No | true | Generate perf benchmarks |

## Dependencies

- **Stage 5 output**: Requires generated implementation code (resolvers, DataLoaders)
- **Schema SDL**: Validated schema from Stage 4
- **Supergraph schema**: Optional, enables federation integration tests

## Error Handling

- `SCHEMA_NOT_FOUND`: Schema SDL file not found at specified path
- `IMPLEMENTATION_NOT_FOUND`: Implementation directory is empty or missing
- `UNSUPPORTED_FRAMEWORK`: Test framework not supported for the target language
- `GENERATION_FAILED`: Test generation failed for one or more test categories

## Version History

- **v1.0** (2026-04-27): Initial configuration for gql-migration pipeline