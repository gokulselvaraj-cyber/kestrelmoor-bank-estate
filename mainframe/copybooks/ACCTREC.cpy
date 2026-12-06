      *================================================================*
      * ACCTREC  - ACCOUNT MASTER RECORD (VSAM KSDS KM.LEDGER.ACCTMAST)
      *            KEY = ACCT-KEY (SORT CODE + ACCOUNT NUMBER), LRECL 80
      *================================================================*
       01  ACCT-RECORD.
           05  ACCT-KEY.
               10  ACCT-SORT             PIC X(06).
               10  ACCT-NUMBER           PIC X(08).
           05  ACCT-HOLDER-ID            PIC X(12).
           05  ACCT-PRODUCT              PIC X(03).
               88  ACCT-IS-SAVINGS       VALUES 'SAV' 'ISA' 'FIX' 'JNR'.
               88  ACCT-IS-CURRENT       VALUES 'CUR' 'CPL' 'STU' 'BUS'.
           05  ACCT-STATUS               PIC X(01).
               88  ACCT-ACTIVE           VALUE 'A'.
               88  ACCT-DORMANT          VALUE 'D'.
               88  ACCT-BLOCKED          VALUE 'B'.
               88  ACCT-CLOSED           VALUE 'C'.
           05  ACCT-LEDGER-BAL           PIC S9(11)V99 COMP-3.
           05  ACCT-OD-LIMIT             PIC S9(09)V99 COMP-3.
           05  ACCT-ACCRUED-INT          PIC S9(07)V9(05) COMP-3.
           05  ACCT-LAST-POST-DATE       PIC X(08).
           05  ACCT-OPEN-DATE            PIC X(08).
           05  FILLER                    PIC X(14).
