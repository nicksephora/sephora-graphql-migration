# Sephora GQL Security Analyzer Agent - Configuration

**Pipeline**: gql-migration (Stage 8 of 9)
**Agent ID**: sephora-gql-security-analyzer
**Phase**: validation

---

## Purpose

Performs security and compliance validation on the GraphQL schema and generated implementation. Checks for PII field exposure, CCPA/PCI-DSS compliance, GraphQL-specific attack vectors (depth attacks, introspection exposure), and produces cost/performance estimates for the migration.

## Pipeline Position

- **Input from**: Stage 7 - sephora-gql-migration-planner (migration plan)
- **Output to**: Stage 9 - sephora-gql-quality-gate
- **Gate**: No (findings reported to quality gate for final decision)

## Key Responsibilities

1. **PII detection** - Scan schema fields for personally identifiable information exposure
2. **Compliance validation** - Check against CCPA, PCI-DSS, and other configured frameworks
3. **GraphQL security patterns** - Validate depth limiting, query complexity, introspection controls, rate limiting
4. **Cost analysis** - Estimate operational cost of running the GraphQL subgraph
5. **Performance analysis** - Estimate latency impact and identify potential bottlenecks

## Configuration Options

| Parameter | Type | Required | Default | Description |
|-----------|------|----------|---------|-------------|
| `schema_path` | string | Yes | - | Schema SDL to analyze |
| `service_name` | string | Yes | - | Service name for reporting |
| `strict_mode` | boolean | No | true | Treat PII/compliance warnings as errors |
| `endpoint_count` | integer | No | - | Operation count for cost estimation |
| `compliance_frameworks` | array | No | [CCPA, PCI-DSS] | Frameworks to validate |
| `pii_field_patterns` | array | No | Common PII patterns | Additional PII field patterns |

## Dependencies

- **Stage 3/4 output**: Validated schema SDL
- **Stage 5 output**: Implementation code (optional, for deeper security analysis)
- **Stage 7 output**: Migration plan (optional, for threat surface analysis)

## Error Handling

- `SCHEMA_NOT_FOUND`: Schema SDL file not found
- `COMPLIANCE_CHECK_FAILED`: Compliance validation engine error
- `PII_CRITICAL_EXPOSURE`: Critical PII exposure detected (blocks in strict mode)
- `ANALYSIS_ERROR`: Security analysis engine encountered an error

## Version History

- **v1.0** (2026-04-27): Initial configuration for gql-migration pipeline