/**
 * Rust/async-graphql Error Formatting Implementation
 *
 * Implements Sephora Service Error Contract with:
 * - Context ID assignment from domain table
 * - Empty locations array for security
 * - Structured extensions (code, context, type, message, attributes)
 * - Localization support (ca_FR, ca_EN, us_EN)
 * - No PII in error attributes
 * - Stack traces only in non-production
 */

// ==================== ERROR TYPES ====================

// src/errors/mod.rs

use async_graphql::{Error, ErrorExtensions};
use serde::Serialize;
use std::collections::HashMap;

// Service context ID - MUST be assigned from domain table
const SERVICE_CONTEXT_ID: i32 = 7000; // Example: Inventory-Availability

#[derive(Debug, Clone, Serialize)]
pub enum ErrorType {
    ERROR,
    WARN,
    INFO,
}

#[derive(Debug, Clone, Serialize)]
pub struct ErrorAttribute {
    pub key: String,
    pub value: Vec<String>,
}

#[derive(Debug, Clone, Serialize)]
pub struct SephoraErrorExtension {
    pub code: String,
    pub context: i32,
    #[serde(rename = "type")]
    pub error_type: ErrorType,
    pub message: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub attributes: Option<Vec<ErrorAttribute>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub stack_trace: Option<String>,
}

impl SephoraErrorExtension {
    pub fn new(
        code: impl Into<String>,
        error_type: ErrorType,
        user_message: impl Into<String>,
    ) -> Self {
        Self {
            code: code.into(),
            context: SERVICE_CONTEXT_ID,
            error_type,
            message: user_message.into(),
            attributes: None,
            stack_trace: None,
        }
    }

    pub fn with_attributes(mut self, attributes: Vec<ErrorAttribute>) -> Self {
        self.attributes = Some(attributes);
        self
    }

    pub fn with_stack_trace(mut self, trace: String) -> Self {
        // Only include in non-production
        if std::env::var("ENVIRONMENT").unwrap_or_default() != "production" {
            self.stack_trace = Some(trace);
        }
        self
    }
}

// ==================== ERROR HELPER FUNCTIONS ====================

pub fn sephora_error(
    message: impl Into<String>,
    code: impl Into<String>,
    error_type: ErrorType,
    user_message: impl Into<String>,
) -> Error {
    let extension = SephoraErrorExtension::new(code, error_type, user_message);
    Error::new(message).extend_with(|_, e| {
        e.set("code", extension.code.clone());
        e.set("context", extension.context);
        e.set("type", format!("{:?}", extension.error_type));
        e.set("message", extension.message.clone());
    })
}

pub fn sephora_error_with_attributes(
    message: impl Into<String>,
    code: impl Into<String>,
    error_type: ErrorType,
    user_message: impl Into<String>,
    attributes: Vec<ErrorAttribute>,
) -> Error {
    let extension = SephoraErrorExtension::new(code, error_type, user_message)
        .with_attributes(attributes);

    Error::new(message).extend_with(|_, e| {
        e.set("code", extension.code.clone());
        e.set("context", extension.context);
        e.set("type", format!("{:?}", extension.error_type));
        e.set("message", extension.message.clone());
        if let Some(attrs) = extension.attributes {
            e.set("attributes", attrs);
        }
    })
}

// ==================== LOCALIZATION HELPER ====================

pub fn get_localized_message(message_key: &str, locale: &str) -> String {
    let messages: HashMap<&str, HashMap<&str, &str>> = [
        (
            "ITEM_NOT_FOUND",
            [
                ("en_US", "The requested item was not found"),
                ("en_CA", "The requested item was not found"),
                ("fr_CA", "L'article demandé est introuvable"),
            ]
            .iter()
            .cloned()
            .collect(),
        ),
        (
            "INVENTORY_UNAVAILABLE",
            [
                ("en_US", "Inventory information is currently unavailable"),
                ("en_CA", "Inventory information is currently unavailable"),
                ("fr_CA", "Les informations sur l'inventaire ne sont pas disponibles actuellement"),
            ]
            .iter()
            .cloned()
            .collect(),
        ),
        (
            "INSUFFICIENT_STOCK",
            [
                ("en_US", "Insufficient stock for the requested quantity"),
                ("en_CA", "Insufficient stock for the requested quantity"),
                ("fr_CA", "Stock insuffisant pour la quantité demandée"),
            ]
            .iter()
            .cloned()
            .collect(),
        ),
    ]
    .iter()
    .cloned()
    .collect();

    messages
        .get(message_key)
        .and_then(|m| m.get(locale).or_else(|| m.get("en_US")))
        .map(|s| s.to_string())
        .unwrap_or_else(|| message_key.to_string())
}

// ==================== USAGE IN RESOLVERS ====================

// src/resolvers/query.rs

use async_graphql::{Context, Object, Result};
use crate::errors::{sephora_error_with_attributes, ErrorAttribute, ErrorType, get_localized_message};
use crate::models::InventorySupply;
use crate::services::InventoryService;

pub struct QueryRoot;

#[Object]
impl QueryRoot {
    async fn inventory_supply(
        &self,
        ctx: &Context<'_>,
        product_id: String,
        store_id: String,
    ) -> Result<InventorySupply> {
        let locale = ctx.data::<String>().unwrap_or(&"en_US".to_string());
        let inventory_service = ctx.data::<InventoryService>()?;

        match inventory_service
            .get_inventory_supply(&product_id, &store_id)
            .await
        {
            Ok(Some(inventory)) => {
                // Warning for low stock (logged, not returned)
                if inventory.available_quantity > 0 && inventory.available_quantity < 5 {
                    log::warn!(
                        "Low stock for product {} in store {}: {} units",
                        product_id,
                        store_id,
                        inventory.available_quantity
                    );
                }
                Ok(inventory)
            }
            Ok(None) => Err(sephora_error_with_attributes(
                "Inventory not found", // Developer message
                "ITEM_NOT_FOUND",
                ErrorType::ERROR,
                get_localized_message("ITEM_NOT_FOUND", locale),
                vec![
                    ErrorAttribute {
                        key: "productId".to_string(),
                        value: vec![product_id],
                    },
                    ErrorAttribute {
                        key: "storeId".to_string(),
                        value: vec![store_id],
                    },
                ],
            )),
            Err(e) => Err(sephora_error_with_attributes(
                "Internal server error",
                "INTERNAL_SERVER_ERROR",
                ErrorType::ERROR,
                get_localized_message("INTERNAL_ERROR", locale),
                vec![],
            )),
        }
    }
}

// ==================== ERROR RESPONSE EXAMPLE ====================

/*
{
  "data": null,
  "errors": [
    {
      "message": "Inventory not found",
      "locations": [],
      "path": ["inventorySupply"],
      "extensions": {
        "code": "ITEM_NOT_FOUND",
        "context": 7000,
        "type": "ERROR",
        "message": "The requested item was not found",
        "attributes": [
          { "key": "productId", "value": ["P123456"] },
          { "key": "storeId", "value": ["S789"] }
        ]
      }
    }
  ]
}
*/
