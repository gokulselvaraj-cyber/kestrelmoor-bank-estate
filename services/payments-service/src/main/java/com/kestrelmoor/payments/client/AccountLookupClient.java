package com.kestrelmoor.payments.client;

import com.kestrelmoor.payments.config.PaymentsProperties;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

/** Reads sort code and account number of the paying account from accounts-service. */
@Component
public class AccountLookupClient {

    private final RestClient rest;

    public AccountLookupClient(PaymentsProperties props) {
        this.rest = RestClient.builder().baseUrl(props.accountsService().baseUrl()).build();
    }

    public AccountRef lookup(String accountId) {
        return rest.get().uri("/v1/accounts/{accountId}", accountId).retrieve().body(AccountRef.class);
    }

    public record AccountRef(String accountId, String partyId, String sortCode, String accountNumber, String status) {
    }
}
