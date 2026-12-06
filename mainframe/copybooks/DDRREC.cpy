      *================================================================*
      * DDRREC   - RETURNED DIRECT DEBIT (KM.BACS.RETURNS), LRECL 100
      *            ONE RECORD PER DEBIT THE PAYER'S BANK SENT BACK.
      *================================================================*
       01  DDR-RECORD.
           05  DDR-SORT                  PIC X(06).
           05  DDR-ACCT                  PIC X(08).
           05  DDR-AMOUNT                PIC 9(09)V99.
           05  DDR-ORIG-DATE             PIC X(08).
           05  DDR-REASON                PIC X(01).
               88  DDR-NO-FUNDS          VALUE '0'.
               88  DDR-NO-INSTRUCTION    VALUE '1'.
               88  DDR-PAYER-DECEASED    VALUE '2'.
               88  DDR-ACCOUNT-CLOSED    VALUE 'B'.
           05  DDR-ORIGINATOR            PIC X(18).
           05  DDR-REF                   PIC X(18).
           05  FILLER                    PIC X(30).
