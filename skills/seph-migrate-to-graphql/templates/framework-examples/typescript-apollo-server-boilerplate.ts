/**
 * TypeScript/Apollo Server Complete Implementation Boilerplate
 *
 * This file contains reference implementations for:
 * - Entity resolvers (owned, extended, referenced)
 * - Query/Mutation resolvers
 * - DataLoaders (N+1 prevention)
 * - Data source adapters (REST API, Database)
 * - Apollo Server setup
 * - Type definitions
 * - Configuration files
 */

// ==================== ENTITY RESOLVERS ====================

// src/resolvers/entity.resolvers.ts

import { GraphQLResolverMap } from '@apollo/subgraph/dist/schema-helper';
import { Context } from '../context';

export const entityResolvers: GraphQLResolverMap<Context> = {
  // OWNED entity - __resolveReference is MANDATORY
  InventorySupply: {
    __resolveReference: async (reference, { dataSources }) => {
      // Load full entity from database/API
      return dataSources.inventoryAPI.getInventorySupply(
        reference.productId,
        reference.storeId
      );
    },
  },

  // EXTENDED entity - __resolveReference is optional
  Product: {
    __resolveReference: async (reference) => {
      // Pass-through (or can omit entirely in Federation 2)
      return reference;
    },

    // Field resolver for EXTENDED field
    inventorySupply: async (product, { storeId }, { dataSources }) => {
      return dataSources.inventoryAPI.getInventorySupply(product.productId, storeId);
    },
  },

  // REFERENCED entity (MDMLocation) - NO __resolveReference
  // The owning service resolves it
};

// ==================== QUERY RESOLVERS ====================

// src/resolvers/query.resolvers.ts

import { QueryResolvers } from '../generated/graphql';

export const queryResolvers: QueryResolvers<Context> = {
  // Generate resolver for EVERY query in schema
  inventorySupply: async (_, { productId, storeId }, { dataSources }) => {
    return dataSources.inventoryAPI.getInventorySupply(productId, storeId);
  },

  inventorySupplies: async (_, { productIds, storeId }, { dataSources }) => {
    return dataSources.inventoryAPI.batchGetInventorySupplies(productIds, storeId);
  },
};

// ==================== MUTATION RESOLVERS ====================

// src/resolvers/mutation.resolvers.ts

import { MutationResolvers } from '../generated/graphql';

export const mutationResolvers: MutationResolvers<Context> = {
  // Generate resolver for EVERY mutation in schema
  updateInventory: async (_, { input }, { dataSources }) => {
    return dataSources.inventoryAPI.updateInventory(input);
  },

  reserveInventory: async (_, { input }, { dataSources }) => {
    return dataSources.inventoryAPI.reserveInventory(input);
  },
};

// ==================== FIELD RESOLVERS ====================

// src/resolvers/field.resolvers.ts

import { InventorySupplyResolvers } from '../generated/graphql';

export const inventorySupplyResolvers: InventorySupplyResolvers<Context> = {
  // Generate resolver for EVERY computed/relationship field
  location: async (parent, _, { dataSources }) => {
    return dataSources.locationAPI.getLocation(parent.storeId);
  },

  product: async (parent, _, { dataSources }) => {
    return dataSources.productAPI.getProduct(parent.productId);
  },
};

// ==================== DATALOADERS (N+1 Prevention) ====================

// src/dataloaders/inventory.dataloader.ts

import DataLoader from 'dataloader';
import { InventoryAPI } from '../datasources/inventory.api';

export interface InventoryKey {
  productId: string;
  storeId: string;
}

export class InventoryDataLoader {
  private loader: DataLoader<InventoryKey, InventorySupply>;

  constructor(private inventoryAPI: InventoryAPI) {
    this.loader = new DataLoader(
      async (keys) => {
        // Batch load all inventory supplies in single request
        const results = await this.inventoryAPI.batchGetInventorySupplies(keys);

        // Return in same order as keys
        return keys.map(key =>
          results.find(r => r.productId === key.productId && r.storeId === key.storeId)
        );
      },
      {
        // Cache key function
        cacheKeyFn: (key) => `${key.productId}:${key.storeId}`,
      }
    );
  }

