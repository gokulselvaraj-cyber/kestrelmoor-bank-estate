package com.kestrelmoor.accounts.service.exception;

import org.springframework.http.HttpStatus;

public class ProductNotAllowedException extends AccountsException {

    public ProductNotAllowedException(String message) {
        super(message);
    }

    @Override
    public HttpStatus status() {
        return HttpStatus.UNPROCESSABLE_ENTITY;
    }

    @Override
    public String code() {
        return "PRODUCT_NOT_ALLOWED";
    }
}
