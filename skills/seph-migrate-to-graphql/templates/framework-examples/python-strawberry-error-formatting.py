"""
Python/Strawberry Error Formatting Implementation

Implements Sephora Service Error Contract with:
- Context ID assignment from domain table
- Empty locations array for security
- Structured extensions (code, context, type, message, attributes)
- Localization support (ca_FR, ca_EN, us_EN)
- No PII in error attributes
- Stack traces only in non-production
"""

# ==================== ERROR FORMATTER ====================

# src/errors/error_formatter.py

from typing import Any, List, Optional, Dict
from strawberry.extensions import SchemaExtension
from strawberry.types import ExecutionContext
from graphql.error import GraphQLError
import os

# Service context ID - MUST be assigned from domain table
SERVICE_CONTEXT_ID = 7000  # Example: Inventory-Availability

class SephoraGraphQLError(GraphQLError):
    """Custom Sephora GraphQL error with structured extensions."""

    def __init__(
        self,
        message: str,
        code: str,
        error_type: str,  # ERROR, WARN, INFO
        user_message: str,
        attributes: Optional[List[Dict[str, Any]]] = None,
        original_error: Optional[Exception] = None,
    ):
        extensions = {
            "code": code,
            "context": SERVICE_CONTEXT_ID,
            "type": error_type,
            "message": user_message,
        }

        if attributes:
            extensions["attributes"] = attributes

        # Stack trace ONLY in non-production
        if os.getenv("ENVIRONMENT") != "production" and original_error:
            import traceback
            extensions["stackTrace"] = "".join(
                traceback.format_exception(type(original_error), original_error, original_error.__traceback__)
            )

        super().__init__(
            message=message,  # Developer message
            extensions=extensions,
            original_error=original_error,
        )


class SephoraErrorFormatterExtension(SchemaExtension):
    """Extension to format all errors according to Sephora standards."""

    def on_operation(self):
        yield

        # Process errors after operation
        result = self.execution_context.result
        if result and result.errors:
            result.errors = [self.format_error(error) for error in result.errors]

    def format_error(self, error: GraphQLError) -> GraphQLError:
        """Format error according to Sephora Service Error Contract."""

        # Security: Always empty locations
        formatted_error = GraphQLError(
            message=error.message,
            locations=[],  # REQUIRED: Empty for security
            path=error.path,
            extensions=error.extensions or {},
        )

        # Ensure Sephora format
        if not isinstance(error, SephoraGraphQLError):
            formatted_error.extensions = {
                "code": error.extensions.get("code", "INTERNAL_SERVER_ERROR"),
                "context": SERVICE_CONTEXT_ID,
                "type": "ERROR",
                "message": "An unexpected error occurred",
            }

        return formatted_error


# ==================== LOCALIZATION HELPER ====================

MESSAGES = {
    "ITEM_NOT_FOUND": {
        "en_US": "The requested item was not found",
        "en_CA": "The requested item was not found",
        "fr_CA": "L'article demandé est introuvable",
    },
    "INVENTORY_UNAVAILABLE": {
        "en_US": "Inventory information is currently unavailable",
        "en_CA": "Inventory information is currently unavailable",
        "fr_CA": "Les informations sur l'inventaire ne sont pas disponibles actuellement",
    },
    "INSUFFICIENT_STOCK": {
        "en_US": "Insufficient stock for the requested quantity",
        "en_CA": "Insufficient stock for the requested quantity",
        "fr_CA": "Stock insuffisant pour la quantité demandée",
    },
}


def get_localized_message(message_key: str, locale: str = "en_US") -> str:
    """Get localized message for given key and locale."""
    messages = MESSAGES.get(message_key, {})
    return messages.get(locale, messages.get("en_US", message_key))


# ==================== USAGE IN RESOLVERS ====================

# src/resolvers/query.py

import strawberry
from typing import Optional
from src.errors.error_formatter import SephoraGraphQLError, get_localized_message
from src.models import InventorySupply

@strawberry.type
class Query:

    @strawberry.field
    async def inventory_supply(
        self,
        product_id: str,
        store_id: str,
        info: strawberry.Info,
    ) -> InventorySupply:
        locale = info.context.get("locale", "en_US")
        inventory_service = info.context["inventory_service"]

        try:
            inventory = await inventory_service.get_inventory_supply(product_id, store_id)

            if not inventory:
                raise SephoraGraphQLError(
                    message="Inventory not found",  # Developer message
                    code="ITEM_NOT_FOUND",
                    error_type="ERROR",
                    user_message=get_localized_message("ITEM_NOT_FOUND", locale),
                    attributes=[
                        {"key": "productId", "value": [product_id]},
                        {"key": "storeId", "value": [store_id]},
                    ],
                )

            # Warning for low stock (logged, not returned as error)
            if 0 < inventory.available_quantity < 5:
                import logging
                logger = logging.getLogger(__name__)
                logger.warning(
                    f"Low stock for product {product_id} in store {store_id}: "
                    f"{inventory.available_quantity} units"
                )

            return inventory

        except SephoraGraphQLError:
            raise  # Re-raise Sephora errors
        except Exception as e:
            raise SephoraGraphQLError(
                message="Internal server error",
                code="INTERNAL_SERVER_ERROR",
                error_type="ERROR",
                user_message=get_localized_message("INTERNAL_ERROR", locale),
                original_error=e,
            )


# ==================== SCHEMA CONFIGURATION ====================

# src/schema.py

import strawberry
from src.errors.error_formatter import SephoraErrorFormatterExtension
from src.resolvers.query import Query

schema = strawberry.Schema(
    query=Query,
    extensions=[
        SephoraErrorFormatterExtension,
    ],
)

# ==================== ERROR RESPONSE EXAMPLE ====================

"""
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
"""
