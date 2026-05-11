# Sephora GQL Code Generator Agent - Configuration

**Pipeline**: gql-migration (Stage 5 of 9)
**Agent ID**: sephora-gql-code-generator
**Phase**: generation

---

## Purpose

Generates implementation code from the validated GraphQL schema, including resolvers, DataLoader implementations for batched entity resolution, error formatting middleware, and federation tracing configuration. Supports multiple frameworks and languages.

## Pipeline Position

- **Input from**: Stage 4 - sephora-gql-schema-validator (validated schema)
- **Output to**: Stage 6 - sephora-gql-test-generator
- **Gate**: No

## Key Responsibilities

1. **Resolver generation** - Create resolver functions for all queries, mutations, and entity reference resolvers
2. **DataLoader generation** - Implement DataLoaders for batched data fetching to prevent N+1 queries
3. **Error formatting** - Generate standardized error formatting middleware
4. **Federation tracing** - Configure Apollo Federation inline tracing
5. **Server setup** - Generate server bootstrap configuration for the target framework

## Configuration Options

| Parameter | Type | Required | Default | Description |
|-----------|------|----------|---------|-------------|
| `schema_path` | string | Yes | - | Path to validated schema SDL |
| `output_dir` | string | Yes | - | Output directory for implementation |
| `framework` | string | No | apollo-server | Target GraphQL framework |
| `language` | string | No | typescript | Target programming language |
| `include_dataloader` | boolean | No | true | Generate DataLoaders |
| `include_error_formatting` | boolean | No | true | Generate error middleware |
| `include_federation_tracing` | boolean | No | true | Include federation tracing |

## Dependencies

- **Stage 4 output**: Requires validated schema SDL that passed all 16 rules
- **Entity registry**: Optional, for scalar resolver generation
- **Analysis results**: Optional, provides REST endpoint mapping context

## Error Handling

- `SCHEMA_INVALID`: Schema file cannot be parsed or was not validated
- `UNSUPPORTED_FRAMEWORK`: Requested framework is not supported
- `CODE_GENERATION_FAILED`: Code generation failed for one or more resolvers
- `TEMPLATE_ERROR`: Code template rendering error

## Version History

- **v1.0** (2026-04-27): Initial configuration for gql-migration pipeline