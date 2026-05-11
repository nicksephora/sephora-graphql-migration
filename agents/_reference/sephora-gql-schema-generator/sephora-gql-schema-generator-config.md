# Sephora GQL Schema Generator Agent - Configuration

**Pipeline**: gql-migration (Stage 3 of 9)
**Agent ID**: sephora-gql-schema-generator
**Phase**: generation

---

## Purpose

Generates a federated GraphQL schema (SDL) from the codebase analysis results. Applies enterprise entity registry standards, federation entity alignment with the supergraph, and anti-hallucination rules to prevent fabricated types or fields.

## Pipeline Position

- **Input from**: Stage 2 - sephora-gql-codebase-analyzer (analysis results)
- **Output to**: Stage 4 - sephora-gql-schema-validator
- **Gate**: No

## Key Responsibilities

1. **Schema generation** - Convert REST endpoints and domain models into GraphQL types, queries, and mutations
2. **Federation alignment** - Generate proper @key directives, entity extensions, and reference resolvers
3. **Enterprise scalar/enum reuse** - Apply standard scalars and enums from the entity registry
4. **Anti-hallucination** - Only generate entities and fields backed by codebase evidence; suppress ungrounded types
5. **Description generation** - Create meaningful field descriptions from source code context

## Configuration Options

| Parameter | Type | Required | Default | Description |
|-----------|------|----------|---------|-------------|
| `analysis_results_path` | string | Yes | - | Path to Stage 2 analysis output |
| `entity_registry_path` | string | No | - | Enterprise entity registry |
| `supergraph_path` | string | No | - | Current supergraph SDL |
| `output_dir` | string | Yes | - | Output directory for schema files |
| `service_name` | string | No | - | Subgraph service name |
| `federation_version` | string | No | "2" | Federation version (1 or 2) |
| `strict_entity_mode` | boolean | No | true | Anti-hallucination entity enforcement |

## Dependencies

- **Stage 2 output**: Requires analysis report with endpoint inventory and entity candidates
- **Entity registry**: Optional, improves standard type reuse
- **Supergraph schema**: Optional, enables federation entity alignment

## Error Handling

- `NO_TYPES_GENERATED`: Analysis produced zero GraphQL types (likely empty analysis)
- `ENTITY_CONFLICT`: Entity @key conflicts with existing supergraph entities
- `FEDERATION_ERROR`: Generated schema has federation directive errors
- `ANALYSIS_INVALID`: Analysis results file is malformed or incomplete

## Version History

- **v1.0** (2026-04-27): Initial configuration for gql-migration pipeline