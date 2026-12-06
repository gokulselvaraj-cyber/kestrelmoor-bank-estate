       IDENTIFICATION DIVISION.
       PROGRAM-ID.    KMSTMT01.
       AUTHOR.        KESTRELMOOR LEDGER TEAM.
       DATE-WRITTEN.  2016-01-08.
      *================================================================*
      * KMSTMT01 - MONTHLY STATEMENT EXTRACT.
      *   FOR EVERY OPEN ACCOUNT, WRITES ONE H RECORD, ONE T RECORD PER
      *   POSTED TRANSACTION IN THE PERIOD AND ONE C RECORD, LAYOUT
      *   STMTREC. TXNHIST MUST BE SORTED BY ACCOUNT KEY, POST DATE,
      *   SEQUENCE (SORT STEP IN KMSTMTJ1).
      *   INPUT : ACCTMST KM.LEDGER.ACCTMAST
      *           TXNIN   KM.LEDGER.TXNHIST.SORTED
      *   OUTPUT: STMTOUT KM.STMT.EXTRACT
      *   PARM  : PERIOD START YYYYMMDD + PERIOD END YYYYMMDD
      *================================================================*
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT ACCT-MAST ASSIGN TO ACCTMST
                  ORGANIZATION IS INDEXED
                  ACCESS MODE IS SEQUENTIAL
                  RECORD KEY IS ACCT-KEY
                  FILE STATUS IS WS-ACCT-STATUS.
           SELECT TXN-IN    ASSIGN TO TXNIN
                  ORGANIZATION IS SEQUENTIAL
                  FILE STATUS IS WS-TXN-STATUS.
           SELECT STMT-OUT  ASSIGN TO STMTOUT
                  ORGANIZATION IS SEQUENTIAL
                  FILE STATUS IS WS-STMT-STATUS.
       DATA DIVISION.
       FILE SECTION.
       FD  ACCT-MAST.
           COPY ACCTREC.
       FD  TXN-IN
           RECORDING MODE IS F.
           COPY TXNREC.
       FD  STMT-OUT
           RECORDING MODE IS F.
           COPY STMTREC.
       WORKING-STORAGE SECTION.
       01  WS-PROGRAM-ID                 PIC X(08) VALUE 'KMSTMT01'.
       01  WS-ACCT-STATUS                PIC X(02).
           88  ACCT-EOF                  VALUE '10'.
       01  WS-TXN-STATUS                 PIC X(02).
           88  TXN-EOF                   VALUE '10'.
       01  WS-STMT-STATUS                PIC X(02).
       01  WS-PERIOD.
           05  WS-PERIOD-START           PIC X(08).
           05  WS-PERIOD-END             PIC X(08).
       01  WS-WORK.
           05  WS-OPENING                PIC S9(11)V99.
           05  WS-MOVEMENTS              PIC S9(11)V99.
           05  WS-INTEREST               PIC S9(09)V99.
           05  WS-ABS                    PIC 9(11)V99.
       01  WS-COUNTERS.
           05  WS-RECORDS-READ           PIC 9(09) VALUE ZERO.
           05  WS-ACCOUNTS-WRITTEN       PIC 9(09) VALUE ZERO.
           05  WS-TXNS-WRITTEN           PIC 9(09) VALUE ZERO.
       01  WS-ABEND-FIELDS.
           05  WS-ABEND-CODE             PIC X(04).
           05  WS-ABEND-REASON           PIC X(60).
       LINKAGE SECTION.
       01  LK-PARM.
           05  LK-PARM-LEN               PIC S9(04) COMP.
           05  LK-PERIOD-START           PIC X(08).
           05  LK-PERIOD-END             PIC X(08).
       PROCEDURE DIVISION USING LK-PARM.
       0000-MAIN.
           MOVE LK-PERIOD-START TO WS-PERIOD-START
           MOVE LK-PERIOD-END   TO WS-PERIOD-END
           OPEN INPUT ACCT-MAST TXN-IN
                OUTPUT STMT-OUT
           PERFORM 2100-READ-TXN
           PERFORM 2000-READ-ACCOUNT
           PERFORM UNTIL ACCT-EOF
              IF NOT ACCT-CLOSED
                 PERFORM 3000-ONE-ACCOUNT
              END-IF
              PERFORM 2000-READ-ACCOUNT
           END-PERFORM
           CLOSE ACCT-MAST TXN-IN STMT-OUT
           DISPLAY 'KMSTMT01 ACCOUNTS ' WS-ACCOUNTS-WRITTEN
           DISPLAY 'KMSTMT01 TXNS     ' WS-TXNS-WRITTEN
           GOBACK.
      *----------------------------------------------------------------*
       2000-READ-ACCOUNT.
           READ ACCT-MAST NEXT RECORD
              AT END CONTINUE
              NOT AT END ADD 1 TO WS-RECORDS-READ
           END-READ.
      *----------------------------------------------------------------*
       2100-READ-TXN.
           READ TXN-IN
              AT END MOVE HIGH-VALUES TO TXN-ACCT-KEY
           END-READ.
      *----------------------------------------------------------------*
      * THE OPENING BALANCE IS THE CURRENT LEDGER BALANCE LESS THE
      * PERIOD'S MOVEMENTS, SO THE EXTRACT MUST RUN BEFORE THE NEXT
      * DAY'S POSTING (KMSTMTJ1 WAITS FOR KMEOD-OK).
       3000-ONE-ACCOUNT.
           MOVE ZERO TO WS-MOVEMENTS WS-INTEREST
           PERFORM UNTIL TXN-ACCT-KEY >= ACCT-KEY
              PERFORM 2100-READ-TXN
           END-PERFORM
           PERFORM 3100-SUM-MOVEMENTS
           COMPUTE WS-OPENING = ACCT-LEDGER-BAL - WS-MOVEMENTS
           PERFORM 4000-WRITE-HEADER
           PERFORM 3000-RESTART-TXNS
           PERFORM 4100-WRITE-TXN
              UNTIL TXN-ACCT-KEY NOT = ACCT-KEY
           PERFORM 4200-WRITE-CLOSING
           ADD 1 TO WS-ACCOUNTS-WRITTEN.
      *----------------------------------------------------------------*
       3000-RESTART-TXNS.
           CLOSE TXN-IN
           OPEN INPUT TXN-IN
           PERFORM 2100-READ-TXN
           PERFORM UNTIL TXN-ACCT-KEY >= ACCT-KEY
              PERFORM 2100-READ-TXN
           END-PERFORM.
      *----------------------------------------------------------------*
       3100-SUM-MOVEMENTS.
           PERFORM UNTIL TXN-ACCT-KEY NOT = ACCT-KEY
              IF TXN-POST-DATE >= WS-PERIOD-START
                 AND TXN-POST-DATE <= WS-PERIOD-END
                 ADD TXN-AMOUNT TO WS-MOVEMENTS
                 IF TXN-INTEREST
                    ADD TXN-AMOUNT TO WS-INTEREST
                 END-IF
              END-IF
              PERFORM 2100-READ-TXN
           END-PERFORM.
      *----------------------------------------------------------------*
       4000-WRITE-HEADER.
           MOVE SPACES           TO STMT-RECORD
           MOVE 'H'              TO STMH-TYPE
           MOVE ACCT-SORT        TO STMH-SORT
           MOVE ACCT-NUMBER      TO STMH-ACCT
           MOVE ACCT-HOLDER-ID   TO STMH-HOLDER-ID
           MOVE WS-PERIOD-START  TO STMH-PERIOD-START
           MOVE WS-PERIOD-END    TO STMH-PERIOD-END
           IF WS-OPENING < ZERO
              MOVE '-' TO STMH-OPEN-SIGN
           ELSE
              MOVE '+' TO STMH-OPEN-SIGN
           END-IF
           COMPUTE WS-ABS = FUNCTION ABS (WS-OPENING)
           MOVE WS-ABS           TO STMH-OPEN-BAL
           WRITE STMT-RECORD.
      *----------------------------------------------------------------*
       4100-WRITE-TXN.
           IF TXN-POST-DATE >= WS-PERIOD-START
              AND TXN-POST-DATE <= WS-PERIOD-END
              MOVE SPACES        TO STMT-RECORD
              MOVE 'T'           TO STMT-TYPE
              MOVE TXN-POST-DATE TO STMT-DATE
              MOVE TXN-DESC      TO STMT-DESC
              MOVE TXN-MCC       TO STMT-MCC
              IF TXN-AMOUNT < ZERO
                 MOVE '-' TO STMT-SIGN
              ELSE
                 MOVE '+' TO STMT-SIGN
              END-IF
              COMPUTE WS-ABS = FUNCTION ABS (TXN-AMOUNT)
              MOVE WS-ABS        TO STMT-AMOUNT
              IF TXN-BAL-AFTER < ZERO
                 MOVE '-' TO STMT-BAL-SIGN
              ELSE
                 MOVE '+' TO STMT-BAL-SIGN
              END-IF
              COMPUTE WS-ABS = FUNCTION ABS (TXN-BAL-AFTER)
              MOVE WS-ABS        TO STMT-BAL
              WRITE STMT-RECORD
              ADD 1 TO WS-TXNS-WRITTEN
           END-IF
           PERFORM 2100-READ-TXN.
      *----------------------------------------------------------------*
       4200-WRITE-CLOSING.
           MOVE SPACES           TO STMT-RECORD
           MOVE 'C'              TO STMC-TYPE
           IF ACCT-LEDGER-BAL < ZERO
              MOVE '-' TO STMC-SIGN
           ELSE
              MOVE '+' TO STMC-SIGN
           END-IF
           COMPUTE WS-ABS = FUNCTION ABS (ACCT-LEDGER-BAL)
           MOVE WS-ABS           TO STMC-BAL
           MOVE WS-INTEREST      TO STMC-INTEREST
           WRITE STMT-RECORD.
      *----------------------------------------------------------------*
           COPY ERRHAND.
