package com.kestrelmoor.payments.config;

import com.clearwater.payments.sdk.ClearwaterClient;
import java.time.Duration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class ClearwaterConfig {

    @Bean(destroyMethod = "close")
    public ClearwaterClient clearwaterClient(PaymentsProperties props) {
        PaymentsProperties.Clearwater c = props.clearwater();
        return ClearwaterClient.builder()
                .baseUrl(c.baseUrl())
                .clientId(c.clientId())
                .apiKey(c.apiKey())
                .timeout(Duration.ofMillis(c.timeoutMs()))
                .maxRetries(c.maxRetries())
                .build();
    }
}
