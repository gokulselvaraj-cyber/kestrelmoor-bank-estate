package com.kestrelmoor.cards.domain

import jakarta.persistence.Column
import jakarta.persistence.Entity
import jakarta.persistence.EnumType
import jakarta.persistence.Enumerated
import jakarta.persistence.Id
import jakarta.persistence.Table
import java.time.Instant
import java.time.YearMonth
import java.util.UUID

enum class CardStatus { ORDERED, ACTIVE, FROZEN, LOST, STOLEN, EXPIRED, REPLACED }

@Entity
@Table(name = "card", schema = "cards")
class Card(
    @Id
    @Column(name = "card_id")
    val cardId: UUID = UUID.randomUUID(),

    @Column(name = "account_id", nullable = false, length = 14)
    val accountId: String,

    @Column(name = "party_id", nullable = false, length = 12)
    val partyId: String,

    @Column(name = "processor_token", nullable = false, length = 40)
    val processorToken: String,

    @Column(name = "last_four", nullable = false, length = 4)
    val lastFour: String,

    @Column(name = "expiry_month", nullable = false)
    val expiryMonth: Int,

    @Column(name = "expiry_year", nullable = false)
    val expiryYear: Int,

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 12)
    var status: CardStatus = CardStatus.ORDERED,

    @Column(name = "contactless", nullable = false)
    var contactless: Boolean = true,

    @Column(name = "issued_at", nullable = false)
    val issuedAt: Instant = Instant.now(),

    @Column(name = "replaced_by")
    var replacedBy: UUID? = null,
) {
    val expiry: YearMonth get() = YearMonth.of(expiryYear, expiryMonth)

    fun isUsable(now: YearMonth): Boolean = status == CardStatus.ACTIVE && !now.isAfter(expiry)
}
