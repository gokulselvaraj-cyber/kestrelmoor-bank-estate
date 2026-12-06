      *================================================================*
      * TXNREC   - POSTED TRANSACTION (KM.LEDGER.TXNHIST), LRECL 150
      *================================================================*
       01  TXN-RECORD.
           05  TXN-ACCT-KEY.
               10  TXN-SORT              PIC X(06).
               10  TXN-ACCT              PIC X(08).
           05  TXN-POST-DATE             PIC X(08).
           05  TXN-SEQ                   PIC 9(07).
           05  TXN-TYPE                  PIC X(02).
               88  TXN-PAYMENT-OUT       VALUE 'PO'.
               88  TXN-PAYMENT-IN        VALUE 'PI'.
               88  TXN-INTEREST          VALUE 'IN'.
               88  TXN-FEE               VALUE 'FE'.
               88  TXN-CARD              VALUE 'CD'.
           05  TXN-DESC                  PIC X(30).
           05  TXN-MCC                   PIC X(04).
           05  TXN-AMOUNT                PIC S9(11)V99 COMP-3.
           05  TXN-BAL-AFTER             PIC S9(11)V99 COMP-3.
           05  TXN-SOURCE                PIC X(08).
           05  TXN-REF                   PIC X(18).
           05  TXN-PAY-ID                PIC X(36).
           05  FILLER                    PIC X(09).
