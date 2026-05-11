# Client Impact Analysis

**Service:** {{REPO_NAME}}
**Generated:** {{GENERATED_DATE}}

> **Velocity assumption**: Per-client effort estimates below are split into `focused_work_days` (compressible by Claude Code if the client team adopts it) and `calendar_weeks` (NOT compressible — App Store / Play Store review, QA cycles, scheduling). See `MIGRATION-ROADMAP.md` § "Velocity Calibration Appendix".

---

## Summary

This analysis identifies which client applications use this service's REST API and the migration impact.

### Client Usage

| Client Application | Platform | Endpoints Used | Migration Priority | Focused work (CC-accelerated) | Calendar window | Claude Code adopted? |
|--------------------|----------|----------------|-------------------|-------------------------------|-----------------|----------------------|
| **Web App** | React | All endpoints | High | 2-3 days | 1-2 weeks | {{WEB_CC_STATUS}} |
| **Mobile App (iOS)** | Swift | User endpoints | High | 1-2 days | 2-3 weeks (App Store) | {{IOS_CC_STATUS}} |
| **Mobile App (Android)** | Kotlin | User endpoints | High | 1-2 days | 1-2 weeks (Play Store) | {{ANDROID_CC_STATUS}} |
| **Internal Dashboard** | Vue.js | Admin endpoints | Medium | 1 day | 3-5 days | {{INTERNAL_CC_STATUS}} |
| **Third-party Integration** | External | Public API | Low | Coordinate with partner | 2-4 weeks notice | N/A |

---

## Migration Strategy Per Client

### Web App (React)

**Current State:**
- Uses REST API with `fetch()`
- No caching layer
- Over-fetching data on list views

**Migration Plan:**
1. Install Apollo Client
2. Replace fetch() calls with useQuery/useMutation hooks
3. Implement caching strategy
4. Remove unused REST client code

**Benefits:**
- Automatic caching
- Request only needed fields (reduce bandwidth)
- Better TypeScript support with codegen
- Real-time updates (subscriptions)

**Timeline:** 2-3 days
**Risk:** Low

---

### Mobile Apps (iOS & Android)

**Current State:**
- REST API clients with URLSession/Retrofit
- Manual response parsing
- No request batching

**Migration Plan:**
1. Install Apollo iOS/Android SDK
2. Generate type-safe models from schema
3. Replace REST calls with GraphQL queries
4. Implement DataLoader-based request batching

**Benefits:**
- Type-safe queries
- Request batching (fewer network calls)
- Automatic response parsing
- Better offline support

**Timeline:** 1-2 days per platform
**Risk:** Low

---

### Internal Dashboard (Vue.js)

**Current State:**
- Admin-only features
- Low traffic
- REST API with axios

**Migration Plan:**
1. Install Apollo Client for Vue
2. Migrate high-traffic queries first
3. Gradual migration (not all-at-once)

**Timeline:** 1 day
**Risk:** Low

---

### Third-party Integration (External)

**Current State:**
- External partner uses public REST API
- Unknown migration timeline

**Migration Plan:**
1. Contact partner to notify of GraphQL availability
2. Provide GraphQL documentation and migration guide
3. Maintain REST API until partner migrates
4. Set deprecation timeline with partner agreement

**Timeline:** Coordinate with partner (2-4 weeks notice)
**Risk:** Medium (external dependency)

---

## Deprecation Timeline

### Phase 1: Deprecation Warnings (Week 1-2)

**Actions:**
- Add HTTP 299 Warning header to all REST responses
- Include deprecation notice in response headers
- Update API documentation with migration guide

**Warning Header:**
```
299 - "This REST API is deprecated. Please migrate to GraphQL. See https://docs.example.com/graphql-migration"
```

### Phase 2: Block New Clients (Week 3-4)

**Actions:**
- Return HTTP 410 Gone for new API keys
- Existing API keys continue to work
- Notify all known clients of upcoming shutdown

**Response for New Clients:**
```json
{
  "error": "REST API deprecated",
  "message": "This REST API is no longer accepting new clients. Please use GraphQL API.",
  "migration_guide": "https://docs.example.com/graphql-migration"
}
```

### Phase 3: Gradual Shutdown (Week 5-8)

**Actions:**
- Monitor REST traffic by client
- Contact clients with >1% traffic
- Reduce rate limits for REST endpoints
- Final shutdown when traffic < 1%

**Monitoring:**
- Daily traffic reports by client
- Error rate monitoring
- Client migration status dashboard

### Phase 4: Complete Shutdown (Week 9+)

**Actions:**
- Remove REST endpoints
- Return HTTP 410 Gone for all requests
- Archive REST client code
- Update documentation

---

## Risk Mitigation

### Risk: Client migration delays

**Mitigation:**
- Early client engagement (notify 4 weeks in advance)
- Provide comprehensive migration guides
- Offer office hours for migration support
- Gradual deprecation (not immediate cutoff)

### Risk: Unknown REST consumers

**Mitigation:**
- API key tracking and usage analytics
- Contact all registered API key owners
- Public deprecation announcements
- Grace period for migration

### Risk: Breaking changes during migration

**Mitigation:**
- Maintain full backward compatibility
- Comprehensive testing before deprecation
- Monitor error rates during rollout
- Quick rollback capability (re-enable REST)

---

## Client Migration Checklist

### For Each Client:

- [ ] Notify client team of GraphQL availability
- [ ] Provide migration guide (platform-specific)
- [ ] Schedule migration kick-off meeting
- [ ] Offer migration support (office hours, Slack channel)
- [ ] Track migration progress
- [ ] Verify client migration complete (0 REST traffic)
- [ ] Remove client from REST deprecation list

### Migration Support Resources:

- 📖 **Migration Guide:** `/docs/GRAPHQL-MIGRATION-GUIDE.md`
- 💬 **Slack Channel:** `#graphql-migration-support`
- 🎯 **Office Hours:** Tuesdays 2-3pm PST
- 🔗 **GraphQL Playground:** `https://api.example.com/graphql`