package com.kestrelmoor.accounts.service.exception;

import org.springframework.http.HttpStatus;

public class AccountNotTransactableException extends AccountsException {

    public AccountNotTransactableException(String message) {
        super(message);
    }

    @Override
    public HttpStatus status() {
        return HttpStatus.CONFLICT;
    }

    @Override
    public String code() {
        return "ACCOUNT_NOT_TRANSACTABLE";
    }
}
