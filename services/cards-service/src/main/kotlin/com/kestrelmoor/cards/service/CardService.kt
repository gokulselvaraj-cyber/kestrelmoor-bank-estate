package com.kestrelmoor.cards.service

import com.kestrelmoor.cards.config.CardsProperties
import com.kestrelmoor.cards.domain.Card
import com.kestrelmoor.cards.domain.CardRepository
import com.kestrelmoor.cards.domain.CardStatus
import com.kestrelmoor.cards.processor.CardProcessorClient
import org.slf4j.LoggerFactory
import org.springframework.stereotype.Service
import org.springframework.transaction.annotation.Transactional
import java.util.UUID

class CardNotFound(id: UUID) : RuntimeException("No card $id")
class CardStateConflict(message: String) : RuntimeException(message)

@Service
class CardService(
    private val cards: CardRepository,
    private val processor: CardProcessorClient,
    private val props: CardsProperties,
) {
    private val log = LoggerFactory.getLogger(javaClass)

    /** Called for accounts.opened. Savings products get no card. */
    @Transactional
    fun issueForNewAccount(accountId: String, partyId: String, productCode: String, embossName: String): Card? {
        if (productCode !in props.issueForProducts) {
            return null
        }
        if (cards.findByAccountIdOrderByIssuedAtDesc(accountId).isNotEmpty()) {
            log.info("Card already issued for {}", accountId)
            return null
        }
        val issued = processor.issue(accountId, embossName)
        val card = cards.save(
            Card(
                accountId = accountId, partyId = partyId, processorToken = issued.token,
                lastFour = issued.lastFour, expiryMonth = issued.expiryMonth, expiryYear = issued.expiryYear,
            ),
        )
        log.info("Ordered card ****{} for account {}", card.lastFour, accountId)
        return card
    }

    @Transactional
    fun freeze(cardId: UUID, partyId: String): Card = change(cardId, partyId) { card ->
        if (card.status != CardStatus.ACTIVE) throw CardStateConflict("Only an active card can be frozen")
        processor.setBlock(card.processorToken, true, "CUSTOMER_FREEZE")
        card.status = CardStatus.FROZEN
    }

    @Transactional
    fun unfreeze(cardId: UUID, partyId: String): Card = change(cardId, partyId) { card ->
        if (card.status != CardStatus.FROZEN) throw CardStateConflict("Card is not frozen")
        processor.setBlock(card.processorToken, false, "CUSTOMER_UNFREEZE")
        card.status = CardStatus.ACTIVE
    }

    /** Lost or stolen: block for good and order a replacement with a new number. */
    @Transactional
    fun reportLost(cardId: UUID, partyId: String, stolen: Boolean, embossName: String): Card {
        val old = owned(cardId, partyId)
        if (old.status in setOf(CardStatus.LOST, CardStatus.STOLEN, CardStatus.REPLACED)) {
            throw CardStateConflict("Card already reported")
        }
        processor.setBlock(old.processorToken, true, if (stolen) "STOLEN" else "LOST")
        old.status = if (stolen) CardStatus.STOLEN else CardStatus.LOST
        val issued = processor.issue(old.accountId, embossName)
        val replacement = cards.save(
            Card(
                accountId = old.accountId, partyId = old.partyId, processorToken = issued.token,
                lastFour = issued.lastFour, expiryMonth = issued.expiryMonth, expiryYear = issued.expiryYear,
            ),
        )
        old.replacedBy = replacement.cardId
        return replacement
    }

    fun forParty(partyId: String): List<Card> = cards.findByPartyId(partyId)

    private fun owned(cardId: UUID, partyId: String): Card {
        val card = cards.findById(cardId).orElseThrow { CardNotFound(cardId) }
        if (card.partyId != partyId) throw CardNotFound(cardId)
        return card
    }

    private fun change(cardId: UUID, partyId: String, block: (Card) -> Unit): Card {
        val card = owned(cardId, partyId)
        block(card)
        return card
    }
}
