package com.kestrelmoor.payments.events;

import com.kestrelmoor.events.PaymentFailed;
import com.kestrelmoor.events.PaymentSettled;
import com.kestrelmoor.payments.config.PaymentsProperties;
import com.kestrelmoor.payments.domain.Payment;
import org.apache.avro.specific.SpecificRecord;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.stereotype.Component;

/** Publishes payments.settled and payments.failed (contracts/avro). notification-consumer reads both. */
@Component
public class PaymentEventPublisher {

    private final KafkaTemplate<String, SpecificRecord> kafka;
    private final PaymentsProperties.Topics topics;

    public PaymentEventPublisher(KafkaTemplate<String, SpecificRecord> kafka, PaymentsProperties props) {
        this.kafka = kafka;
        this.topics = props.topics();
    }

    public void settled(Payment p) {
        PaymentSettled event = PaymentSettled.newBuilder()
                .setPaymentId(p.getPaymentId().toString())
                .setAccountId(p.getAccountId())
                .setPartyId(p.getPartyId())
                .setAmountMinor(p.getAmount().movePointRight(2).longValueExact())
                .setCurrency(p.getCurrency())
                .setReference(p.getReference())
                .setSettledAt(p.getSettledAt().toEpochMilli())
                .build();
        kafka.send(topics.settled(), p.getAccountId(), event);
    }

    public void failed(Payment p) {
        PaymentFailed event = PaymentFailed.newBuilder()
                .setPaymentId(p.getPaymentId().toString())
                .setAccountId(p.getAccountId())
                .setPartyId(p.getPartyId())
                .setReasonCode(p.getReasonCode())
                .build();
        kafka.send(topics.failed(), p.getAccountId(), event);
    }
}
