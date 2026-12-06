package com.kestrelmoor.accounts.service.exception;

import org.springframework.http.HttpStatus;

public abstract class AccountsException extends RuntimeException {

    protected AccountsException(String message) {
        super(message);
    }

    public abstract HttpStatus status();

    public abstract String code();
}
