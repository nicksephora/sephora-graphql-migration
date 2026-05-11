/**
 * Java/Netflix DGS Error Formatting Implementation
 *
 * Implements Sephora Service Error Contract with:
 * - Context ID assignment from domain table
 * - Empty locations array for security
 * - Structured extensions (code, context, type, message, attributes)
 * - Localization support (ca_FR, ca_EN, us_EN)
 * - No PII in error attributes
 * - Stack traces only in non-production
 */

// ==================== ERROR HANDLER ====================

// src/main/java/com/sephora/inventory/error/SephoraErrorHandler.java

package com.sephora.inventory.error;

import com.netflix.graphql.dgs.exceptions.DefaultDataFetcherExceptionHandler;
import com.netflix.graphql.types.errors.ErrorType;
import com.netflix.graphql.types.errors.TypedGraphQLError;
import graphql.GraphQLError;
import graphql.execution.DataFetcherExceptionHandlerParameters;
import graphql.execution.DataFetcherExceptionHandlerResult;
import org.springframework.stereotype.Component;

import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.CompletableFuture;

@Component
public class SephoraErrorHandler extends DefaultDataFetcherExceptionHandler {

    // Service context ID - MUST be assigned from domain table
    private static final int SERVICE_CONTEXT_ID = 7000; // Example: Inventory-Availability

    @Override
    public CompletableFuture<DataFetcherExceptionHandlerResult> handleException(
            DataFetcherExceptionHandlerParameters handlerParameters) {

        Throwable exception = handlerParameters.getException();

        // Handle SephoraGraphQLException
        if (exception instanceof SephoraGraphQLException) {
            SephoraGraphQLException sephoraError = (SephoraGraphQLException) exception;

            Map<String, Object> extensions = new HashMap<>();
            extensions.put("code", sephoraError.getCode());
            extensions.put("context", SERVICE_CONTEXT_ID);
            extensions.put("type", sephoraError.getType().name());
            extensions.put("message", sephoraError.getUserMessage());

            if (sephoraError.getAttributes() != null && !sephoraError.getAttributes().isEmpty()) {
                extensions.put("attributes", sephoraError.getAttributes());
            }

            // Stack trace ONLY in non-production
            if (!isProduction()) {
                extensions.put("stackTrace", getStackTraceString(exception));
            }

            GraphQLError graphQLError = TypedGraphQLError.newBuilder()
                    .message(sephoraError.getMessage()) // Developer message
                    .path(handlerParameters.getPath())
                    .extensions(extensions)
                    .build();

            return CompletableFuture.completedFuture(
                    DataFetcherExceptionHandlerResult.newResult()
                            .error(graphQLError)
                            .build()
            );
        }

        // Fallback to default handler for unknown exceptions
        return super.handleException(handlerParameters);
    }

    private boolean isProduction() {
        String env = System.getenv("ENVIRONMENT");
        return "production".equalsIgnoreCase(env) || "prod".equalsIgnoreCase(env);
    }

    private String getStackTraceString(Throwable throwable) {
        java.io.StringWriter sw = new java.io.StringWriter();
        throwable.printStackTrace(new java.io.PrintWriter(sw));
        return sw.toString();
    }
}

// ==================== CUSTOM EXCEPTION CLASSES ====================

// src/main/java/com/sephora/inventory/error/SephoraGraphQLException.java

package com.sephora.inventory.error;

import lombok.Getter;

import java.util.List;
import java.util.Map;

@Getter
public class SephoraGraphQLException extends RuntimeException {

    private final String code;
    private final ErrorType type;
    private final String userMessage;
    private final List<Map<String, Object>> attributes;

    public enum ErrorType {
        ERROR, WARN, INFO
    }

    public SephoraGraphQLException(
            String message,
            String code,
            ErrorType type,
            String userMessage,
            List<Map<String, Object>> attributes
    ) {
        super(message); // Developer message
        this.code = code;
        this.type = type;
        this.userMessage = userMessage;
        this.attributes = attributes;
    }

    public SephoraGraphQLException(
            String message,
            String code,
            ErrorType type,
            String userMessage
    ) {
        this(message, code, type, userMessage, null);
    }
}

// ==================== LOCALIZATION SERVICE ====================

// src/main/java/com/sephora/inventory/service/LocalizationService.java

package com.sephora.inventory.service;

import org.springframework.stereotype.Service;

import java.util.HashMap;
import java.util.Map;

@Service
public class LocalizationService {