  load(productId: string, storeId: string) {
    return this.loader.load({ productId, storeId });
  }
}

// ==================== DATA SOURCE ADAPTERS ====================

// REST API Adapter
// src/datasources/inventory.api.ts

import { RESTDataSource } from '@apollo/datasource-rest';

export class InventoryAPI extends RESTDataSource {
  override baseURL = process.env.INVENTORY_SERVICE_URL;

  // Generate method for EACH backend API call
  async getInventorySupply(productId: string, storeId: string) {
    return this.get(`/inventory/${productId}/store/${storeId}`);
  }

  async batchGetInventorySupplies(keys: Array<{ productId: string; storeId: string }>) {
    // Convert to batch request
    const productIds = keys.map(k => k.productId).join(',');
    const storeId = keys[0].storeId; // Assume same store

    return this.get(`/inventory/batch`, {
      params: {
        productIds,
        storeId,
      },
    });
  }

  async updateInventory(input: UpdateInventoryInput) {
    return this.patch(`/inventory/${input.productId}/store/${input.storeId}`, {
      body: {
        quantity: input.quantity,
        status: input.status,
      },
    });
  }
}

// Database Adapter
// src/datasources/inventory.db.ts

import { DataSource } from 'typeorm';
import { InventorySupply } from '../models/inventory';

export class InventoryDatabase {
  constructor(private dataSource: DataSource) {}

  async getInventorySupply(productId: string, storeId: string) {
    return this.dataSource
      .getRepository(InventorySupply)
      .findOne({
        where: { productId, storeId },
      });
  }

  async batchGetInventorySupplies(productIds: string[], storeId: string) {
    return this.dataSource
      .getRepository(InventorySupply)
      .createQueryBuilder('inventory')
      .where('inventory.productId IN (:...productIds)', { productIds })
      .andWhere('inventory.storeId = :storeId', { storeId })
      .getMany();
  }

  async updateInventory(productId: string, storeId: string, quantity: number, status: string) {
    return this.dataSource
      .getRepository(InventorySupply)
      .update(
        { productId, storeId },
        { availableQuantity: quantity, status }
      );
  }
}

// ==================== APOLLO SERVER SETUP ====================

// src/index.ts

import { ApolloServer } from '@apollo/server';
import { startStandaloneServer } from '@apollo/server/standalone';
import { buildSubgraphSchema } from '@apollo/subgraph';
import { readFileSync } from 'fs';
import { gql } from 'graphql-tag';
import { resolvers } from './resolvers';
import { InventoryAPI } from './datasources/inventory.api';
import { InventoryDataLoader } from './dataloaders/inventory.dataloader';

// Load schema
const typeDefs = gql(readFileSync('./schema.graphql', { encoding: 'utf-8' }));

// Create context
export interface Context {
  dataSources: {
    inventoryAPI: InventoryAPI;
  };
  dataloaders: {
    inventoryLoader: InventoryDataLoader;
  };
}

// Initialize server
const server = new ApolloServer<Context>({
  schema: buildSubgraphSchema({ typeDefs, resolvers }),
});

// Start server
const { url } = await startStandaloneServer(server, {
  context: async () => {
    const inventoryAPI = new InventoryAPI();

    return {
      dataSources: {
        inventoryAPI,
      },
      dataloaders: {
        inventoryLoader: new InventoryDataLoader(inventoryAPI),
      },
    };
  },
  listen: { port: parseInt(process.env.PORT || '4000') },
});

console.log(`🚀 Server ready at ${url}`);

// ==================== TYPE DEFINITIONS ====================

// src/models/inventory.ts

export interface InventorySupply {
  productId: string;
  storeId: string;
  availableQuantity: number;
  reservedQuantity: number;
  status: InventoryStatus;
  lastUpdated: Date;
}

