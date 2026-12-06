package com.kestrelmoor.payments.repository;

import java.math.BigDecimal;
import java.time.LocalDate;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

@Repository
public class ExportLogRepository {

    private final JdbcTemplate jdbc;

    public ExportLogRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public boolean alreadyExported(LocalDate businessDate) {
        Integer n = jdbc.queryForObject("SELECT count(*) FROM payments.export_log WHERE business_date = ?",
                Integer.class, businessDate);
        return n != null && n > 0;
    }

    public void record(LocalDate businessDate, int count, BigDecimal total, String fileName) {
        jdbc.update("INSERT INTO payments.export_log (business_date, record_count, total_amount, file_name) "
                + "VALUES (?, ?, ?, ?)", businessDate, count, total, fileName);
    }
}
