package com.kestrelmoor.cards.events

import com.kestrelmoor.cards.service.CardService
import com.kestrelmoor.events.AccountOpened
import org.slf4j.LoggerFactory
import org.springframework.kafka.annotation.KafkaListener
import org.springframework.stereotype.Component

/** Orders a debit card when a current account is opened (topic accounts.opened). */
@Component
class AccountOpenedListener(private val cards: CardService) {
    private val log = LoggerFactory.getLogger(javaClass)

    @KafkaListener(topics = ["accounts.opened"])
    fun onAccountOpened(event: AccountOpened) {
        try {
            cards.issueForNewAccount(
                accountId = event.accountId.toString(),
                partyId = event.partyId.toString(),
                productCode = event.productCode.toString(),
                embossName = "CARDHOLDER",
            )
        } catch (e: Exception) {
            log.error("Card issue failed for {}", event.accountId, e)
            throw e
        }
    }
}
