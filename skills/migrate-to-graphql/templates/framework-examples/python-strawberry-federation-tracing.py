"""
Python/Strawberry Federation Tracing Implementation

Strawberry provides built-in federation tracing support.
Router handles all telemetry to GraphOS/Apollo Studio.
"""

# ==================== SCHEMA CONFIGURATION ====================

# src/schema.py

import strawberry
from strawberry.federation import Schema as FederationSchema
from src.resolvers.query import Query
from src.resolvers.mutation import Mutation
from src.errors.error_formatter import SephoraErrorFormatterExtension

# Use FederationSchema for automatic FTV1 tracing
schema = FederationSchema(
    query=Query,
    mutation=Mutation,
    enable_federation_2=True,  # Federation 2 support
    extensions=[
        SephoraErrorFormatterExtension,
    ],
    # Tracing is automatically enabled for federated schemas
    # The router will aggregate traces and send to Apollo Studio
)

# ==================== SERVER CONFIGURATION ====================

# src/main.py

from strawberry.fastapi import GraphQLRouter
from fastapi import FastAPI
import os

from src.schema import schema

app = FastAPI()

# GraphQL endpoint with federation tracing
graphql_app = GraphQLRouter(
    schema,
    # IMPORTANT: Do NOT configure Apollo Studio reporting here
    # Router handles all telemetry
)

app.include_router(graphql_app, prefix="/graphql")

# Environment configuration
PORT = int(os.getenv("PORT", "4001"))

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=PORT)

# ==================== ENVIRONMENT VARIABLES ====================

"""
# .env

# NO APOLLO_KEY - Router handles Studio reporting
# NO APOLLO_GRAPH_REF - Router handles graph identification

# Subgraph configuration
PORT=4001
ENVIRONMENT=production

# Strawberry automatically enables inline tracing for federation
"""

# ==================== CUSTOM TRACING EXTENSION (OPTIONAL) ====================

# src/tracing/federation_trace.py

from typing import Optional
from strawberry.extensions import SchemaExtension
from strawberry.types import ExecutionContext
import time

class FederationTracingExtension(SchemaExtension):
    """
    Custom FTV1 tracing extension.
    Note: Strawberry includes this by default for federated schemas.
    This is just for reference if you need custom behavior.
    """

    def on_operation(self):
        # Start tracing
        start_time = time.perf_counter()

        yield

        # Record timing
        duration = time.perf_counter() - start_time

        # Strawberry automatically formats this as FTV1
        # and includes in response extensions

# ==================== BEST PRACTICES ====================

"""
## Federation Tracing Checklist

- [ ] Use FederationSchema (not regular Schema)
- [ ] enable_federation_2=True for Federation 2 support
- [ ] NO APOLLO_KEY configured in subgraph environment
- [ ] NO direct Apollo Studio reporting in subgraph
- [ ] Router has APOLLO_KEY and APOLLO_GRAPH_REF configured
- [ ] Router sampling configured (10% for production)
- [ ] Tracing tested locally with apollo-federation-include-trace header
- [ ] Traces visible in Apollo Studio via router
- [ ] Field-level timing shows subgraph breakdown
"""

# ==================== VERIFICATION ====================

"""
# Test Inline Tracing Locally:

# 1. Start subgraph
python main.py

# 2. Query with tracing header
curl -X POST http://localhost:4001/graphql \
  -H "Content-Type: application/json" \
  -H "apollo-federation-include-trace: ftv1" \
  -d '{"query":"{ inventorySupply(productId: \"P123\", storeId: \"S456\") { availableQuantity } }"}'

# 3. Verify response includes ftv1 extension
# Expected: { "data": {...}, "extensions": { "ftv1": "..." } }
"""
