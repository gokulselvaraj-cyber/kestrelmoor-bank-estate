package com.kestrelmoor.accounts.service;

import com.kestrelmoor.accounts.api.dto.AccountResponse;
import com.kestrelmoor.accounts.api.dto.OpenAccountRequest;
import com.kestrelmoor.accounts.client.CustomerServiceClient;
import com.kestrelmoor.accounts.client.CustomerServiceClient.KycStatus;
import com.kestrelmoor.accounts.domain.Account;
import com.kestrelmoor.accounts.domain.ProductCode;
import com.kestrelmoor.accounts.events.AccountEventPublisher;
import com.kestrelmoor.accounts.repository.AccountRepository;
import com.kestrelmoor.accounts.service.exception.AccountNotFoundException;
import com.kestrelmoor.accounts.service.exception.KycNotPassedException;
import com.kestrelmoor.accounts.service.exception.ProductNotAllowedException;
import java.math.BigDecimal;
import java.util.List;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AccountService {

    private static final Logger log = LoggerFactory.getLogger(AccountService.class);
    private static final BigDecimal MAX_STUDENT_OVERDRAFT = new BigDecimal("2000.00");
    private static final BigDecimal MAX_RETAIL_OVERDRAFT = new BigDecimal("5000.00");
    private static final int MAX_ISA_PER_PARTY = 1;

    private final AccountRepository accounts;
    private final CustomerServiceClient customers;
    private final AccountNumberGenerator numbers;
    private final AccountEventPublisher events;

    public AccountService(AccountRepository accounts, CustomerServiceClient customers,
                          AccountNumberGenerator numbers, AccountEventPublisher events) {
        this.accounts = accounts;
        this.customers = customers;
        this.numbers = numbers;
        this.events = events;
    }

    @Transactional
    public AccountResponse open(OpenAccountRequest request) {
        KycStatus kyc = customers.kycStatus(request.partyId());
        if (kyc != KycStatus.PASSED) {
            throw new KycNotPassedException("Party " + request.partyId() + " has KYC status " + kyc);
        }
        ProductCode product = request.productCode();
        if (product == ProductCode.ISA
                && accounts.countByPartyIdAndProductCode(request.partyId(), ProductCode.ISA) >= MAX_ISA_PER_PARTY) {
            throw new ProductNotAllowedException("Only one Cash ISA may be opened per tax year");
        }
        String sortCode = numbers.sortCodeFor(product);
        Account account = new Account(numbers.nextAccountId(), request.partyId(), product, sortCode,
                numbers.nextAccountNumber(sortCode));
        account.setOverdraftLimit(overdraftFor(product, request.requestedOverdraft()));
        account.activate();
        accounts.save(account);
        events.accountOpened(account);
        log.info("Opened {} account {} for party {} via {}", product, account.getAccountId(),
                request.partyId(), request.channel());
        return toResponse(account);
    }

    BigDecimal overdraftFor(ProductCode product, BigDecimal requested) {
        if (requested == null || !product.isCurrentAccount()) {
            return BigDecimal.ZERO;
        }
        BigDecimal cap = product == ProductCode.STU ? MAX_STUDENT_OVERDRAFT : MAX_RETAIL_OVERDRAFT;
        return requested.min(cap);
    }

    @Transactional(readOnly = true)
    public AccountResponse get(String accountId) {
        return toResponse(find(accountId));
    }

    @Transactional(readOnly = true)
    public List<AccountResponse> forParty(String partyId) {
        return accounts.findByPartyIdOrderByOpenedAtDesc(partyId).stream().map(AccountService::toResponse).toList();
    }

    public Account find(String accountId) {
        return accounts.findById(accountId)
                .orElseThrow(() -> new AccountNotFoundException("No account " + accountId));
    }

    static AccountResponse toResponse(Account a) {
        return new AccountResponse(a.getAccountId(), a.getPartyId(), a.getProductCode(), a.getSortCode(),
                a.getAccountNumber(), a.getStatus(), a.getOverdraftLimit(), a.getOpenedAt());
    }
}
