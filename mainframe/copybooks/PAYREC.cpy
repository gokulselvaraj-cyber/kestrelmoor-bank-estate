      *================================================================*
      * PAYREC   - ONE OUTBOUND PAYMENT FROM KM.PAYMENTS.DAILY
      *            WRITTEN BY PAYMENTS-SERVICE DAILYEXPORTJOB, LRECL 90
      *================================================================*
       01  PAY-RECORD.
           05  PAY-ID                    PIC X(36).
           05  PAY-SORT                  PIC X(06).
           05  PAY-ACCT                  PIC X(08).
           05  PAY-AMOUNT                PIC 9(11)V99.
           05  PAY-DIRECTION             PIC X(01).
               88  PAY-DEBIT             VALUE 'D'.
               88  PAY-CREDIT            VALUE 'C'.
           05  PAY-VALUE-DATE            PIC X(08).
           05  PAY-REF                   PIC X(18).
