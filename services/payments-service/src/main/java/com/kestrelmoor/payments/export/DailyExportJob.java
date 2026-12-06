package com.kestrelmoor.payments.export;

import com.kestrelmoor.payments.client.AccountLookupClient;
import com.kestrelmoor.payments.client.AccountLookupClient.AccountRef;
import com.kestrelmoor.payments.config.PaymentsProperties;
import com.kestrelmoor.payments.domain.Payment;
import com.kestrelmoor.payments.domain.PaymentStatus;
import com.kestrelmoor.payments.repository.ExportLogRepository;
import com.kestrelmoor.payments.repository.PaymentRepository;
import java.io.BufferedWriter;
import java.io.IOException;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Clock;
import java.time.LocalDate;
import java.util.List;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * Writes the day's settled payments to KM.PAYMENTS.DAILY for the mainframe end-of-day run (job KMEOD,
 * step KMPOST01). The file is picked up by the SFTP connector at 21:15.
 */
@Component
public class DailyExportJob {

    private static final Logger log = LoggerFactory.getLogger(DailyExportJob.class);

    private final PaymentRepository payments;
    private final ExportLogRepository exportLog;
    private final AccountLookupClient accounts;
    private final PaymentsProperties.Export export;
    private final Clock clock;

    public DailyExportJob(PaymentRepository payments, ExportLogRepository exportLog, AccountLookupClient accounts,
                          PaymentsProperties props, Clock clock) {
        this.payments = payments;
        this.exportLog = exportLog;
        this.accounts = accounts;
        this.export = props.export();
        this.clock = clock;
    }

    @Scheduled(cron = "${payments.export.cron}", zone = "Europe/London")
    public void run() {
        LocalDate today = LocalDate.now(clock);
        if (exportLog.alreadyExported(today)) {
            log.info("Export for {} already written", today);
            return;
        }
        List<Payment> settled = payments.findByValueDateAndStatus(today, PaymentStatus.SETTLED);
        String fileName = export.datasetName() + ".D" + today.toString().replace("-", "").substring(2) + ".dat";
        Path target = Path.of(export.directory(), fileName);
        BigDecimal total = BigDecimal.ZERO;
        try (BufferedWriter out = Files.newBufferedWriter(target, StandardCharsets.US_ASCII)) {
            for (Payment p : settled) {
                AccountRef ref = accounts.lookup(p.getAccountId());
                out.write(PaymentRecordFormatter.format(p, ref.sortCode(), ref.accountNumber()));
                out.newLine();
                total = total.add(p.getAmount());
            }
        } catch (IOException e) {
            throw new IllegalStateException("Could not write " + target, e);
        }
        exportLog.record(today, settled.size(), total, fileName);
        log.info("Wrote {} payments totalling {} to {}", settled.size(), total, target);
    }
}
