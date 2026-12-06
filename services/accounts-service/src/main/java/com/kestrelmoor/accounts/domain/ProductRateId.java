package com.kestrelmoor.accounts.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Embeddable;
import java.io.Serializable;
import java.time.LocalDate;
import java.util.Objects;

@Embeddable
public class ProductRateId implements Serializable {

    @Column(name = "product_code", length = 3)
    private String productCode;

    @Column(name = "effective_from")
    private LocalDate effectiveFrom;

    protected ProductRateId() {
    }

    public ProductRateId(String productCode, LocalDate effectiveFrom) {
        this.productCode = productCode;
        this.effectiveFrom = effectiveFrom;
    }

    public String getProductCode() {
        return productCode;
    }

    public LocalDate getEffectiveFrom() {
        return effectiveFrom;
    }

    @Override
    public boolean equals(Object o) {
        if (this == o) {
            return true;
        }
        if (!(o instanceof ProductRateId other)) {
            return false;
        }
        return Objects.equals(productCode, other.productCode) && Objects.equals(effectiveFrom, other.effectiveFrom);
    }

    @Override
    public int hashCode() {
        return Objects.hash(productCode, effectiveFrom);
    }
}
