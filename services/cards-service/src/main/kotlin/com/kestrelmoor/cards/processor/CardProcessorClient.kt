package com.kestrelmoor.cards.processor

import com.kestrelmoor.cards.config.CardsProperties
import org.springframework.http.client.SimpleClientHttpRequestFactory
import org.springframework.stereotype.Component
import org.springframework.web.client.RestClient
import org.springframework.web.client.body
import java.time.Duration

data class IssuedCard(val token: String, val lastFour: String, val expiryMonth: Int, val expiryYear: Int)

/**
 * Northgate Card Processing holds the card numbers; we only ever see a token and the last four digits.
 */
@Component
class CardProcessorClient(props: CardsProperties) {
    private val programme = props.processor.programmeId
    private val rest: RestClient = RestClient.builder()
        .baseUrl(props.processor.baseUrl)
        .requestFactory(SimpleClientHttpRequestFactory().apply {
            setConnectTimeout(Duration.ofMillis(props.processor.timeoutMs.toLong()))
            setReadTimeout(Duration.ofMillis(props.processor.timeoutMs.toLong()))
        })
        .build()

    fun issue(accountRef: String, embossName: String): IssuedCard =
        rest.post()
            .uri("/programmes/{programme}/cards", programme)
            .body(mapOf("accountRef" to accountRef, "embossName" to embossName.uppercase().take(26)))
            .retrieve()
            .body<IssuedCard>() ?: error("Empty issue response")

    fun setBlock(token: String, blocked: Boolean, reason: String) {
        rest.put()
            .uri("/cards/{token}/block", token)
            .body(mapOf("blocked" to blocked, "reason" to reason))
            .retrieve()
            .toBodilessEntity()
    }
}
