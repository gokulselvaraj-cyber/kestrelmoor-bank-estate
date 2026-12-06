package com.kestrelmoor.cards.domain

import org.springframework.data.jpa.repository.JpaRepository
import java.util.UUID

interface CardRepository : JpaRepository<Card, UUID> {
    fun findByAccountIdOrderByIssuedAtDesc(accountId: String): List<Card>

    fun findByPartyId(partyId: String): List<Card>
}
