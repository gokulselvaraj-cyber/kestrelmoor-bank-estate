      *================================================================*
      * FEEPARM  - MONTHLY FEE PARAMETERS (KM.LEDGER.FEEPARM), LRECL 80
      *            ONE RECORD PER PRODUCT. MAINTAINED BY PRICING.
      *================================================================*
       01  FEE-PARM-RECORD.
           05  FP-PRODUCT                PIC X(03).
           05  FP-MONTHLY-FEE            PIC 9(05)V99.
           05  FP-WAIVE-IF-BAL-OVER      PIC 9(09)V99.
           05  FP-EFFECTIVE              PIC X(08).
           05  FILLER                    PIC X(51).
