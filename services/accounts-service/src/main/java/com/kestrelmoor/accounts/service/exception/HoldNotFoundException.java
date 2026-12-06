package com.kestrelmoor.accounts.service.exception;

import org.springframework.http.HttpStatus;

public class HoldNotFoundException extends AccountsException {

    public HoldNotFoundException(String message) {
        super(message);
    }

    @Override
    public HttpStatus status() {
        return HttpStatus.NOT_FOUND;
    }

    @Override
    public String code() {
        return "HOLD_NOT_FOUND";
    }
}
