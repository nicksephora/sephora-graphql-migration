/**
 * Java/Netflix DGS Federation Tracing Implementation
 *
 * DGS automatically includes FTV1 tracing when using @EnableDgsFederation.
 * Router handles all telemetry to GraphOS/Apollo Studio.
 */

// ==================== DGS CONFIGURATION ====================

// src/main/java/com/sephora/inventory/config/DgsConfiguration.java

package com.sephora.inventory.config;

import com.netflix.graphql.dgs.DgsComponent;
import com.netflix.graphql.dgs.federation.DgsFederationAutoConfiguration;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Import;

@Configuration
@Import(DgsFederationAutoConfiguration.class)
public class DgsConfiguration {
    // DGS automatically enables inline tracing (FTV1) for federated subgraphs
    // No additional configuration needed
}

// ==================== APPLICATION PROPERTIES ====================

/*
# src/main/resources/application.yml

server:
  port: 4001

# DGS Configuration
dgs:
  graphql:
    # Federation tracing enabled by default
    federation:
      tracing:
        enabled: true  # Default: true for federated schemas
        # Include variable values (use with caution - may include PII)
        include-variable-values: false  # RECOMMENDED: false for security

# IMPORTANT: Do NOT configure Apollo Studio reporting
# Router handles all telemetry to GraphOS
# NO apollo.key
# NO apollo.graph-ref
*/

// ==================== CUSTOM TRACING CONFIGURATION (OPTIONAL) ====================

// src/main/java/com/sephora/inventory/config/TracingConfiguration.java

package com.sephora.inventory.config;

import graphql.execution.instrumentation.Instrumentation;
import graphql.execution.instrumentation.tracing.TracingInstrumentation;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class TracingConfiguration {

    /**
     * DGS includes FTV1 tracing by default for federation.
     * This is just for reference - you typically don't need custom config.
     */
    @Bean
    @ConditionalOnProperty(name = "dgs.graphql.federation.tracing.enabled", havingValue = "true", matchIfMissing = true)
    public Instrumentation tracingInstrumentation() {
        // DGS handles this automatically - this is just documentation
        return new TracingInstrumentation();
    }
}

// ==================== BEST PRACTICES ====================

/*
## Federation Tracing Checklist

- [ ] DgsFederationAutoConfiguration imported
- [ ] Federation tracing enabled in application.yml
- [ ] include-variable-values: false for security (no PII in traces)
- [ ] NO APOLLO_KEY configured in subgraph environment
- [ ] NO direct Apollo Studio reporting in subgraph
- [ ] Router has APOLLO_KEY and APOLLO_GRAPH_REF configured
- [ ] Router sampling configured (10% for production)
- [ ] Tracing tested locally with apollo-federation-include-trace header
- [ ] Traces visible in Apollo Studio via router
- [ ] Field-level timing shows subgraph breakdown
*/

// ==================== VERIFICATION ====================

/*
# Test Inline Tracing Locally:

# 1. Start subgraph
./gradlew bootRun

# 2. Query with tracing header
curl -X POST http://localhost:4001/graphql \
  -H "Content-Type: application/json" \
  -H "apollo-federation-include-trace: ftv1" \
  -d '{"query":"{ inventorySupply(productId: \"P123\", storeId: \"S456\") { availableQuantity } }"}'

# 3. Verify response includes ftv1 extension
# Expected: { "data": {...}, "extensions": { "ftv1": "..." } }
*/
