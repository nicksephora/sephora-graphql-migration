# Migration Skill Non-Interactive Mode Guide

**Date:** 2026-04-02
**Skill Version:** 2.43+

---

## Overview

The `/seph-migrate-to-graphql` skill now supports **non-interactive mode** for CI/CD pipelines and batch processing.

---

## Usage

### Interactive Mode (Default)

```bash
/seph-migrate-to-graphql https://github.com/sephora/cart-service
/seph-migrate-to-graphql cart-service
```

- Prompts for coordination decisions at Step 4A
- Allows user to select related services for coordinated migration
- Best for exploratory, one-off migrations

### Non-Interactive Mode

```bash
/seph-migrate-to-graphql --no-prompt https://github.com/sephora/cart-service
/seph-migrate-to-graphql --auto cart-service
```

- Skips all interactive prompts
- Automatically selects "Migrate independently" for coordination
- Continues with standard single-service migration flow
- Best for CI/CD, batch processing, automated analysis

---

## When to Use Non-Interactive Mode

**✅ Use `--no-prompt` when:**
- Running in CI/CD pipelines (GitHub Actions, GitLab CI)
- Batch processing multiple services
- Automating migration analysis
- Quick exploration without coordination decisions
- Scripted workflows requiring no user intervention

**❌ Avoid `--no-prompt` when:**
- First-time migration analysis (coordination may benefit from review)
- Services with known strong coupling to other services
- Multi-service migrations requiring coordinated schema design

---

## What Changes in Non-Interactive Mode

### Step 4A: Migration Coordination Discovery

**Interactive Mode:**
- Identifies related services (shared entities, foreign keys, API dependencies)
- Prompts user with multi-select options
- Documents selected coordination strategy

**Non-Interactive Mode:**
- Identifies related services (same analysis)
- **Automatically selects:** "Migrate independently"
- Documents coordination opportunities for future reference
- Notes that coordination can be added post-migration

### All Other Steps

Behavior is **identical** in both modes:
- Graph context sync (if stale)
- Codebase analysis with caching
- Scalar/enum detection
- Schema generation
- Validation and testing
- Implementation code generation
- Artifact generation

---

## Example: CI/CD Pipeline

### GitHub Actions

```yaml
name: GraphQL Migration Analysis

on:
  push:
    branches: [main]

jobs:
  analyze-migration:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Run migration analysis (non-interactive)
        run: |
          claude-code execute --skill seph-migrate-to-graphql --args "--no-prompt https://github.com/sephora/cart-service"

      - name: Upload migration artifacts
        uses: actions/upload-artifact@v4
        with:
          name: migration-analysis
          path: cart-service-graphql-migration/
```

### GitLab CI

```yaml
graphql-migration-analysis:
  stage: analyze
  script:
    - claude-code execute --skill seph-migrate-to-graphql --args "--auto cart-service"
  artifacts:
    paths:
      - cart-service-graphql-migration/
    expire_in: 7 days
```

---

## Example: Batch Processing

Process multiple services in a loop:

```bash
#!/bin/bash
# batch-migrate.sh

SERVICES=(
  "cart-service"
  "order-service"
  "payment-service"
  "loyalty-service"
)

for SERVICE in "${SERVICES[@]}"; do
  echo "Analyzing $SERVICE..."
  claude-code execute --skill seph-migrate-to-graphql --args "--no-prompt $SERVICE"

  if [ $? -eq 0 ]; then
    echo "✅ $SERVICE migration analysis complete"
  else
    echo "❌ $SERVICE migration analysis failed"
  fi
done
```

---

## Output Structure

Output is **identical** in both modes:

```
cart-service-graphql-migration/
├── schema.graphql                      # Federation-ready schema
├── MIGRATION-SUMMARY.md                # Executive summary
├── README.md                           # Implementation guide
├── SCHEMA-VALIDATION-REPORT.md         # Validation results
├── SECURITY-VALIDATION-REPORT.md       # Security analysis
├── COST-PERFORMANCE-ANALYSIS.md        # Performance recommendations
├── EXECUTABLE-TESTS-SUMMARY.md         # Test generation results
├── implementation/                     # Production-ready code
│   ├── src/
│   ├── tests/
│   └── ...
└── ...
```

**Non-interactive mode difference:**
- `README.md` notes: "Migration performed independently (non-interactive mode)"
- Coordination opportunities listed but not selected

---

## Coordination Post-Migration

Even in non-interactive mode, coordination opportunities are **documented** in `README.md`:

```markdown
## Coordination Opportunities (Not Selected - Non-Interactive Mode)

The following services were identified as coordination candidates:

### High Priority (Strong Coupling)
- **omni-promo-service**: Extends PromoCampaignMetadata, enables orchestrated eligibility queries
  - Shared entities: Campaign, Promotion, Offer
  - Benefit: Unified promo + cart eligibility queries

### Medium Priority (Moderate Coupling)
- **order-service**: References Cart entity for checkout flow
  - Benefit: Cart → Order entity orchestration

**Next Steps:**
- Review coordination candidates
- Reach out to owning teams
- Re-run with interactive mode to enable coordination
```

You can review and act on coordination opportunities after the migration completes.

---

## Flags Reference

| Flag | Alias | Description |
|------|-------|-------------|
| `--no-prompt` | `--auto` | Skip all interactive prompts (default: independent migration) |

**Future flags** (not yet implemented):
- `--coordination-mode=independent` - Explicit coordination setting
- `--skip-cache` - Force fresh analysis (ignore cache)
- `--output-dir=<path>` - Custom output directory

---

## Troubleshooting

### "Coordination prompt still appearing"

**Cause:** Skill version < 2.43 or flag not parsed correctly

**Fix:**
```bash
# Verify skill version
grep "version:" SKILL.md

# Ensure version is 2.43+
# Use exact flag syntax
/seph-migrate-to-graphql --no-prompt <repo>
```

### "Migration fails in CI/CD"

**Cause:** Missing environment variables or permissions

**Fix:**
```bash
# Ensure APOLLO_KEY and APOLLO_GRAPH_REF are set
echo $APOLLO_KEY
echo $APOLLO_GRAPH_REF

# Ensure GitHub MCP access is configured
# Check Rover CLI installation
rover --version
```

---

## Best Practices

1. **Test locally first**: Run interactive mode once, then use `--no-prompt` for automation
2. **Review coordination opportunities**: Even if skipped, review the documented candidates
3. **Cache leveraging**: Non-interactive mode still benefits from analysis caching (5-10x faster)
4. **Artifact archiving**: Always save migration artifacts in CI/CD for review
5. **Periodic re-analysis**: Re-run periodically to catch supergraph changes

---

## Support

**Questions:**
- Slack: `#graphql-platform`
- Email: graphql-platform@sephora.com

**Issues:**
- Report skill bugs via GitHub issues
- Tag `@graphql-platform-team` for urgent issues

---

## Related Documentation

- **Migration Skill**: `SKILL.md`
- **Graph Context Sync**: `commands/graphql/sync-graph-context.md`
- **Entity Registry**: `graph_context/ENTITY-REGISTRY.md`
- **Sephora Standards**: `graph_context/standards/`

---

**Version:** 1.0.0
**Last Updated:** 2026-04-02
