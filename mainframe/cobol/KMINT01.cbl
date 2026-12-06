       IDENTIFICATION DIVISION.
       PROGRAM-ID.    KMINT01.
       AUTHOR.        KESTRELMOOR LEDGER TEAM.
       DATE-WRITTEN.  2019-05-20.
      *================================================================*
      * KMINT01 - DAILY INTEREST ACCRUAL FOR SAVINGS ACCOUNTS.
      *   DAILY INTEREST = LEDGER BALANCE * GROSS RATE / 100 / 365
      *   (ACTUAL/365 FIXED, ALSO IN LEAP YEARS). ACCRUED INTEREST IS
      *   KEPT TO 5 DECIMAL PLACES AND PAID (CAPITALISED) ON THE LAST
      *   BUSINESS NIGHT OF THE MONTH, ROUNDED HALF UP TO THE PENNY.
      *   NO INTEREST ON A ZERO OR NEGATIVE BALANCE.
      *   INPUT : RATES   KM.LEDGER.INTRATE  (INTRATE)
      *   I-O   : ACCTMST KM.LEDGER.ACCTMAST (ACCTREC, SEQUENTIAL)
      *   OUTPUT: TXNOUT  KM.LEDGER.TXNHIST  (INTEREST PAID ROWS)
      *   PARM  : BUSINESS DATE YYYYMMDD
      * CHANGE LOG
      *   2019-05-20 PKM  REPLACES KMINT00 (WHICH USED 360 DAYS)
      *   2023-04-01 SDL  TIERED RATES FOR CPL
      *================================================================*
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT RATE-FILE ASSIGN TO RATES
                  ORGANIZATION IS SEQUENTIAL
                  FILE STATUS IS WS-RATE-STATUS.
           SELECT ACCT-MAST ASSIGN TO ACCTMST
                  ORGANIZATION IS INDEXED
                  ACCESS MODE IS SEQUENTIAL
                  RECORD KEY IS ACCT-KEY
                  FILE STATUS IS WS-ACCT-STATUS.
           SELECT TXN-OUT   ASSIGN TO TXNOUT
                  ORGANIZATION IS SEQUENTIAL
                  FILE STATUS IS WS-TXN-STATUS.
       DATA DIVISION.
       FILE SECTION.
       FD  RATE-FILE
           RECORDING MODE IS F.
           COPY INTRATE.
       FD  ACCT-MAST.
           COPY ACCTREC.
       FD  TXN-OUT
           RECORDING MODE IS F.
           COPY TXNREC.
       WORKING-STORAGE SECTION.
       01  WS-PROGRAM-ID                 PIC X(08) VALUE 'KMINT01 '.
       01  WS-RATE-STATUS                PIC X(02).
           88  RATE-OK                   VALUE '00'.
           88  RATE-EOF                  VALUE '10'.
       01  WS-ACCT-STATUS                PIC X(02).
           88  ACCT-OK                   VALUE '00'.
           88  ACCT-EOF                  VALUE '10'.
       01  WS-TXN-STATUS                 PIC X(02).
       01  WS-DAYS-IN-YEAR               PIC 9(03) VALUE 365.
       01  WS-RATE-TABLE.
           05  WS-RATE-COUNT             PIC 9(03) VALUE ZERO.
           05  WS-RATE-ENTRY OCCURS 50 TIMES INDEXED BY RX.
               10  WS-RT-PRODUCT         PIC X(03).
               10  WS-RT-FLOOR           PIC 9(09)V99.
               10  WS-RT-PCT             PIC 9(02)V9(03).
       01  WS-WORK.
           05  WS-BUSINESS-DATE          PIC X(08).
           05  WS-MONTH-END              PIC X(01).
               88  IS-MONTH-END          VALUE 'Y'.
           05  WS-DATE-INT               PIC 9(08).
           05  WS-GAP                    PIC 9(01).
           05  WS-NEXT-DATE              PIC 9(08).
           05  WS-BDATE-NUM              PIC 9(08).
           05  WS-PCT                    PIC 9(02)V9(03).
           05  WS-DAILY                  PIC S9(07)V9(05).
           05  WS-PAY                    PIC S9(09)V99.
       01  WS-COUNTERS.
           05  WS-RECORDS-READ           PIC 9(09) VALUE ZERO.
           05  WS-ACCRUED                PIC 9(09) VALUE ZERO.
           05  WS-PAID                   PIC 9(09) VALUE ZERO.
           05  WS-TXN-SEQ                PIC 9(07) VALUE 5000000.
       01  WS-ABEND-FIELDS.
           05  WS-ABEND-CODE             PIC X(04).
           05  WS-ABEND-REASON           PIC X(60).
       LINKAGE SECTION.
       01  LK-PARM.
           05  LK-PARM-LEN               PIC S9(04) COMP.
           05  LK-PARM-DATE              PIC X(08).
       PROCEDURE DIVISION USING LK-PARM.
       0000-MAIN.
           MOVE LK-PARM-DATE      TO WS-BUSINESS-DATE
           PERFORM 0500-SET-MONTH-END
           PERFORM 1000-LOAD-RATES
           OPEN I-O ACCT-MAST
                EXTEND TXN-OUT
           PERFORM 2000-NEXT-ACCOUNT
           PERFORM UNTIL ACCT-EOF
              IF ACCT-IS-SAVINGS AND ACCT-ACTIVE
                 PERFORM 3000-ACCRUE
              END-IF
              PERFORM 2000-NEXT-ACCOUNT
           END-PERFORM
           CLOSE ACCT-MAST TXN-OUT
           DISPLAY 'KMINT01 ACCOUNTS READ ' WS-RECORDS-READ
           DISPLAY 'KMINT01 ACCRUED       ' WS-ACCRUED
           DISPLAY 'KMINT01 INTEREST PAID ' WS-PAID
           GOBACK.
      *----------------------------------------------------------------*
      * THE RUN PAYS INTEREST WHEN THE NEXT BUSINESS DAY IS IN A NEW
      * MONTH. INTEGER-OF-DATE DAY 1 (1601-01-01) WAS A MONDAY, SO
      * MOD 7 = 5 IS A FRIDAY AND THE NEXT BUSINESS DAY IS 3 DAYS ON.
       0500-SET-MONTH-END.
           MOVE WS-BUSINESS-DATE TO WS-BDATE-NUM
           COMPUTE WS-DATE-INT = FUNCTION INTEGER-OF-DATE (WS-BDATE-NUM)
           IF FUNCTION MOD (WS-DATE-INT, 7) = 5
              MOVE 3 TO WS-GAP
           ELSE
              MOVE 1 TO WS-GAP
           END-IF
           COMPUTE WS-NEXT-DATE =
              FUNCTION DATE-OF-INTEGER (WS-DATE-INT + WS-GAP)
           IF WS-NEXT-DATE (5:2) NOT = WS-BUSINESS-DATE (5:2)
              MOVE 'Y' TO WS-MONTH-END
           ELSE
              MOVE 'N' TO WS-MONTH-END
           END-IF.
      *----------------------------------------------------------------*
       1000-LOAD-RATES.
           OPEN INPUT RATE-FILE
           PERFORM UNTIL RATE-EOF
              READ RATE-FILE
                 AT END CONTINUE
                 NOT AT END
                    IF RATE-EFFECTIVE <= WS-BUSINESS-DATE
                       ADD 1 TO WS-RATE-COUNT
                       IF WS-RATE-COUNT > 50
                          MOVE 'T001' TO WS-ABEND-CODE
                          MOVE 'MORE THAN 50 RATE ROWS'
                            TO WS-ABEND-REASON
                          PERFORM 9999-ABEND
                       END-IF
                       SET RX TO WS-RATE-COUNT
                       MOVE RATE-PRODUCT    TO WS-RT-PRODUCT (RX)
                       MOVE RATE-TIER-FLOOR TO WS-RT-FLOOR (RX)
                       MOVE RATE-GROSS-PCT  TO WS-RT-PCT (RX)
                    END-IF
              END-READ
           END-PERFORM
           CLOSE RATE-FILE.
      *----------------------------------------------------------------*
       2000-NEXT-ACCOUNT.
           READ ACCT-MAST NEXT RECORD
              AT END CONTINUE
              NOT AT END ADD 1 TO WS-RECORDS-READ
           END-READ.
      *----------------------------------------------------------------*
       3000-ACCRUE.
           PERFORM 3100-FIND-RATE
           IF ACCT-LEDGER-BAL > ZERO AND WS-PCT > ZERO
              COMPUTE WS-DAILY ROUNDED =
                 ACCT-LEDGER-BAL * WS-PCT / 100 / WS-DAYS-IN-YEAR
              ADD WS-DAILY TO ACCT-ACCRUED-INT
              ADD 1 TO WS-ACCRUED
           END-IF
           IF IS-MONTH-END AND ACCT-ACCRUED-INT > ZERO
              PERFORM 3200-PAY-INTEREST
           END-IF
           REWRITE ACCT-RECORD.
      *----------------------------------------------------------------*
      * HIGHEST TIER WHOSE FLOOR THE BALANCE REACHES WINS.
       3100-FIND-RATE.
           MOVE ZERO TO WS-PCT
           PERFORM VARYING RX FROM 1 BY 1 UNTIL RX > WS-RATE-COUNT
              IF WS-RT-PRODUCT (RX) = ACCT-PRODUCT
                 AND ACCT-LEDGER-BAL >= WS-RT-FLOOR (RX)
                 MOVE WS-RT-PCT (RX) TO WS-PCT
              END-IF
           END-PERFORM.
      *----------------------------------------------------------------*
       3200-PAY-INTEREST.
           COMPUTE WS-PAY ROUNDED = ACCT-ACCRUED-INT
           ADD WS-PAY TO ACCT-LEDGER-BAL
           MOVE ZERO TO ACCT-ACCRUED-INT
           ADD 1 TO WS-TXN-SEQ
           INITIALIZE TXN-RECORD
           MOVE ACCT-KEY          TO TXN-ACCT-KEY
           MOVE WS-BUSINESS-DATE  TO TXN-POST-DATE
           MOVE WS-TXN-SEQ        TO TXN-SEQ
           SET TXN-INTEREST       TO TRUE
           MOVE 'INTEREST PAID'   TO TXN-DESC
           MOVE '0000'            TO TXN-MCC
           MOVE WS-PAY            TO TXN-AMOUNT
           MOVE ACCT-LEDGER-BAL   TO TXN-BAL-AFTER
           MOVE 'KMINT01'         TO TXN-SOURCE
           WRITE TXN-RECORD
           ADD 1 TO WS-PAID.
      *----------------------------------------------------------------*
           COPY ERRHAND.
