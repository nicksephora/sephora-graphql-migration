/**
 * Rust/async-graphql Federation Tracing Implementation
 *
 * async-graphql includes federation tracing support via ApolloTracing extension.
 * Router handles all telemetry to GraphOS/Apollo Studio.
 */

// ==================== SCHEMA CONFIGURATION ====================

// src/schema.rs

use async_graphql::{
    EmptySubscription, Schema, SchemaBuilder,
    extensions::{ApolloTracing, Logger},
};
use crate::resolvers::{QueryRoot, MutationRoot};

pub type AppSchema = Schema<QueryRoot, MutationRoot, EmptySubscription>;

pub fn create_schema() -> AppSchema {
    Schema::build(QueryRoot, MutationRoot, EmptySubscription)
        // Enable Apollo Federation tracing (FTV1)
        .extension(ApolloTracing)

        // Optional: Add logging for local debugging
        .extension(Logger)

        // Finish schema construction
        .finish()
}

// ==================== SERVER SETUP ====================

// src/main.rs

use actix_web::{guard, web, App, HttpServer, Result};
use async_graphql_actix_web::{GraphQLRequest, GraphQLResponse};
use crate::schema::{create_schema, AppSchema};

async fn index(
    schema: web::Data<AppSchema>,
    req: GraphQLRequest,
) -> GraphQLResponse {
    schema.execute(req.into_inner()).await.into()
}

#[actix_web::main]
async fn main() -> std::io::Result<()> {
    // Create federated schema with inline tracing
    let schema = create_schema();

    let port = std::env::var("PORT")
        .unwrap_or_else(|_| "4001".to_string())
        .parse::<u16>()
        .expect("PORT must be a valid u16");

    println!("🚀 Subgraph server starting on http://0.0.0.0:{}", port);

    HttpServer::new(move || {
        App::new()
            .app_data(web::Data::new(schema.clone()))
            .service(
                web::resource("/graphql")
                    .guard(guard::Post())
                    .to(index),
            )
    })
    .bind(("0.0.0.0", port))?
    .run()
    .await
}

// ==================== CARGO DEPENDENCIES ====================

/*
[dependencies]
async-graphql = { version = "7.0", features = ["apollo-tracing"] }
async-graphql-actix-web = "7.0"
actix-web = "4.5"
*/

// ==================== ENVIRONMENT CONFIGURATION ====================

/*
# .env

# NO APOLLO_KEY - Router handles Studio reporting
# NO APOLLO_GRAPH_REF - Router handles graph identification

# Subgraph configuration
PORT=4001
RUST_LOG=info
*/

// ==================== CUSTOM TRACING OPTIONS ====================

// src/tracing/config.rs

use async_graphql::extensions::ApolloTracing;

pub fn create_tracing_extension() -> ApolloTracing {
    // async-graphql ApolloTracing extension automatically
    // generates FTV1 format for Apollo Router
    ApolloTracing
}

// ==================== BEST PRACTICES ====================

/*
## Federation Tracing Checklist

- [ ] ApolloTracing extension added to schema
- [ ] apollo-tracing feature enabled in Cargo.toml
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
cargo run

# 2. Query with tracing header
curl -X POST http://localhost:4001/graphql \
  -H "Content-Type: application/json" \
  -H "apollo-federation-include-trace: ftv1" \
  -d '{"query":"{ inventorySupply(productId: \"P123\", storeId: \"S456\") { availableQuantity } }"}'

# 3. Verify response includes ftv1 extension
# Expected: { "data": {...}, "extensions": { "ftv1": "..." } }
*/
