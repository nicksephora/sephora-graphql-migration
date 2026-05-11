# Sephora GQL Codebase Analyzer Agent - Configuration

**Pipeline**: gql-migration (Stage 2 of 9)
**Agent ID**: sephora-gql-codebase-analyzer
**Phase**: analysis

---

## Purpose

Performs deep codebase analysis to identify REST endpoints, domain entities, OpenAPI specifications, and opportunities to use enterprise standard scalars and enums. Produces an analysis report that drives schema generation in Stage 3.

## Pipeline Position

- **Input from**: Stage 1 - sephora-gql-repo-discovery (repo_path, entity_registry_path)
- **Output to**: Stage 3 - sephora-gql-schema-generator
- **Gate**: No

## Key Responsibilities

1. **REST endpoint discovery** - Scan controllers, routes, and annotations for HTTP endpoints
2. **Entity candidate identification** - Identify domain model classes that map to GraphQL types
3. **Scalar/enum matching** - Match fields against the enterprise entity registry for standard type reuse
4. **OpenAPI detection** - Locate and parse OpenAPI/Swagger specs for endpoint metadata
5. **Existing GraphQL detection** - Identify any existing GraphQL schemas or framework usage

## Configuration Options

| Parameter | Type | Required | Default | Description |
|-----------|------|----------|---------|-------------|
| `repo_path` | string | Yes | - | Path to cloned repository |
| `entity_registry_path` | string | No | - | Path to entity registry JSON |
| `analysis_cache_path` | string | No | - | Cache directory for intermediate results |
| `include_patterns` | array | No | Common source patterns | File globs to include |
| `exclude_patterns` | array | No | node_modules, build, etc. | File globs to exclude |
| `max_file_size_kb` | integer | No | 500 | Skip files larger than this |

## Dependencies

- **Stage 1 output**: Requires `repo_path` from sephora-gql-repo-discovery
- **Entity registry**: Optional but recommended for scalar/enum matching
- **Supergraph schema**: Optional, enables cross-subgraph entity detection

## Error Handling

- `REPO_EMPTY`: Repository has no analyzable source files
- `UNSUPPORTED_FRAMEWORK`: Framework not recognized (analysis continues with reduced coverage)
- `ANALYSIS_TIMEOUT`: Analysis took too long (partial results returned)
- `NO_ENDPOINTS_FOUND`: No REST endpoints found (may indicate wrong repo or unconventional patterns)

## Version History

- **v1.0** (2026-04-27): Initial configuration for gql-migration pipeline