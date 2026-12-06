package com.kestrelmoor.accounts.config;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.Customizer;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.web.SecurityFilterChain;

@Configuration
public class SecurityConfig {

    @Bean
    SecurityFilterChain filterChain(HttpSecurity http) throws Exception {
        http
            .csrf(c -> c.disable())
            .sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
            .authorizeHttpRequests(a -> a
                .requestMatchers("/actuator/health/**", "/actuator/info").permitAll()
                .requestMatchers("/actuator/prometheus").hasAuthority("SCOPE_metrics")
                .requestMatchers(HttpMethod.POST, "/v1/accounts/*/holds").hasAuthority("SCOPE_holds.write")
                .requestMatchers(HttpMethod.DELETE, "/v1/accounts/*/holds/*").hasAuthority("SCOPE_holds.write")
                .requestMatchers(HttpMethod.POST, "/v1/accounts").hasAuthority("SCOPE_accounts.write")
                .requestMatchers("/v1/**").hasAuthority("SCOPE_accounts.read")
                .anyRequest().denyAll())
            .oauth2ResourceServer(o -> o.jwt(Customizer.withDefaults()));
        return http.build();
    }
}
