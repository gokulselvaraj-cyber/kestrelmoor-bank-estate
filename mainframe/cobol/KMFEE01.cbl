       IDENTIFICATION DIVISION.
       PROGRAM-ID.    KMFEE01.
       AUTHOR.        KESTRELMOOR LEDGER TEAM.
       DATE-WRITTEN.  2020-01-15.
      *================================================================*
      * KMFEE01 - MONTHLY ACCOUNT FEES.
      *   CHARGES THE MONTHLY FEE FROM FEEPARM TO EVERY ACTIVE ACCOUNT
      *   OF A PRODUCT THAT HAS ONE, ON THE FIRST BUSINESS DAY OF THE
      *   MONTH. THE FEE IS WAIVED WHEN THE LEDGER BALANCE IS OVER
      *   FP-WAIVE-IF-BAL-OVER (ZERO MEANS NEVER WAIVED).
      *   FEES ARE NEVER CHARGED TO DORMANT OR BLOCKED ACCOUNTS.
      *================================================================*
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT FEE-PARMS ASSIGN TO FEEPARM
                  ORGANIZATION IS SEQUENTIAL
                  FILE STATUS IS WS-PARM-STATUS.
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
       FD  FEE-PARMS
           RECORDING MODE IS F.
           COPY FEEPARM.
       FD  ACCT-MAST.
           COPY ACCTREC.
       FD  TXN-OUT
           RECORDING MODE IS F.
           COPY TXNREC.
       WORKING-STORAGE SECTION.
       01  WS-PROGRAM-ID                 PIC X(08) VALUE 'KMFEE01 '.
       01  WS-PARM-STATUS                PIC X(02).
           88  PARM-EOF                  VALUE '10'.
       01  WS-ACCT-STATUS                PIC X(02).
           88  ACCT-EOF                  VALUE '10'.
       01  WS-TXN-STATUS                 PIC X(02).
       01  WS-FEE-TABLE.
           05  WS-FEE-COUNT              PIC 9(02) VALUE ZERO.
           05  WS-FEE-ENTRY OCCURS 20 TIMES INDEXED BY FX.
               10  WS-FT-PRODUCT         PIC X(03).
               10  WS-FT-FEE             PIC 9(05)V99.
               10  WS-FT-WAIVE-OVER      PIC 9(09)V99.
       01  WS-WORK.
           05  WS-BUSINESS-DATE          PIC X(08).
           05  WS-FEE                    PIC 9(05)V99.
           05  WS-WAIVE-OVER             PIC 9(09)V99.
           05  WS-FOUND                  PIC X(01).
       01  WS-COUNTERS.
           05  WS-RECORDS-READ           PIC 9(09) VALUE ZERO.
           05  WS-CHARGED                PIC 9(09) VALUE ZERO.
           05  WS-WAIVED                 PIC 9(09) VALUE ZERO.
           05  WS-FEE-TOTAL              PIC 9(11)V99 VALUE ZERO.
           05  WS-TXN-SEQ                PIC 9(07) VALUE 6000000.
       01  WS-ABEND-FIELDS.
           05  WS-ABEND-CODE             PIC X(04).
           05  WS-ABEND-REASON           PIC X(60).
       LINKAGE SECTION.
       01  LK-PARM.
           05  LK-PARM-LEN               PIC S9(04) COMP.
           05  LK-PARM-DATE              PIC X(08).
       PROCEDURE DIVISION USING LK-PARM.
       0000-MAIN.
           MOVE LK-PARM-DATE TO WS-BUSINESS-DATE
           PERFORM 1000-LOAD-FEES
           OPEN I-O ACCT-MAST
                EXTEND TXN-OUT
           PERFORM 2000-NEXT-ACCOUNT
           PERFORM UNTIL ACCT-EOF
              IF ACCT-ACTIVE
                 PERFORM 3000-CHARGE
              END-IF
              PERFORM 2000-NEXT-ACCOUNT
           END-PERFORM
           CLOSE ACCT-MAST TXN-OUT
           DISPLAY 'KMFEE01 ACCOUNTS ' WS-RECORDS-READ
           DISPLAY 'KMFEE01 CHARGED  ' WS-CHARGED
           DISPLAY 'KMFEE01 WAIVED   ' WS-WAIVED
           DISPLAY 'KMFEE01 TOTAL    ' WS-FEE-TOTAL
           GOBACK.
      *----------------------------------------------------------------*
       1000-LOAD-FEES.
           OPEN INPUT FEE-PARMS
           PERFORM UNTIL PARM-EOF
              READ FEE-PARMS
                 AT END CONTINUE
                 NOT AT END
                    IF FP-EFFECTIVE <= WS-BUSINESS-DATE
                       ADD 1 TO WS-FEE-COUNT
                       SET FX TO WS-FEE-COUNT
                       MOVE FP-PRODUCT TO WS-FT-PRODUCT (FX)
                       MOVE FP-MONTHLY-FEE TO WS-FT-FEE (FX)
                       MOVE FP-WAIVE-IF-BAL-OVER
                         TO WS-FT-WAIVE-OVER (FX)
                    END-IF
              END-READ
           END-PERFORM
           CLOSE FEE-PARMS.
      *----------------------------------------------------------------*
       2000-NEXT-ACCOUNT.
           READ ACCT-MAST NEXT RECORD
              AT END CONTINUE
              NOT AT END ADD 1 TO WS-RECORDS-READ
           END-READ.
      *----------------------------------------------------------------*
       3000-CHARGE.
           MOVE 'N' TO WS-FOUND
           PERFORM VARYING FX FROM 1 BY 1 UNTIL FX > WS-FEE-COUNT
              IF WS-FT-PRODUCT (FX) = ACCT-PRODUCT
                 MOVE 'Y' TO WS-FOUND
                 MOVE WS-FT-FEE (FX) TO WS-FEE
                 MOVE WS-FT-WAIVE-OVER (FX) TO WS-WAIVE-OVER
              END-IF
           END-PERFORM
           IF WS-FOUND = 'N' OR WS-FEE = ZERO
              EXIT PARAGRAPH
           END-IF
           IF WS-WAIVE-OVER > ZERO
              AND ACCT-LEDGER-BAL > WS-WAIVE-OVER
              ADD 1 TO WS-WAIVED
              EXIT PARAGRAPH
           END-IF
           SUBTRACT WS-FEE FROM ACCT-LEDGER-BAL
           MOVE WS-BUSINESS-DATE TO ACCT-LAST-POST-DATE
           REWRITE ACCT-RECORD
           ADD 1 TO WS-TXN-SEQ
           INITIALIZE TXN-RECORD
           MOVE ACCT-KEY          TO TXN-ACCT-KEY
           MOVE WS-BUSINESS-DATE  TO TXN-POST-DATE
           MOVE WS-TXN-SEQ        TO TXN-SEQ
           SET TXN-FEE            TO TRUE
           MOVE 'MONTHLY ACCOUNT FEE' TO TXN-DESC
           MOVE '0000'            TO TXN-MCC
           COMPUTE TXN-AMOUNT = 0 - WS-FEE
           MOVE ACCT-LEDGER-BAL   TO TXN-BAL-AFTER
           MOVE 'KMFEE01'         TO TXN-SOURCE
           WRITE TXN-RECORD
           ADD 1 TO WS-CHARGED
           ADD WS-FEE TO WS-FEE-TOTAL.
      *----------------------------------------------------------------*
           COPY ERRHAND.
