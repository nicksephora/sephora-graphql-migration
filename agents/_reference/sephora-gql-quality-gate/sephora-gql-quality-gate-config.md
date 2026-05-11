# Sephora GQL Quality Gate Agent - Configuration

**Pipeline**: gql-migration (Stage 9 of 9)
**Agent ID**: sephora-gql-quality-gate
**Phase**: validation
**Gate**: Yes (final gate before delivery)

---

## Purpose

Performs the final quality gate validation across 11 quality checks, runs a self-correction audit to detect hallucinations and inconsistencies, and determines whether the migration package is ready for delivery. This is the last stage before the migration output is presented to the user.

## Pipeline Position

- **Input from**: Stage 8 - sephora-gql-security-analyzer (security report) and all prior stage outputs
- **Output to**: Delivery (migration package presented to user)
- **Gate**: Yes -- failure blocks delivery of the migration package

## Key Responsibilities

1. **11-point quality check** - Validate schema quality, code completeness, test coverage, security posture, federation compliance, documentation, migration plan, performance targets, entity registry compliance, naming conventions, and error handling
2. **Self-correction audit** - Re-examine all generated artifacts for hallucinated types/fields, cross-artifact inconsistencies, and missing required artifacts
3. **Delivery manifest** - Produce a manifest of all migration package contents
4. **Summary report** - Generate a human-readable summary of the migration package and quality assessment

## Configuration Options

| Parameter | Type | Required | Default | Description |
|-----------|------|----------|---------|-------------|
| `migration_dir` | string | Yes | - | Root migration output directory |
| `schema_path` | string | Yes | - | Validated schema SDL |
| `skill_root` | string | No | - | Skill root for quality criteria |
| `strict_mode` | boolean | No | true | Any check failure blocks delivery |

## Dependencies

- **All prior stage outputs**: Aggregates validation, security, test, and migration plan reports
- **Schema SDL**: For self-correction audit (cross-references against implementation)
- **Quality criteria**: Loaded from `skill_root/data/quality-criteria/`

## Error Handling

- `MIGRATION_DIR_MISSING`: Migration output directory not found or empty
- `CRITICAL_CHECK_FAILED`: One or more critical quality checks failed
- `SELF_CORRECTION_FAILED`: Self-correction audit detected unrecoverable issues
- `INCOMPLETE_PACKAGE`: Required migration artifacts are missing

## Version History

- **v1.0** (2026-04-27): Initial configuration for gql-migration pipeline