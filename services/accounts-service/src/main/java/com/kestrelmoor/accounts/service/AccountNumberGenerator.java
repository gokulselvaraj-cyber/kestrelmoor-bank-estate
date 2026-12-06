package com.kestrelmoor.accounts.service;

import com.kestrelmoor.accounts.domain.ProductCode;
import com.kestrelmoor.accounts.repository.AccountRepository;
import java.security.SecureRandom;
import org.springframework.stereotype.Component;

/** Allocates sort code and account number. Modulus check digits follow the bank's weighting table W1. */
@Component
public class AccountNumberGenerator {

    private static final int[] WEIGHTS = {7, 1, 3, 9, 7, 1, 3};
    private static final String RETAIL_SORT_CODE = "40-12-61";
    private static final String BUSINESS_SORT_CODE = "40-12-74";

    private final SecureRandom random = new SecureRandom();
    private final AccountRepository accounts;

    public AccountNumberGenerator(AccountRepository accounts) {
        this.accounts = accounts;
    }

    public String sortCodeFor(ProductCode product) {
        return product == ProductCode.BUS ? BUSINESS_SORT_CODE : RETAIL_SORT_CODE;
    }

    public String nextAccountNumber(String sortCode) {
        for (int attempt = 0; attempt < 20; attempt++) {
            String body = String.format("%07d", random.nextInt(10_000_000));
            String candidate = body + checkDigit(body);
            if (!accounts.existsBySortCodeAndAccountNumber(sortCode, candidate)) {
                return candidate;
            }
        }
        throw new IllegalStateException("Could not allocate an account number for " + sortCode);
    }

    public String nextAccountId() {
        return "KMA-" + String.format("%010d", Math.abs(random.nextLong()) % 10_000_000_000L);
    }

    static int checkDigit(String sevenDigits) {
        int total = 0;
        for (int i = 0; i < 7; i++) {
            total += (sevenDigits.charAt(i) - '0') * WEIGHTS[i];
        }
        return (10 - (total % 10)) % 10;
    }
}
