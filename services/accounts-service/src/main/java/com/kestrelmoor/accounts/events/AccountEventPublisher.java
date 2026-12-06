package com.kestrelmoor.accounts.events;

import com.kestrelmoor.accounts.config.AccountsProperties;
import com.kestrelmoor.accounts.domain.Account;
import com.kestrelmoor.events.AccountOpened;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.stereotype.Component;

/** Publishes accounts.opened (Avro AccountOpened, contracts/avro/AccountOpened.avsc). */
@Component
public class AccountEventPublisher {

    private static final Logger log = LoggerFactory.getLogger(AccountEventPublisher.class);

    private final KafkaTemplate<String, AccountOpened> kafka;
    private final String topic;

    public AccountEventPublisher(KafkaTemplate<String, AccountOpened> kafka, AccountsProperties props) {
        this.kafka = kafka;
        this.topic = props.topics().opened();
    }

    public void accountOpened(Account account) {
        AccountOpened event = AccountOpened.newBuilder()
                .setAccountId(account.getAccountId())
                .setPartyId(account.getPartyId())
                .setProductCode(account.getProductCode().name())
                .setSortCode(account.getSortCode())
                .setOpenedAt(account.getOpenedAt().toEpochMilli())
                .build();
        kafka.send(topic, account.getAccountId(), event)
                .whenComplete((r, e) -> {
                    if (e != null) {
                        log.error("accounts.opened publish failed for {}", account.getAccountId(), e);
                    }
                });
    }
}
