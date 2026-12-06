package com.kestrelmoor.accounts.service.exception;

import org.springframework.http.HttpStatus;

public class TooManyHoldsException extends AccountsException {

    public TooManyHoldsException(String message) {
        super(message);
    }

    @Override
    public HttpStatus status() {
        return HttpStatus.CONFLICT;
    }

    @Override
    public String code() {
        return "TOO_MANY_HOLDS";
    }
}