export enum InventoryStatus {
  IN_STOCK = 'IN_STOCK',
  LOW_STOCK = 'LOW_STOCK',
  OUT_OF_STOCK = 'OUT_OF_STOCK',
  DISCONTINUED = 'DISCONTINUED',
}

export interface UpdateInventoryInput {
  productId: string;
  storeId: string;
  quantity: number;
  status: InventoryStatus;
}

// ==================== CONFIGURATION FILES ====================

// package.json
const packageJson = {
  "name": "inventory-graphql-service",
  "version": "1.0.0",
  "scripts": {
    "dev": "tsx watch src/index.ts",
    "build": "tsc",
    "start": "node dist/index.js",
    "generate": "graphql-codegen",
    "test": "jest"
  },
  "dependencies": {
    "@apollo/server": "^4.10.0",
    "@apollo/subgraph": "^2.7.0",
    "@apollo/datasource-rest": "^6.2.0",
    "dataloader": "^2.2.2",
    "graphql": "^16.8.1",
    "graphql-tag": "^2.12.6"
  },
  "devDependencies": {
    "@graphql-codegen/cli": "^5.0.0",
    "@graphql-codegen/typescript": "^4.0.1",
    "@graphql-codegen/typescript-resolvers": "^4.0.1",
    "tsx": "^4.7.0",
    "typescript": "^5.3.3",
    "jest": "^29.7.0"
  }
};

// codegen.yml
const codegenYml = `
schema: ./schema.graphql
generates:
  src/generated/graphql.ts:
    plugins:
      - typescript
      - typescript-resolvers
    config:
      contextType: ../context#Context
      mappers:
        InventorySupply: ../models/inventory#InventorySupply
`;

// tsconfig.json
const tsconfigJson = {
  "compilerOptions": {
    "target": "ES2022",
    "module": "ESNext",
    "moduleResolution": "node",
    "strict": true,
    "esModuleInterop": true,
    "skipLibCheck": true,
    "outDir": "./dist",
    "rootDir": "./src"
  },
  "include": ["src/**/*"],
  "exclude": ["node_modules", "dist"]
};

// .env.example
const envExample = `
PORT=4000
INVENTORY_SERVICE_URL=http://localhost:8080/api
DATABASE_URL=postgresql://user:password@localhost:5432/inventory
NODE_ENV=development
`;

// ==================== TEST IMPLEMENTATION ====================

// src/resolvers/__tests__/query.resolvers.test.ts

import { queryResolvers } from '../query.resolvers';
import { InventoryAPI } from '../../datasources/inventory.api';

describe('Query Resolvers', () => {
  let inventoryAPI: jest.Mocked<InventoryAPI>;
  let context: any;

  beforeEach(() => {
    inventoryAPI = {
      getInventorySupply: jest.fn(),
      batchGetInventorySupplies: jest.fn(),
    } as any;

    context = {
      dataSources: { inventoryAPI },
    };
  });

  describe('inventorySupply', () => {
    it('should return inventory supply when found', async () => {
      // Arrange
      const expected = {
        productId: 'P123',
        storeId: 'S456',
        availableQuantity: 10,
        status: 'IN_STOCK',
      };
      inventoryAPI.getInventorySupply.mockResolvedValue(expected);

      // Act
      const result = await queryResolvers.inventorySupply(
        {},
        { productId: 'P123', storeId: 'S456' },
        context,
        {} as any
      );

      // Assert
      expect(result).toEqual(expected);
      expect(inventoryAPI.getInventorySupply).toHaveBeenCalledWith('P123', 'S456');
    });

    it('should throw error when not found', async () => {
      // Arrange
      inventoryAPI.getInventorySupply.mockRejectedValue(new Error('Not found'));

      // Act & Assert
      await expect(
        queryResolvers.inventorySupply(
          {},
          { productId: 'P123', storeId: 'S456' },
          context,
          {} as any
        )
      ).rejects.toThrow('Not found');
    });
  });
});
