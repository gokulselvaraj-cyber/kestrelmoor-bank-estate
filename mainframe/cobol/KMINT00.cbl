       IDENTIFICATION DIVISION.
       PROGRAM-ID.    KMINT00.
       AUTHOR.        KESTRELMOOR DP.
       DATE-WRITTEN.  1998-11-02.
      *================================================================*
      * KMINT00 - INTEREST ACCRUAL (ORIGINAL VERSION).
      *   DAILY INTEREST = BALANCE * RATE / 100 / LRT-DAY-BASIS
      *   (360 FOR ALL PRODUCTS IN THE OLD RATE TABLE).
      *   REPLACED BY KMINT01 IN MAY 2019.
      *================================================================*
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT OLD-RATES ASSIGN TO OLDRATES
                  ORGANIZATION IS SEQUENTIAL.
           SELECT ACCT-MAST ASSIGN TO ACCTMST
                  ORGANIZATION IS INDEXED
                  ACCESS MODE IS SEQUENTIAL
                  RECORD KEY IS ACCT-KEY.
       DATA DIVISION.
       FILE SECTION.
       FD  OLD-RATES.
           COPY LEGACYRT.
       FD  ACCT-MAST.
           COPY ACCTREC.
       WORKING-STORAGE SECTION.
       01  WS-EOF                        PIC X VALUE 'N'.
       01  WS-RATE                       PIC 9(02)V9(04).
       01  WS-BASIS                      PIC 9(03) VALUE 360.
       01  WS-DAILY                      PIC S9(07)V9(05).
       PROCEDURE DIVISION.
       0000-MAIN.
           OPEN INPUT OLD-RATES
           READ OLD-RATES
              AT END MOVE ZERO TO WS-RATE
              NOT AT END
                 MOVE LRT-RATE-PCT  TO WS-RATE
                 MOVE LRT-DAY-BASIS TO WS-BASIS
           END-READ
           CLOSE OLD-RATES
           OPEN I-O ACCT-MAST
           PERFORM UNTIL WS-EOF = 'Y'
              READ ACCT-MAST NEXT RECORD
                 AT END MOVE 'Y' TO WS-EOF
                 NOT AT END
                    IF ACCT-IS-SAVINGS AND ACCT-LEDGER-BAL > ZERO
                       COMPUTE WS-DAILY ROUNDED =
                          ACCT-LEDGER-BAL * WS-RATE / 100 / WS-BASIS
                       ADD WS-DAILY TO ACCT-ACCRUED-INT
                       REWRITE ACCT-RECORD
                    END-IF
              END-READ
           END-PERFORM
           CLOSE ACCT-MAST
           GOBACK.
