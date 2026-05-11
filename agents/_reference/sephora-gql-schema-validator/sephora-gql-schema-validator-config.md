# Sephora GQL Schema Validator Agent - Configuration

**Pipeline**: gql-migration (Stage 4 of 9)
**Agent ID**: sephora-gql-schema-validator
**Phase**: validation
**Gate**: Yes (blocks pipeline on failure after max retries)

---

## Purpose

Validates the generated GraphQL schema against 16 quality and compliance rules, then checks supergraph composition compatibility via Rover CLI or local composition. This is the first gate stage -- schema must pass validation before code generation proceeds.

## Pipeline Position

- **Input from**: Stage 3 - sephora-gql-schema-generator (generated schema)
- **Output to**: Stage 5 - sephora-gql-code-generator
- **Gate**: Yes -- failure blocks the pipeline
- **Retry**: Up to 3 attempts with `fix_schema_and_retry` strategy

## Key Responsibilities

1. **16-rule validation** - Check naming conventions, nullability, descriptions, federation directives, pagination, error patterns, etc.
2. **Supergraph composition** - Run `rover subgraph check` or local composition to verify the schema composes cleanly
3. **Quality scoring** - Calculate a 0-1 quality score based on rule pass rate
4. **Fix suggestions** - Provide actionable fix suggestions for each failing rule
5. **Schema auto-fix** - On retry, attempt to fix schema issues before re-validating

## Configuration Options

| Parameter | Type | Required | Default | Description |
|-----------|------|----------|---------|-------------|
| `schema_path` | string | Yes | - | Path to schema SDL to validate |
| `skill_root` | string | Yes | - | Skill root for loading validation rules |
| `service_name` | string | No | - | Subgraph name for composition check |
| `graph_ref` | string | No | - | GraphOS graph ref for remote composition |
| `strict_mode` | boolean | No | true | Treat warnings as errors |
| `retry_attempt` | integer | No | 0 | Current retry attempt (max 3) |

## Dependencies

- **Stage 3 output**: Requires generated schema SDL file
- **Rover CLI**: Optional, for remote supergraph composition check
- **Validation rules**: Loaded from `skill_root/data/validation-rules/`

## Error Handling

- `SCHEMA_PARSE_ERROR`: Schema SDL cannot be parsed (syntax error)
- `COMPOSITION_FAILED`: Schema does not compose with the supergraph
- `CRITICAL_RULE_VIOLATION`: One or more critical validation rules failed
- `MAX_RETRIES_EXCEEDED`: Schema failed validation after 3 fix-and-retry attempts

## Version History

- **v1.0** (2026-04-27): Initial configuration for gql-migration pipeline