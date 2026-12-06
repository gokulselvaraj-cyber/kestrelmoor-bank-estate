package com.kestrelmoor.accounts.service.exception;

import org.springframework.http.HttpStatus;

public class KycNotPassedException extends AccountsException {

    public KycNotPassedException(String message) {
        super(message);
    }

    @Override
    public HttpStatus status() {
        return HttpStatus.UNPROCESSABLE_ENTITY;
    }

    @Override
    public String code() {
        return "KYC_NOT_PASSED";
    }
}
