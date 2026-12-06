package com.kestrelmoor.accounts.config;

import com.kestrelmoor.accounts.ledger.BalanceSource;
import com.kestrelmoor.accounts.ledger.CicsBalanceSource;
import com.kestrelmoor.accounts.ledger.ReplicaBalanceSource;
import javax.sql.DataSource;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.jdbc.DataSourceBuilder;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.JdbcTemplate;

/**
 * Chooses the balance source. The mainframe (CICS) is the system of record; the Oracle replica is the
 * migration target and is switched on per environment with features.balance-from-replica.
 */
@Configuration
public class LedgerConfig {

    @Bean
    public BalanceSource balanceSource(AccountsProperties props,
                                       @Value("${features.balance-from-replica:false}") boolean fromReplica) {
        if (fromReplica) {
            AccountsProperties.Replica r = props.ledger().replica();
            DataSource ds = DataSourceBuilder.create()
                    .url(r.url())
                    .username(r.username())
                    .password(r.password())
                    .build();
            return new ReplicaBalanceSource(new JdbcTemplate(ds));
        }
        return new CicsBalanceSource(props.ledger().ctg());
    }
}
