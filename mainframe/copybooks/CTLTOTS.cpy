      *================================================================*
      * CTLTOTS  - CONTROL TOTALS WRITTEN TO KM.LEDGER.CTLTOTS
      *            ONE RECORD PER PROGRAM PER BUSINESS DATE
      *================================================================*
       01  CTL-RECORD.
           05  CTL-PROGRAM               PIC X(08).
           05  CTL-BUSINESS-DATE         PIC X(08).
           05  CTL-RECORDS-IN            PIC 9(09).
           05  CTL-RECORDS-OK            PIC 9(09).
           05  CTL-RECORDS-REJECTED      PIC 9(09).
           05  CTL-AMOUNT-TOTAL          PIC S9(13)V99.
           05  FILLER                    PIC X(22).
