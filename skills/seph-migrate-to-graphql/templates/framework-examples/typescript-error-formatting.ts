/**
 * TypeScript/Apollo Server Error Formatting Implementation
 *
 * Implements Sephora Service Error Contract with:
 * - Context ID assignment from domain table
 * - Empty locations array for security
 * - Structured extensions (code, context, type, message, attributes)
 * - Localization support (ca_FR, ca_EN, us_EN)
 * - No PII in error attributes
 * - Stack traces only in non-production
 */

// src/errors/error-formatter.ts

import { GraphQLFormattedError, GraphQLError } from 'graphql';
import { unwrapResolverError } from '@apollo/server/errors';

// Service context ID - MUST be assigned from domain table
const SERVICE_CONTEXT_ID = 7000; // Example: Inventory-Availability service

export interface SephoraErrorExtensions {
  code: string;
  context: number;
  type: 'ERROR' | 'WARN' | 'INFO';
  message: string;
  attributes?: Array<{ key: string; value: string[] }>;
  stackTrace?: string;
}

export class SephoraGraphQLError extends GraphQLError {
  constructor(
    message: string,
    code: string,
    type: 'ERROR' | 'WARN' | 'INFO',
    userMessage: string,
    attributes?: Array<{ key: string; value: string[] }>,
    originalError?: Error
  ) {
    super(message, {
      extensions: {
        code,
        context: SERVICE_CONTEXT_ID,
        type,
        message: userMessage,
        attributes,
      },
      originalError,
    });
  }
}

export function formatError(
  formattedError: GraphQLFormattedError,
  error: unknown
): GraphQLFormattedError {
  const unwrappedError = unwrapResolverError(error);

  // Security: Always empty locations array
  const sanitizedError: GraphQLFormattedError = {
    message: formattedError.message,
    locations: [], // REQUIRED: Empty for security
    path: formattedError.path,
    extensions: {
      code: formattedError.extensions?.code || 'INTERNAL_SERVER_ERROR',
      context: SERVICE_CONTEXT_ID,
      type: 'ERROR',
      message: 'An unexpected error occurred',
    },
  };

  // Handle SephoraGraphQLError instances
  if (unwrappedError instanceof SephoraGraphQLError) {
    sanitizedError.extensions = {
      code: unwrappedError.extensions.code as string,
      context: unwrappedError.extensions.context as number,
      type: unwrappedError.extensions.type as string,
      message: unwrappedError.extensions.message as string,
      attributes: unwrappedError.extensions.attributes,
    };
  }

  // Include stack trace ONLY in non-production
  if (process.env.NODE_ENV !== 'production' && unwrappedError instanceof Error) {
    sanitizedError.extensions.stackTrace = unwrappedError.stack;
  }

  return sanitizedError;
}

// Localization helper
export function getLocalizedMessage(
  messageKey: string,
  locale: string = 'en_US'
): string {
  const messages: Record<string, Record<string, string>> = {
    ITEM_NOT_FOUND: {
      en_US: 'The requested item was not found',
      en_CA: 'The requested item was not found',
      fr_CA: 'L\'article demandé est introuvable',
    },
    INVENTORY_UNAVAILABLE: {
      en_US: 'Inventory information is currently unavailable',
      en_CA: 'Inventory information is currently unavailable',
      fr_CA: 'Les informations sur l\'inventaire ne sont pas disponibles actuellement',
    },
    INSUFFICIENT_STOCK: {
      en_US: 'Insufficient stock for the requested quantity',
      en_CA: 'Insufficient stock for the requested quantity',
      fr_CA: 'Stock insuffisant pour la quantité demandée',
    },
  };

  return messages[messageKey]?.[locale] || messages[messageKey]?.['en_US'] || messageKey;
}

// ==================== USAGE IN RESOLVERS ====================

// src/resolvers/query.resolvers.ts

import { QueryResolvers } from '../generated/graphql';
import { Context } from '../context';
import { SephoraGraphQLError, getLocalizedMessage } from '../errors/error-formatter';

export const queryResolvers: QueryResolvers<Context> = {
  inventorySupply: async (_, { productId, storeId }, { dataSources, locale }) => {
    try {
      const inventory = await dataSources.inventoryAPI.getInventorySupply(productId, storeId);

      if (!inventory) {
        throw new SephoraGraphQLError(
          'Inventory not found', // Developer message
          'ITEM_NOT_FOUND', // Error code
          'ERROR', // Type
          getLocalizedMessage('ITEM_NOT_FOUND', locale), // User message
          [
            { key: 'productId', value: [productId] },
            { key: 'storeId', value: [storeId] },
          ]
        );
      }

      // Warning example: Low stock
      if (inventory.availableQuantity < 5 && inventory.availableQuantity > 0) {
        // Warnings can be returned alongside data
        console.warn(new SephoraGraphQLError(
          'Low stock warning',
          'LOW_STOCK_WARNING',
          'WARN',
          getLocalizedMessage('LOW_STOCK', locale),
          [{ key: 'quantity', value: [inventory.availableQuantity.toString()] }]
        ));
      }

      return inventory;
    } catch (error) {
      // Re-throw SephoraGraphQLError as-is
      if (error instanceof SephoraGraphQLError) {
        throw error;
      }

      // Wrap unexpected errors
      throw new SephoraGraphQLError(
        'Internal server error',
        'INTERNAL_SERVER_ERROR',
        'ERROR',
        getLocalizedMessage('INTERNAL_ERROR', locale),
        undefined,
        error instanceof Error ? error : undefined
      );
    }
  },
};

// ==================== APOLLO SERVER CONFIGURATION ====================

// src/index.ts

import { ApolloServer } from '@apollo/server';
import { formatError } from './errors/error-formatter';

const server = new ApolloServer<Context>({
  schema: buildSubgraphSchema({ typeDefs, resolvers }),
  formatError, // Apply Sephora error formatter
});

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
