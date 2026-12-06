package com.kestrelmoor.payments.client;

import com.clearwater.payments.sdk.ClearwaterClient;
import com.clearwater.payments.sdk.ClearwaterException;
import com.clearwater.payments.sdk.model.TransferRequest;
import com.clearwater.payments.sdk.model.TransferResult;
import com.kestrelmoor.payments.domain.Payee;
import com.kestrelmoor.payments.domain.Payment;
import org.springframework.stereotype.Component;

/** Submits an outbound transfer to the Clearwater Payment Network through the vendored SDK. */
@Component
public class ClearwaterGateway {

    private final ClearwaterClient client;

    public ClearwaterGateway(ClearwaterClient client) {
        this.client = client;
    }

    public TransferResult submit(Payment payment, Payee payee, String debtorSortCode, String debtorAccount) {
        TransferRequest request = TransferRequest.builder()
                .debtorSortCode(debtorSortCode.replace("-", ""))
                .debtorAccount(debtorAccount)
                .creditorSortCode(payee.getSortCode().replace("-", ""))
                .creditorAccount(payee.getAccountNumber())
                .creditorName(payee.getName())
                .amountMinor(payment.getAmount().movePointRight(2).longValueExact())
                .currency(payment.getCurrency())
                .reference(payment.getReference())
                .endToEndId(payment.getPaymentId().toString())
                .build();
        try {
            return client.submitTransfer(request);
        } catch (ClearwaterException e) {
            return TransferResult.rejected(e.reasonCode());
        }
    }
}
