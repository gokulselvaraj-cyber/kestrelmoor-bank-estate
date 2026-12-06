package com.kestrelmoor.payments.client;

import com.kestrelmoor.payments.config.PaymentsProperties;
import com.northbridge.fx.v1.FxQuoteServiceGrpc;
import com.northbridge.fx.v1.Quote;
import com.northbridge.fx.v1.QuoteRequest;
import io.grpc.ManagedChannel;
import io.grpc.StatusRuntimeException;
import java.math.BigDecimal;
import java.util.concurrent.TimeUnit;
import org.springframework.stereotype.Component;

/** Gets a firm FX quote from Northbridge FX (gRPC, contracts/proto/fx_quote.proto) for non-GBP payments. */
@Component
public class FxQuoteClient {

    private final FxQuoteServiceGrpc.FxQuoteServiceBlockingStub stub;
    private final int deadlineMs;

    public FxQuoteClient(ManagedChannel fxChannel, PaymentsProperties props) {
        this.stub = FxQuoteServiceGrpc.newBlockingStub(fxChannel);
        this.deadlineMs = props.fx().deadlineMs();
    }

    public FxQuote quote(String sellCurrency, String buyCurrency, BigDecimal buyAmount) {
        QuoteRequest request = QuoteRequest.newBuilder()
                .setSellCurrency(sellCurrency)
                .setBuyCurrency(buyCurrency)
                .setBuyAmountMinor(buyAmount.movePointRight(2).longValueExact())
                .setClientRef("KESTRELMOOR")
                .build();
        try {
            Quote q = stub.withDeadlineAfter(deadlineMs, TimeUnit.MILLISECONDS).getQuote(request);
            return new FxQuote(q.getQuoteId(), new BigDecimal(q.getRate()),
                    BigDecimal.valueOf(q.getSellAmountMinor()).movePointLeft(2));
        } catch (StatusRuntimeException e) {
            throw new IllegalStateException("FX quote unavailable: " + e.getStatus().getCode(), e);
        }
    }

    public record FxQuote(String quoteId, BigDecimal rate, BigDecimal sellAmountGbp) {
    }
}
