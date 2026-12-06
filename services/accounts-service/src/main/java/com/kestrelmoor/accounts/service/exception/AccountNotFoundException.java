package com.kestrelmoor.accounts.service.exception;

import org.springframework.http.HttpStatus;

public class AccountNotFoundException extends AccountsException {

    public AccountNotFoundException(String message) {
        super(message);
    }

    @Override
    public HttpStatus status() {
        return HttpStatus.NOT_FOUND;
    }

    @Override
    public String code() {
        return "ACCOUNT_NOT_FOUND";
    }
}
