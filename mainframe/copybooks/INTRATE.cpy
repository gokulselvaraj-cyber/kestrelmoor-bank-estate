      *================================================================*
      * INTRATE  - GROSS INTEREST RATES BY PRODUCT (KM.LEDGER.INTRATE)
      *            LOADED INTO A TABLE AT START OF KMINT01
      *================================================================*
       01  RATE-RECORD.
           05  RATE-PRODUCT              PIC X(03).
           05  RATE-EFFECTIVE            PIC X(08).
           05  RATE-GROSS-PCT            PIC 9(02)V9(03).
           05  RATE-TIER-FLOOR           PIC 9(09)V99.
           05  FILLER                    PIC X(53).
