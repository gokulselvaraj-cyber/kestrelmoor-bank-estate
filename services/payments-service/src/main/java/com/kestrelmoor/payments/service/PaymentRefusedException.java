package com.kestrelmoor.payments.service;

public class PaymentRefusedException extends RuntimeException {

    private final String code;

    public PaymentRefusedException(String code, String message) {
        super(message);
        this.code = code;
    }

    public String code() {
        return code;
    }
}
