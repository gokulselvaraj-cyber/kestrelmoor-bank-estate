package com.kestrelmoor.cards

import org.springframework.boot.autoconfigure.SpringBootApplication
import org.springframework.boot.context.properties.ConfigurationPropertiesScan
import org.springframework.boot.runApplication

@SpringBootApplication
@ConfigurationPropertiesScan
class CardsApplication

fun main(args: Array<String>) {
    runApplication<CardsApplication>(*args)
}
