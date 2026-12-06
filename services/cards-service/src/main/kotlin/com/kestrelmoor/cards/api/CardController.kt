package com.kestrelmoor.cards.api

import com.kestrelmoor.cards.domain.Card
import com.kestrelmoor.cards.service.CardNotFound
import com.kestrelmoor.cards.service.CardService
import com.kestrelmoor.cards.service.CardStateConflict
import org.springframework.http.HttpStatus
import org.springframework.http.ResponseEntity
import org.springframework.security.core.annotation.AuthenticationPrincipal
import org.springframework.security.oauth2.jwt.Jwt
import org.springframework.web.bind.annotation.ExceptionHandler
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PathVariable
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.RequestMapping
import org.springframework.web.bind.annotation.RestController
import java.util.UUID

data class CardView(val cardId: UUID, val accountId: String, val lastFour: String, val expiry: String,
                    val status: String, val contactless: Boolean)

data class LostRequest(val stolen: Boolean, val embossName: String)

private fun Card.view() = CardView(cardId, accountId, lastFour, "%02d/%02d".format(expiryMonth, expiryYear % 100),
    status.name, contactless)

@RestController
@RequestMapping("/v1/cards")
class CardController(private val cards: CardService) {

    @GetMapping
    fun mine(@AuthenticationPrincipal jwt: Jwt): List<CardView> =
        cards.forParty(jwt.getClaimAsString("party_id")).map { it.view() }

    @PostMapping("/{cardId}/freeze")
    fun freeze(@AuthenticationPrincipal jwt: Jwt, @PathVariable cardId: UUID): CardView =
        cards.freeze(cardId, jwt.getClaimAsString("party_id")).view()

    @PostMapping("/{cardId}/unfreeze")
    fun unfreeze(@AuthenticationPrincipal jwt: Jwt, @PathVariable cardId: UUID): CardView =
        cards.unfreeze(cardId, jwt.getClaimAsString("party_id")).view()

    @PostMapping("/{cardId}/lost")
    fun lost(@AuthenticationPrincipal jwt: Jwt, @PathVariable cardId: UUID, @RequestBody req: LostRequest): CardView =
        cards.reportLost(cardId, jwt.getClaimAsString("party_id"), req.stolen, req.embossName).view()

    @ExceptionHandler(CardNotFound::class)
    fun notFound(e: CardNotFound) = ResponseEntity.status(HttpStatus.NOT_FOUND).body(mapOf("code" to "CARD_NOT_FOUND"))

    @ExceptionHandler(CardStateConflict::class)
    fun conflict(e: CardStateConflict) =
        ResponseEntity.status(HttpStatus.CONFLICT).body(mapOf("code" to "CARD_STATE", "message" to e.message))
}
