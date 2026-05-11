/**
 * TypeScript/Apollo Server Federation Tracing Implementation
 *
 * Configure inline tracing (FTV1) for Apollo Federation.
 * Router handles all telemetry to GraphOS/Apollo Studio.
 *
 * Key Principles:
 * - Subgraphs generate inline traces in response extensions (FTV1 format)
 * - Router aggregates traces from all subgraphs and sends to Apollo Studio
 * - NO direct reporting from subgraphs to GraphOS
 * - NO Apollo Studio keys in subgraphs
 * - Router controls sampling rate (recommended 10% in production)
 */

// src/index.ts

import { ApolloServer } from '@apollo/server';
import { ApolloServerPluginInlineTrace } from '@apollo/server/plugin/inlineTrace';
import { buildSubgraphSchema } from '@apollo/subgraph';
import { readFileSync } from 'fs';
import { gql } from 'graphql-tag';
import { resolvers } from './resolvers';

const typeDefs = gql(readFileSync('./schema.graphql', { encoding: 'utf-8' }));

const server = new ApolloServer({
  schema: buildSubgraphSchema({ typeDefs, resolvers }),
  plugins: [
    // Enable inline tracing (FTV1) for Apollo Router
    ApolloServerPluginInlineTrace({
      // Include all variables in traces (use with caution - may include PII)
      includeVariableValues: false, // RECOMMENDED: false for security

      // Rewrite errors before including in traces
      rewriteError: (err) => {
        // Never include sensitive data in traces
        if (err.message.includes('password') || err.message.includes('token')) {
          return null; // Exclude from trace
        }
        return err;
      },
    }),
  ],
});

// IMPORTANT: Do NOT configure usage reporting plugin
// Router handles all telemetry to Apollo Studio

// ==================== ENVIRONMENT VARIABLES ====================

/*
# .env

# NO APOLLO_KEY - Router handles Studio reporting
# NO APOLLO_GRAPH_REF - Router handles graph identification

# Subgraph configuration
PORT=4001
NODE_ENV=production

# Enable inline tracing (default: enabled in federation)
APOLLO_INLINE_TRACE=true
*/

// ==================== VERIFICATION ====================

/*
# Test Inline Tracing Locally:

# 1. Start subgraph
npm run dev

# 2. Query with tracing header
curl -X POST http://localhost:4001/graphql \
  -H "Content-Type: application/json" \
  -H "apollo-federation-include-trace: ftv1" \
  -d '{"query":"{ inventorySupply(productId: \"P123\", storeId: \"S456\") { availableQuantity } }"}'

# 3. Verify response includes ftv1 extension
# Expected: { "data": {...}, "extensions": { "ftv1": "..." } }
*/

// ==================== FTV1 RESPONSE EXAMPLE ====================

/*
{
  "data": { "product": { "name": "Rare Beauty Blush" } },
  "extensions": {
    "ftv1": "base64-encoded-protobuf-trace-data"
  }
}
*/

// ==================== ROUTER CONFIGURATION ====================

/*
# router.yaml

# Apollo Studio Connection (Router only)
telemetry:
  apollo:
    # Router sends traces to Apollo Studio
    endpoint: https://usage-reporting.api.apollographql.com/api/ingress/traces

    # Apollo credentials (Router only - NEVER in subgraphs)
    # Set via environment variables: APOLLO_KEY and APOLLO_GRAPH_REF

    # Sampling configuration
    client_name_reporting:
      sample_rate: 1.0  # Report all client names

    # Field-level tracing
    field_level_instrumentation_sampler: always_on  # Dev/staging
    # field_level_instrumentation_sampler: 0.1     # Production (10%)

# Subgraph configuration
supergraph:
  # Router reads FTV1 traces from subgraph responses
  introspection: false  # Disable in production

# Headers forwarding
headers:
  all:
    request:
      - remove: ["apollo-federation-include-trace"]  # Router manages this
*/

// ==================== ROUTER ENVIRONMENT VARIABLES ====================

/*
# Router .env

# Apollo Studio credentials (ROUTER ONLY)
APOLLO_KEY=service:your-graph:your-api-key
APOLLO_GRAPH_REF=Sephora-Enterprise-Graph@prod

# Telemetry sampling
APOLLO_TELEMETRY_SAMPLING_RATE=0.1  # 10% in production
*/

// ==================== BEST PRACTICES ====================

/*
## Federation Tracing Checklist

- [ ] Subgraph uses inline tracing (FTV1) plugin/extension
- [ ] NO APOLLO_KEY configured in subgraph environment
- [ ] NO direct Apollo Studio reporting in subgraph
- [ ] Router has APOLLO_KEY and APOLLO_GRAPH_REF configured
- [ ] Router sampling configured (10% for production)
- [ ] `includeVariableValues: false` for security (no PII in traces)
- [ ] Error sanitization in traces (no sensitive data)
- [ ] Tracing tested locally with apollo-federation-include-trace header
- [ ] Traces visible in Apollo Studio via router
- [ ] Field-level timing shows subgraph breakdown
*/

// ==================== COMMON MISTAKES TO AVOID ====================

/*
❌ DO NOT configure APOLLO_KEY in subgraphs
❌ DO NOT use ApolloServerPluginUsageReporting in subgraphs
❌ DO NOT send traces directly from subgraphs to Apollo Studio
❌ DO NOT include PII in trace variable values
❌ DO NOT disable inline tracing in federated subgraphs

✅ DO use inline tracing (FTV1) in all subgraphs
✅ DO let the router handle all Apollo Studio communication
✅ DO configure sampling in the router (not subgraphs)
✅ DO sanitize errors before including in traces
✅ DO test tracing with the apollo-federation-include-trace header
*/
