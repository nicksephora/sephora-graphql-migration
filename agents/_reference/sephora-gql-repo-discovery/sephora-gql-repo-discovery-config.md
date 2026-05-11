# Sephora GQL Repo Discovery Agent - Configuration

**Pipeline**: gql-migration (Stage 1 of 9)
**Agent ID**: sephora-gql-repo-discovery
**Phase**: analysis

---

## Purpose

Resolves user input (repository URL, name, or search term) into a cloned local repository ready for analysis. Loads the enterprise entity registry (standard scalars, enums, shared types) and optionally syncs supergraph context from Apollo GraphOS.

## Pipeline Position

- **Input from**: User (repo URL, name, or search term)
- **Output to**: Stage 2 - sephora-gql-codebase-analyzer
- **Gate**: No (discovery failures are reported but do not block retry)

## Key Responsibilities

1. **Repository resolution** - Accept URL, org/repo name, or search term; clone or locate the repo locally
2. **Entity registry loading** - Load the enterprise entity registry from the skill's data directory
3. **Graph context sync** - Optionally fetch the current supergraph schema from Apollo GraphOS via Rover CLI
4. **Analysis cache setup** - Initialize the analysis cache directory for downstream stages

## Configuration Options

| Parameter | Type | Required | Default | Description |
|-----------|------|----------|---------|-------------|
| `repo_url` | string | One of three | - | Full GitHub URL |
| `repo_name` | string | One of three | - | org/repo format |
| `search_term` | string | One of three | - | GitHub search term |
| `skill_root` | string | Yes | - | Path to skill root directory |
| `graph_ref` | string | No | - | Apollo GraphOS graph reference |
| `github_orgs` | array | No | ["AcmeCorp"] | GitHub orgs to search |
| `clone_depth` | integer | No | 1 | Git shallow clone depth |

## Dependencies

- **GitHub CLI (gh)**: Required for repository search and clone
- **Rover CLI**: Optional, for supergraph schema sync
- **Entity registry**: Loaded from `skill_root/data/entity-registry.json`

## Error Handling

- `REPO_NOT_FOUND`: Repository does not exist or is not accessible
- `CLONE_FAILED`: Git clone operation failed (network, permissions)
- `GRAPH_SYNC_FAILED`: Apollo GraphOS sync failed (non-blocking, continues without supergraph context)
- `ENTITY_REGISTRY_MISSING`: Entity registry file not found at expected path

## Version History

- **v1.0** (2026-04-27): Initial configuration for gql-migration pipeline