package com.kestrelmoor.cards.service

import com.kestrelmoor.cards.config.CardsProperties
import com.kestrelmoor.cards.domain.Card
import com.kestrelmoor.cards.domain.CardRepository
import com.kestrelmoor.cards.domain.CardStatus
import com.kestrelmoor.cards.processor.CardProcessorClient
import com.kestrelmoor.cards.processor.IssuedCard
import io.mockk.every
import io.mockk.mockk
import io.mockk.slot
import io.mockk.verify
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.assertThrows
import java.util.Optional

class CardServiceTest {
    private val repo = mockk<CardRepository>(relaxed = true)
    private val processor = mockk<CardProcessorClient>(relaxed = true)
    private val props = CardsProperties(CardsProperties.Processor("http://x", "P", 1000), listOf("CUR", "STU"), 5)
    private val service = CardService(repo, processor, props)

    @Test
    fun `savings accounts get no card`() {
        assertNull(service.issueForNewAccount("KMA-0000000001", "KMC-10000001", "SAV", "A N OTHER"))
        verify(exactly = 0) { processor.issue(any(), any()) }
    }

    @Test
    fun `current account gets one card`() {
        every { repo.findByAccountIdOrderByIssuedAtDesc(any()) } returns emptyList()
        every { processor.issue(any(), any()) } returns IssuedCard("tok_1", "4242", 11, 2030)
        val saved = slot<Card>()
        every { repo.save(capture(saved)) } answers { saved.captured }
        val card = service.issueForNewAccount("KMA-0000000001", "KMC-10000001", "CUR", "A N OTHER")
        assertEquals("4242", card?.lastFour)
        assertEquals(CardStatus.ORDERED, card?.status)
    }

    @Test
    fun `only an active card can be frozen`() {
        val card = Card(accountId = "KMA-0000000001", partyId = "KMC-10000001", processorToken = "tok",
            lastFour = "4242", expiryMonth = 1, expiryYear = 2030, status = CardStatus.ORDERED)
        every { repo.findById(card.cardId) } returns Optional.of(card)
        assertThrows<CardStateConflict> { service.freeze(card.cardId, "KMC-10000001") }
    }

    @Test
    fun `another customer's card is not found`() {
        val card = Card(accountId = "KMA-0000000001", partyId = "KMC-10000001", processorToken = "tok",
            lastFour = "4242", expiryMonth = 1, expiryYear = 2030, status = CardStatus.ACTIVE)
        every { repo.findById(card.cardId) } returns Optional.of(card)
        assertThrows<CardNotFound> { service.freeze(card.cardId, "KMC-99999999") }
    }
}
