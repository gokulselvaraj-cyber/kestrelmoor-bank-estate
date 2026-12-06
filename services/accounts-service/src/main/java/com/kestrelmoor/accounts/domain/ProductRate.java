package com.kestrelmoor.accounts.domain;

import jakarta.persistence.Column;
import jakarta.persistence.EmbeddedId;
import jakarta.persistence.Entity;
import jakarta.persistence.Table;
import java.math.BigDecimal;

@Entity
@Table(name = "product_rate", schema = "accounts")
public class ProductRate {

    @EmbeddedId
    private ProductRateId id;

    @Column(name = "aer_percent", nullable = false)
    private BigDecimal aerPercent;

    @Column(name = "gross_percent", nullable = false)
    private BigDecimal grossPercent;

    protected ProductRate() {
    }

    public ProductRateId getId() {
        return id;
    }

    public BigDecimal getAerPercent() {
        return aerPercent;
    }

    public BigDecimal getGrossPercent() {
        return grossPercent;
    }
}
