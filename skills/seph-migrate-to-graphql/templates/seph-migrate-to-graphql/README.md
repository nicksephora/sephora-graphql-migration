# GraphQL Migration Templates

This directory contains markdown templates used by the `/seph-migrate-to-graphql` skill to generate migration documentation.

## Why Templates?

Previously, the skill.md file contained massive bash heredocs (over 1,700 lines of inline markdown), which bloated the prompt and made the skill harder to maintain. By extracting these into separate template files:

- **Reduced SKILL.md size**: Significant reduction in prompt tokens
- **Improved maintainability**: Templates can be updated independently without editing SKILL.md
- **Better clarity**: The skill logic is now focused on analysis and generation, not markdown formatting
- **Reusability**: Templates can potentially be reused by other skills or tools

## Template Files

### Core Migration Documents

| Template | Used in Stage | Placeholders | Description |
|----------|---------------|--------------|-------------|
| `MIGRATION-ROADMAP.md` | Stage 7 (migration-planner) | `{{REPO_NAME}}`, `{{GENERATED_DATE}}`, `{{ENDPOINTS_COUNT}}`, `{{SCHEMA_TYPES}}`, `{{SCHEMA_QUERIES}}`, `{{SCHEMA_MUTATIONS}}` | Comprehensive phased migration plan with timeline, success criteria, and rollback strategy |
| `REST-TO-GRAPHQL-MAPPING.md` | Stage 7 (migration-planner) | `{{REPO_NAME}}`, `{{GENERATED_DATE}}`, `{{ENDPOINT_MAPPINGS}}`, `{{DETAILED_MAPPINGS}}` | Side-by-side REST vs GraphQL mapping reference |
| `TEST-EXECUTION-GUIDE.md` | Stage 6 (test-generator) | None (static) | Guide for running generated tests across different frameworks |

## Placeholder Syntax

Templates use `{{PLACEHOLDER_NAME}}` syntax for variable substitution. The skill script replaces these at runtime using `sed`:

```bash
sed -i.bak "s/{{REPO_NAME}}/$REPO_NAME/g" MIGRATION-ROADMAP.md
```

## Usage in SKILL.md

### Stage 7: Migration Roadmap

```bash
# Generate roadmap from template (path relative to skill root)
TEMPLATE_PATH="templates/seph-migrate-to-graphql/MIGRATION-ROADMAP.md"
cp "$TEMPLATE_PATH" "$OUT_DIR/MIGRATION-ROADMAP.md"

# Replace placeholders
sed -i.bak "s/{{REPO_NAME}}/$REPO_NAME/g" "$OUT_DIR/MIGRATION-ROADMAP.md"
sed -i.bak "s/{{GENERATED_DATE}}/$GENERATED_DATE/g" "$OUT_DIR/MIGRATION-ROADMAP.md"
```

### Stage 7: REST-to-GraphQL Mapping

```bash
# Copy template and replace placeholders
cp "templates/seph-migrate-to-graphql/REST-TO-GRAPHQL-MAPPING.md" "$OUT_DIR/REST-TO-GRAPHQL-MAPPING.md"
sed -i.bak "s@{{ENDPOINT_MAPPINGS}}@$ENDPOINT_MAPPINGS@g" "$OUT_DIR/REST-TO-GRAPHQL-MAPPING.md"
```

### Stage 6: Test Execution Guide

```bash
cp "templates/seph-migrate-to-graphql/TEST-EXECUTION-GUIDE.md" "$OUT_DIR/TEST-EXECUTION-GUIDE.md"
```

## Maintaining Templates

When updating templates:

1. **Edit the template file** in `templates/seph-migrate-to-graphql/`, not the SKILL.md
2. **Use placeholders** for dynamic content: `{{VARIABLE_NAME}}`
3. **Test the skill** to ensure placeholder replacement works correctly
4. **Update this README** if adding new templates or placeholders

## Template Path Resolution

All template paths are relative to the skill root directory (`skills/enterprise-skills/seph-migrate-to-graphql/`).
