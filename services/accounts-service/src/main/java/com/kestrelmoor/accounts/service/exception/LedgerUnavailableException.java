package com.kestrelmoor.accounts.service.exception;

import org.springframework.http.HttpStatus;

public class LedgerUnavailableException extends AccountsException {

    public LedgerUnavailableException(String message) {
        super(message);
    }

    @Override
    public HttpStatus status() {
        return HttpStatus.SERVICE_UNAVAILABLE;
    }

    @Override
    public String code() {
        return "LEDGER_UNAVAILABLE";
    }
}