    private static final Map<String, Map<String, String>> MESSAGES = new HashMap<>();

    static {
        Map<String, String> itemNotFound = new HashMap<>();
        itemNotFound.put("en_US", "The requested item was not found");
        itemNotFound.put("en_CA", "The requested item was not found");
        itemNotFound.put("fr_CA", "L'article demandé est introuvable");
        MESSAGES.put("ITEM_NOT_FOUND", itemNotFound);

        Map<String, String> inventoryUnavailable = new HashMap<>();
        inventoryUnavailable.put("en_US", "Inventory information is currently unavailable");
        inventoryUnavailable.put("en_CA", "Inventory information is currently unavailable");
        inventoryUnavailable.put("fr_CA", "Les informations sur l'inventaire ne sont pas disponibles actuellement");
        MESSAGES.put("INVENTORY_UNAVAILABLE", inventoryUnavailable);

        Map<String, String> insufficientStock = new HashMap<>();
        insufficientStock.put("en_US", "Insufficient stock for the requested quantity");
        insufficientStock.put("en_CA", "Insufficient stock for the requested quantity");
        insufficientStock.put("fr_CA", "Stock insuffisant pour la quantité demandée");
        MESSAGES.put("INSUFFICIENT_STOCK", insufficientStock);
    }

    public String getMessage(String messageKey, String locale) {
        Map<String, String> messages = MESSAGES.get(messageKey);
        if (messages == null) {
            return messageKey;
        }
        return messages.getOrDefault(locale, messages.get("en_US"));
    }
}

// ==================== USAGE IN DATAFETCHERS ====================

// src/main/java/com/sephora/inventory/datafetchers/QueryDataFetcher.java

package com.sephora.inventory.datafetchers;

import com.netflix.graphql.dgs.DgsComponent;
import com.netflix.graphql.dgs.DgsQuery;
import com.netflix.graphql.dgs.InputArgument;
import com.netflix.graphql.dgs.context.DgsContext;
import com.sephora.inventory.error.SephoraGraphQLException;
import com.sephora.inventory.error.SephoraGraphQLException.ErrorType;
import com.sephora.inventory.model.InventorySupply;
import com.sephora.inventory.service.InventoryService;
import com.sephora.inventory.service.LocalizationService;
import graphql.schema.DataFetchingEnvironment;
import lombok.RequiredArgsConstructor;

import java.util.List;
import java.util.Map;
import java.util.concurrent.CompletableFuture;

@DgsComponent
@RequiredArgsConstructor
public class QueryDataFetcher {

    private final InventoryService inventoryService;
    private final LocalizationService localizationService;

    @DgsQuery
    public CompletableFuture<InventorySupply> inventorySupply(
            @InputArgument String productId,
            @InputArgument String storeId,
            DataFetchingEnvironment dfe
    ) {
        String locale = getLocale(dfe); // Extract from request context

        return inventoryService.getInventorySupply(productId, storeId)
                .thenApply(inventory -> {
                    if (inventory == null) {
                        throw new SephoraGraphQLException(
                                "Inventory not found", // Developer message
                                "ITEM_NOT_FOUND", // Error code
                                ErrorType.ERROR, // Type
                                localizationService.getMessage("ITEM_NOT_FOUND", locale), // User message
                                List.of(
                                        Map.of("key", "productId", "value", List.of(productId)),
                                        Map.of("key", "storeId", "value", List.of(storeId))
                                )
                        );
                    }

                    // Warning for low stock
                    if (inventory.getAvailableQuantity() < 5 && inventory.getAvailableQuantity() > 0) {
                        // Log warning (DGS doesn't support multiple errors easily)
                        logger.warn("Low stock for product {} in store {}: {} units",
                                productId, storeId, inventory.getAvailableQuantity());
                    }

                    return inventory;
                })
                .exceptionally(ex -> {
                    if (ex.getCause() instanceof SephoraGraphQLException) {
                        throw (SephoraGraphQLException) ex.getCause();
                    }
                    throw new SephoraGraphQLException(
                            "Internal server error",
                            "INTERNAL_SERVER_ERROR",
                            ErrorType.ERROR,
                            localizationService.getMessage("INTERNAL_ERROR", locale)
                    );
                });
    }

    private String getLocale(DataFetchingEnvironment dfe) {
        // Extract locale from GraphQL context (set in context builder)
        Map<String, Object> context = DgsContext.getCustomContext(dfe);
        return (String) context.getOrDefault("locale", "en_US");
    }
}
