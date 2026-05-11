# Sephora GQL Migration Planner Agent - Configuration

**Pipeline**: gql-migration (Stage 7 of 9)
**Agent ID**: sephora-gql-migration-planner
**Phase**: planning

---

## Purpose

Creates a comprehensive migration plan including REST-to-GraphQL endpoint mapping, phased migration roadmap, REST deprecation timeline, and client impact analysis. Synthesizes outputs from all prior stages into an actionable migration strategy.

## Pipeline Position

- **Input from**: Stage 6 - sephora-gql-test-generator (test report) and earlier stage outputs
- **Output to**: Stage 8 - sephora-gql-security-analyzer
- **Gate**: No

## Key Responsibilities

1. **REST-to-GraphQL mapping** - Map every REST endpoint to its GraphQL query/mutation equivalent
2. **Migration roadmap** - Create a phased migration plan with complexity-based ordering
3. **Deprecation plan** - Define REST endpoint deprecation timeline and sunset headers
4. **Client impact analysis** - Identify downstream consumers and assess migration effort per client
5. **Strategy recommendation** - Recommend migration strategy (strangler-fig, parallel-run, or big-bang)

## Configuration Options

| Parameter | Type | Required | Default | Description |
|-----------|------|----------|---------|-------------|
| `schema_path` | string | Yes | - | Validated schema SDL |
| `analysis_results_path` | string | Yes | - | Stage 2 analysis output |
| `validation_reports_path` | string | No | - | Stage 4 validation report |
| `skill_root` | string | No | - | Skill root directory |
| `deprecation_timeline_weeks` | integer | No | 12 | REST deprecation window |
| `migration_strategy` | string | No | strangler-fig | Preferred strategy |

## Dependencies

- **Stage 2 output**: Codebase analysis with REST endpoint inventory
- **Stage 4 output**: Schema validation report (quality context)
- **Stage 5 output**: Implementation code (integration point mapping)
- **Stage 6 output**: Test report (test coverage context)

## Error Handling

- `SCHEMA_NOT_FOUND`: Schema SDL file not found
- `ANALYSIS_NOT_FOUND`: Codebase analysis results not found
- `MAPPING_INCOMPLETE`: Some REST endpoints could not be mapped to GraphQL operations
- `NO_REST_ENDPOINTS`: No REST endpoints found in analysis (nothing to migrate)

## Version History

- **v1.0** (2026-04-27): Initial configuration for gql-migration pipeline