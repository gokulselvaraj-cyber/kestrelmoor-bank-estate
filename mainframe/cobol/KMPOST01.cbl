       IDENTIFICATION DIVISION.
       PROGRAM-ID.    KMPOST01.
       AUTHOR.        KESTRELMOOR LEDGER TEAM.
       DATE-WRITTEN.  2009-03-12.
      *================================================================*
      * KMPOST01 - POST THE DAY'S OUTBOUND PAYMENTS TO THE LEDGER.
      *   INPUT : PAYIN   KM.PAYMENTS.DAILY  (PAYREC, LRECL 90)
      *   I-O   : ACCTMST KM.LEDGER.ACCTMAST (ACCTREC, VSAM KSDS)
      *   OUTPUT: TXNOUT  KM.LEDGER.TXNHIST  (TXNREC, APPEND)
      *           REJOUT  KM.PAYMENTS.REJECTS
      *           CTLOUT  KM.LEDGER.CTLTOTS
      *   RULES : A PAYMENT IS REJECTED WHEN THE ACCOUNT IS NOT FOUND,
      *           IS CLOSED OR BLOCKED, OR WHEN POSTING WOULD TAKE THE
      *           BALANCE BELOW THE OVERDRAFT LIMIT BY MORE THAN THE
      *           UNARRANGED BUFFER (WS-UNARRANGED-BUFFER).
      * CHANGE LOG
      *   2009-03-12 RJH  FIRST VERSION
      *   2014-07-01 PKM  ADD UNARRANGED BUFFER
      *   2021-10-18 SDL  PAYMENT ID 36 BYTES (UUID FROM NEW PLATFORM)
      *   2025-02-03 AOK  CONTROL TOTALS TO CTLTOTS
      *================================================================*
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT PAY-IN    ASSIGN TO PAYIN
                  ORGANIZATION IS SEQUENTIAL
                  FILE STATUS IS WS-PAY-STATUS.
           SELECT ACCT-MAST ASSIGN TO ACCTMST
                  ORGANIZATION IS INDEXED
                  ACCESS MODE IS RANDOM
                  RECORD KEY IS ACCT-KEY
                  FILE STATUS IS WS-ACCT-STATUS.
           SELECT TXN-OUT   ASSIGN TO TXNOUT
                  ORGANIZATION IS SEQUENTIAL
                  FILE STATUS IS WS-TXN-STATUS.
           SELECT REJ-OUT   ASSIGN TO REJOUT
                  ORGANIZATION IS SEQUENTIAL
                  FILE STATUS IS WS-REJ-STATUS.
           SELECT CTL-OUT   ASSIGN TO CTLOUT
                  ORGANIZATION IS SEQUENTIAL
                  FILE STATUS IS WS-CTL-STATUS.
       DATA DIVISION.
       FILE SECTION.
       FD  PAY-IN
           RECORDING MODE IS F.
           COPY PAYREC.
       FD  ACCT-MAST.
           COPY ACCTREC.
       FD  TXN-OUT
           RECORDING MODE IS F.
           COPY TXNREC.
       FD  REJ-OUT
           RECORDING MODE IS F.
       01  REJ-RECORD.
           05  REJ-PAY-ID                PIC X(36).
           05  REJ-REASON                PIC X(04).
           05  REJ-AMOUNT                PIC 9(11)V99.
           05  FILLER                    PIC X(27).
       FD  CTL-OUT
           RECORDING MODE IS F.
           COPY CTLTOTS.
       WORKING-STORAGE SECTION.
       01  WS-PROGRAM-ID                 PIC X(08) VALUE 'KMPOST01'.
       01  WS-FILE-STATUSES.
           05  WS-PAY-STATUS             PIC X(02).
               88  PAY-OK                VALUE '00'.
               88  PAY-EOF               VALUE '10'.
           05  WS-ACCT-STATUS            PIC X(02).
               88  ACCT-FOUND            VALUE '00'.
               88  ACCT-NOT-FOUND        VALUE '23'.
           05  WS-TXN-STATUS             PIC X(02).
           05  WS-REJ-STATUS             PIC X(02).
           05  WS-CTL-STATUS             PIC X(02).
       01  WS-SWITCHES.
           05  WS-EOF-SW                 PIC X(01) VALUE 'N'.
               88  END-OF-PAYMENTS       VALUE 'Y'.
       01  WS-COUNTERS.
           05  WS-RECORDS-READ           PIC 9(09) VALUE ZERO.
           05  WS-RECORDS-POSTED         PIC 9(09) VALUE ZERO.
           05  WS-RECORDS-REJECTED       PIC 9(09) VALUE ZERO.
           05  WS-AMOUNT-POSTED          PIC S9(13)V99 VALUE ZERO.
           05  WS-TXN-SEQ                PIC 9(07) VALUE ZERO.
       01  WS-WORK.
           05  WS-BUSINESS-DATE          PIC X(08).
           05  WS-NEW-BAL                PIC S9(11)V99.
           05  WS-FLOOR                  PIC S9(11)V99.
           05  WS-REASON                 PIC X(04).
       01  WS-CONSTANTS.
           05  WS-UNARRANGED-BUFFER      PIC 9(03)V99 VALUE 50.00.
       01  WS-ABEND-FIELDS.
           05  WS-ABEND-CODE             PIC X(04).
           05  WS-ABEND-REASON           PIC X(60).
       LINKAGE SECTION.
       01  LK-PARM.
           05  LK-PARM-LEN               PIC S9(04) COMP.
           05  LK-PARM-DATE              PIC X(08).
       PROCEDURE DIVISION USING LK-PARM.
       0000-MAIN.
           PERFORM 1000-INITIALISE
           PERFORM 2000-PROCESS-PAYMENT UNTIL END-OF-PAYMENTS
           PERFORM 8000-WRITE-CONTROL-TOTALS
           PERFORM 9000-TERMINATE
           GOBACK.
      *----------------------------------------------------------------*
       1000-INITIALISE.
           IF LK-PARM-LEN NOT = 8
              MOVE 'P001' TO WS-ABEND-CODE
              MOVE 'PARM MUST BE THE BUSINESS DATE YYYYMMDD'
                TO WS-ABEND-REASON
              PERFORM 9999-ABEND
           END-IF
           MOVE LK-PARM-DATE TO WS-BUSINESS-DATE
           OPEN INPUT  PAY-IN
                I-O    ACCT-MAST
                EXTEND TXN-OUT
                OUTPUT REJ-OUT
                EXTEND CTL-OUT
           IF NOT PAY-OK
              MOVE 'F001' TO WS-ABEND-CODE
              MOVE 'CANNOT OPEN PAYIN' TO WS-ABEND-REASON
              PERFORM 9999-ABEND
           END-IF
           PERFORM 2100-READ-PAYMENT.
      *----------------------------------------------------------------*
       2000-PROCESS-PAYMENT.
           MOVE SPACES TO WS-REASON
           MOVE PAY-SORT TO ACCT-SORT
           MOVE PAY-ACCT TO ACCT-NUMBER
           READ ACCT-MAST
           EVALUATE TRUE
              WHEN ACCT-NOT-FOUND
                 MOVE 'R001' TO WS-REASON
              WHEN NOT ACCT-FOUND
                 MOVE 'F002' TO WS-ABEND-CODE
                 MOVE 'ACCTMAST READ FAILED' TO WS-ABEND-REASON
                 PERFORM 9999-ABEND
              WHEN ACCT-CLOSED
                 MOVE 'R002' TO WS-REASON
              WHEN ACCT-BLOCKED
                 MOVE 'R003' TO WS-REASON
              WHEN OTHER
                 PERFORM 2200-CHECK-FUNDS
           END-EVALUATE
           IF WS-REASON = SPACES
              PERFORM 3000-POST
           ELSE
              PERFORM 4000-REJECT
           END-IF
           PERFORM 2100-READ-PAYMENT.
      *----------------------------------------------------------------*
       2100-READ-PAYMENT.
           READ PAY-IN
              AT END
                 SET END-OF-PAYMENTS TO TRUE
              NOT AT END
                 ADD 1 TO WS-RECORDS-READ
           END-READ.
      *----------------------------------------------------------------*
       2200-CHECK-FUNDS.
           IF PAY-DEBIT
              COMPUTE WS-NEW-BAL = ACCT-LEDGER-BAL - PAY-AMOUNT
              COMPUTE WS-FLOOR = 0 - ACCT-OD-LIMIT
                                   - WS-UNARRANGED-BUFFER
              IF WS-NEW-BAL < WS-FLOOR
                 MOVE 'R004' TO WS-REASON
              END-IF
           ELSE
              COMPUTE WS-NEW-BAL = ACCT-LEDGER-BAL + PAY-AMOUNT
           END-IF.
      *----------------------------------------------------------------*
       3000-POST.
           MOVE WS-NEW-BAL       TO ACCT-LEDGER-BAL
           MOVE WS-BUSINESS-DATE TO ACCT-LAST-POST-DATE
           REWRITE ACCT-RECORD
           ADD 1 TO WS-TXN-SEQ
           INITIALIZE TXN-RECORD
           MOVE ACCT-KEY         TO TXN-ACCT-KEY
           MOVE WS-BUSINESS-DATE TO TXN-POST-DATE
           MOVE WS-TXN-SEQ       TO TXN-SEQ
           IF PAY-DEBIT
              SET TXN-PAYMENT-OUT TO TRUE
              COMPUTE TXN-AMOUNT = 0 - PAY-AMOUNT
           ELSE
              SET TXN-PAYMENT-IN TO TRUE
              MOVE PAY-AMOUNT TO TXN-AMOUNT
           END-IF
           MOVE PAY-REF          TO TXN-DESC
           MOVE '0000'           TO TXN-MCC
           MOVE WS-NEW-BAL       TO TXN-BAL-AFTER
           MOVE 'PAYMENTS'       TO TXN-SOURCE
           MOVE PAY-REF          TO TXN-REF
           MOVE PAY-ID           TO TXN-PAY-ID
           WRITE TXN-RECORD
           ADD 1 TO WS-RECORDS-POSTED
           ADD PAY-AMOUNT TO WS-AMOUNT-POSTED.
      *----------------------------------------------------------------*
       4000-REJECT.
           MOVE PAY-ID     TO REJ-PAY-ID
           MOVE WS-REASON  TO REJ-REASON
           MOVE PAY-AMOUNT TO REJ-AMOUNT
           WRITE REJ-RECORD
           ADD 1 TO WS-RECORDS-REJECTED.
      *----------------------------------------------------------------*
       8000-WRITE-CONTROL-TOTALS.
           MOVE WS-PROGRAM-ID       TO CTL-PROGRAM
           MOVE WS-BUSINESS-DATE    TO CTL-BUSINESS-DATE
           MOVE WS-RECORDS-READ     TO CTL-RECORDS-IN
           MOVE WS-RECORDS-POSTED   TO CTL-RECORDS-OK
           MOVE WS-RECORDS-REJECTED TO CTL-RECORDS-REJECTED
           MOVE WS-AMOUNT-POSTED    TO CTL-AMOUNT-TOTAL
           WRITE CTL-RECORD.
      *----------------------------------------------------------------*
       9000-TERMINATE.
           CLOSE PAY-IN ACCT-MAST TXN-OUT REJ-OUT CTL-OUT
           DISPLAY 'KMPOST01 READ     ' WS-RECORDS-READ
           DISPLAY 'KMPOST01 POSTED   ' WS-RECORDS-POSTED
           DISPLAY 'KMPOST01 REJECTED ' WS-RECORDS-REJECTED
           IF WS-RECORDS-REJECTED > 0
              MOVE 4 TO RETURN-CODE
           END-IF.
      *----------------------------------------------------------------*
           COPY ERRHAND.
