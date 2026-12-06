package com.kestrelmoor.payments.config;

import io.grpc.ManagedChannel;
import io.grpc.ManagedChannelBuilder;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class FxChannelConfig {

    @Bean(destroyMethod = "shutdown")
    public ManagedChannel fxChannel(PaymentsProperties props) {
        return ManagedChannelBuilder.forTarget(props.fx().target())
                .useTransportSecurity()
                .build();
    }
}
