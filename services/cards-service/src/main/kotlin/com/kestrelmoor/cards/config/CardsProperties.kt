package com.kestrelmoor.cards.config

import org.springframework.boot.context.properties.ConfigurationProperties

@ConfigurationProperties(prefix = "cards")
data class CardsProperties(
    val processor: Processor,
    val issueForProducts: List<String>,
    val replacementDeliveryDays: Int,
) {
    data class Processor(val baseUrl: String, val programmeId: String, val timeoutMs: Int)
}
