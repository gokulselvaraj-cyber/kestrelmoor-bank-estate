package com.kestrelmoor.accounts.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties(prefix = "accounts")
public record AccountsProperties(Topics topics, CustomerService customerService, Holds holds, Ledger ledger) {

    public record Topics(String opened) {
    }

    public record CustomerService(String baseUrl, int timeoutMs) {
    }

    public record Holds(int defaultExpiryHours, int maxOpenPerAccount) {
    }

    public record Ledger(Ctg ctg, Replica replica) {
    }

    public record Ctg(String host, int port, String server, String program, String transaction, int timeoutMs) {
    }

    public record Replica(String url, String username, String password) {
    }
}
