# REST to GraphQL Mapping

**Service:** {{REPO_NAME}}
**Generated:** {{GENERATED_DATE}}

This document maps existing REST endpoints to their GraphQL equivalents.

---

## Mapping Overview

| REST Endpoint | HTTP Method | GraphQL Operation | GraphQL Type | Status |
|---------------|-------------|-------------------|--------------|--------|
{{ENDPOINT_MAPPINGS}}

---

## Detailed Mappings

{{DETAILED_MAPPINGS}}

---

## Migration Checklist

- [ ] Review all mappings for accuracy
- [ ] Validate GraphQL operations match REST functionality
- [ ] Test each GraphQL operation
- [ ] Update client applications
- [ ] Add deprecation warnings to REST endpoints
- [ ] Monitor REST usage decline
- [ ] Remove REST endpoints when traffic = 0
