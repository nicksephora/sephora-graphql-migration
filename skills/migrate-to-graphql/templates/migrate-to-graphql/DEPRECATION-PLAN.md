# REST API Deprecation Plan

**Service:** {{REPO_NAME}}
**Generated:** {{GENERATED_DATE}}

> **Velocity assumption**: Sunset cadence below uses the **Claude-Code-accelerated 6-8 week deprecation window** (T-6 / T-4 / T-2 / T-1) rather than the traditional 8-12 week window. Calendar windows (client QA, App Store / Play Store review, partner notice) are NOT compressible — clients still need lead time to ship + soak. See `MIGRATION-ROADMAP.md` § "Velocity Calibration Appendix".

---

## Deprecation Timeline

Compressed cadence (6-8 weeks total — Claude Code-accelerated):

| Milestone | Week | Actions | Success Criteria |
|-----------|------|---------|------------------|
| **T-6 Announcement** | 0 | Notify all clients, publish migration guide + fragment patterns, file coordination tickets per consuming team | All clients notified; per-team Claude Code adoption assessed |
| **T-4 Deprecation Warnings** | 2 | Add `@deprecated(reason: ..., sunset: ...)` directives + HTTP 299 headers on REST; update docs | Warnings visible to all clients |
| **T-2 Block New Clients** | 4 | HTTP 410 Gone for new API keys; reduce REST rate limits; escalate to high-traffic stragglers | No new REST clients; REST traffic < 10% |
| **T-1 Final Notice** | 5 | Last-call notification; freeze REST changes; verify all dashboards green | All known consumers acknowledge cut-over |
| **T-0 Hard Sunset** | 6-8 | Full cutover to GraphQL only; REST 410 for ALL keys | REST traffic = 0% for 14-day soak |
| **Complete Shutdown** | 9+ | Remove REST endpoints | REST traffic = 0% |

---

## Communication Plan

### Week 0: Announcement

**Target Audience:** All REST API consumers

**Channels:**
- Email to all registered API key owners
- API documentation update
- Engineering blog post
- Slack announcements

**Message Template:**
```
Subject: [Action Required] REST API Deprecation - Migrate to GraphQL

Hi [Client Team],

We're excited to announce that our GraphQL API is now available! This new API provides:
- Better performance with request batching
- Type-safe queries
- Request only the data you need (no over-fetching)

**Action Required:** Please migrate from REST to GraphQL by [DATE].

**Resources:**
- Migration Guide: [LINK]
- GraphQL Playground: [LINK]
- Office Hours: Tuesdays 2-3pm PST

**Timeline:**
- Week 1-2: Deprecation warnings added to REST API
- Week 3-4: New REST clients blocked
- Week 9+: REST API shutdown (if migration complete)

Please contact us if you need migration support!

Best regards,
[Your Team]
```

### Week 1-2: Deprecation Warnings

**Implementation:**
```java
// Add to all REST controllers
@RestController
public class UserController {
    @GetMapping("/users/{id}")
    public ResponseEntity<User> getUser(@PathVariable String id, HttpServletResponse response) {
        // Add deprecation warning header
        response.setHeader("Warning",
            "299 - \"This REST API is deprecated. Migrate to GraphQL: https://docs.example.com/graphql\"");

        return ResponseEntity.ok(userService.findById(id));
    }
}
```

### Week 3-4: Block New Clients

**Implementation:**
```java
// API key validation
if (isNewApiKey(apiKey) && isRestEndpoint(request)) {
    return ResponseEntity.status(HttpStatus.GONE)
        .body(Map.of(
            "error", "REST API deprecated",
            "message", "This REST API is no longer accepting new clients. Please use GraphQL.",
            "migration_guide", "https://docs.example.com/graphql-migration"
        ));
}
```

### Week 5-8: Gradual Shutdown

**Actions:**
1. Monitor REST traffic by client
2. Contact clients with >1% traffic
3. Reduce REST rate limits: 1000/min → 100/min → 10/min
4. Final shutdown when traffic < 1%

**Monitoring Query:**
```sql
SELECT
    api_key,
    client_name,
    COUNT(*) as request_count,
    (COUNT(*) * 100.0 / total.count) as traffic_percentage
FROM api_requests
CROSS JOIN (SELECT COUNT(*) as count FROM api_requests WHERE endpoint_type = 'REST') total
WHERE endpoint_type = 'REST'
    AND timestamp > NOW() - INTERVAL '7 days'
GROUP BY api_key, client_name, total.count
ORDER BY request_count DESC;
```

### Week 9+: Complete Shutdown

**Implementation:**
```java
// Return 410 Gone for all REST requests
@RestController
public class DeprecatedRestController {
    @RequestMapping("/**")
    public ResponseEntity<Map<String, String>> allRestEndpoints() {
        return ResponseEntity.status(HttpStatus.GONE)
            .body(Map.of(
                "error", "REST API shutdown",
                "message", "This REST API has been permanently shut down. Please use GraphQL API.",
                "graphql_endpoint", "https://api.example.com/graphql",
                "documentation", "https://docs.example.com/graphql"
            ));
    }
}
```

---

## Rollback Plan

### If Migration Issues Arise:

**Immediate Rollback (< 5 minutes):**
1. Re-enable REST endpoints
2. Remove deprecation warnings
3. Notify clients of delay
4. Investigate issues

**Partial Rollback:**
1. Re-enable specific REST endpoints
2. Keep GraphQL available
3. Extended migration timeline

**Communication Template (Rollback):**
```
Subject: REST API Deprecation Timeline Extended

Hi [Client Team],

We've extended the REST API deprecation timeline to ensure a smooth migration.

**New Timeline:** [UPDATED DATE]

We're here to support your migration. Please reach out if you need help!

Best regards,
[Your Team]
```

---

## Success Metrics

| Metric | Target | Measurement |
|--------|--------|-------------|
| Client notification rate | 100% | All API key owners contacted |
| Client migration rate | ≥95% | Clients using GraphQL |
| REST traffic decline | <5% total traffic | Traffic monitoring |
| Zero critical incidents | 0 P0/P1 incidents | Incident tracker |
| Client satisfaction | ≥4/5 stars | Post-migration survey |

---

## FAQ

**Q: Can we keep using REST after the deprecation date?**
A: No, REST endpoints will be shut down. Please migrate to GraphQL by the deadline.

**Q: What if we need more time to migrate?**
A: Contact us immediately. We can work with you on a migration plan.

**Q: Will GraphQL support all REST functionality?**
A: Yes, all REST endpoints have GraphQL equivalents. See REST-TO-GRAPHQL-MAPPING.md.

**Q: What if we find a bug during migration?**
A: Report it immediately via Slack (#graphql-support) or email. We'll prioritize fixes.

**Q: Can we use both REST and GraphQL during migration?**
A: Yes! During the deprecation period, both APIs are available.