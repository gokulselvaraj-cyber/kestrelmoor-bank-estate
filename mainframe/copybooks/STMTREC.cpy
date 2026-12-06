      *================================================================*
      * STMTREC  - STATEMENT EXTRACT RECORD (KM.STMT.EXTRACT), LRECL 80
      *            H = ACCOUNT HEADER, T = TRANSACTION, C = CLOSING
      *            READ BY BATCH/STATEMENTS (LEDGER_EXTRACT.PY)
      *================================================================*
       01  STMT-RECORD                   PIC X(80).
       01  STMT-HEADER REDEFINES STMT-RECORD.
           05  STMH-TYPE                 PIC X(01).
           05  STMH-SORT                 PIC X(06).
           05  STMH-ACCT                 PIC X(08).
           05  STMH-HOLDER-ID            PIC X(12).
           05  STMH-PERIOD-START         PIC X(08).
           05  STMH-PERIOD-END           PIC X(08).
           05  STMH-OPEN-SIGN            PIC X(01).
           05  STMH-OPEN-BAL             PIC 9(11)V99.
           05  FILLER                    PIC X(23).
       01  STMT-TXN REDEFINES STMT-RECORD.
           05  STMT-TYPE                 PIC X(01).
           05  STMT-DATE                 PIC X(08).
           05  STMT-DESC                 PIC X(30).
           05  STMT-MCC                  PIC X(04).
           05  STMT-SIGN                 PIC X(01).
           05  STMT-AMOUNT               PIC 9(11)V99.
           05  STMT-BAL-SIGN             PIC X(01).
           05  STMT-BAL                  PIC 9(11)V99.
           05  FILLER                    PIC X(09).
       01  STMT-CLOSE REDEFINES STMT-RECORD.
           05  STMC-TYPE                 PIC X(01).
           05  STMC-SIGN                 PIC X(01).
           05  STMC-BAL                  PIC 9(11)V99.
           05  STMC-INTEREST             PIC 9(09)V99.
           05  FILLER                    PIC X(54).
