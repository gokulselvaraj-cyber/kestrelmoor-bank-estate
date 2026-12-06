      *================================================================*
      * BALCOMM  - COMMAREA FOR KMBAL00 (TRANSACTION KMBI), 29 BYTES
      *            CALLED FROM ACCOUNTS-SERVICE THROUGH CTG
      *================================================================*
       01  BAL-COMMAREA.
           05  BAL-SORT                  PIC X(06).
           05  BAL-ACCT                  PIC X(08).
           05  BAL-RC                    PIC X(02).
               88  BAL-OK                VALUE '00'.
               88  BAL-NOT-FOUND         VALUE '04'.
               88  BAL-CLOSED            VALUE '08'.
               88  BAL-ERROR             VALUE '12'.
           05  BAL-LEDGER                PIC S9(10)V99
                                         SIGN TRAILING SEPARATE.
