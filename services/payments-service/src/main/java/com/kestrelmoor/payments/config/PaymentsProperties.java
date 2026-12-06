package com.kestrelmoor.payments.config;

import java.math.BigDecimal;
import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties(prefix = "payments")
public record PaymentsProperties(Review review, String cutOff, int duplicateWindowMinutes, Topics topics,
                                 AccountsService accountsService, Clearwater clearwater, Fx fx, Export export) {

    public record Review(BigDecimal newPayeeThresholdGbp, BigDecimal alwaysReviewGbp, int newPayeeDays) {
    }

    public record Topics(String settled, String failed) {
    }

    public record AccountsService(String baseUrl, int timeoutMs) {
    }

    public record Clearwater(String baseUrl, String clientId, String apiKey, int timeoutMs, int maxRetries) {
    }

    public record Fx(String target, int deadlineMs) {
    }

    public record Export(String directory, String datasetName, String cron) {
    }
}
