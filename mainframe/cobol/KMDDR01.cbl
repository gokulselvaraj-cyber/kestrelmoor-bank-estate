       IDENTIFICATION DIVISION.
       PROGRAM-ID.    KMDDR01.
       AUTHOR.        KESTRELMOOR LEDGER TEAM.
       DATE-WRITTEN.  2017-04-11.
      *================================================================*
      * KMDDR01 - RETURNED DIRECT DEBITS.
      *   FOR EACH RETURN IN KM.BACS.RETURNS, CREDITS THE AMOUNT BACK TO
      *   THE ACCOUNT. REASON 2 (PAYER DECEASED) ALSO BLOCKS THE ACCOUNT
      *   AND WRITES A REFERRAL FOR THE BEREAVEMENT TEAM. ANY RETURNED
      *   ITEM FEE IS TAKEN BY THE TARIFF RUN, NOT HERE.
      *================================================================*
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT DDR-IN    ASSIGN TO DDRIN
                  ORGANIZATION IS SEQUENTIAL
                  FILE STATUS IS WS-DDR-STATUS.
           SELECT ACCT-MAST ASSIGN TO ACCTMST
                  ORGANIZATION IS INDEXED
                  ACCESS MODE IS RANDOM
                  RECORD KEY IS ACCT-KEY
                  FILE STATUS IS WS-ACCT-STATUS.
           SELECT TXN-OUT   ASSIGN TO TXNOUT
                  ORGANIZATION IS SEQUENTIAL.
           SELECT REF-OUT   ASSIGN TO REFOUT
                  ORGANIZATION IS SEQUENTIAL.
       DATA DIVISION.
       FILE SECTION.
       FD  DDR-IN
           RECORDING MODE IS F.
           COPY DDRREC.
       FD  ACCT-MAST.
           COPY ACCTREC.
       FD  TXN-OUT
           RECORDING MODE IS F.
           COPY TXNREC.
       FD  REF-OUT
           RECORDING MODE IS F.
       01  REF-RECORD.
           05  REF-SORT                  PIC X(06).
           05  REF-ACCT                  PIC X(08).
           05  REF-HOLDER                PIC X(12).
           05  REF-REASON                PIC X(20).
           05  FILLER                    PIC X(34).
       WORKING-STORAGE SECTION.
       01  WS-DDR-STATUS                 PIC X(02).
           88  DDR-EOF                   VALUE '10'.
       01  WS-ACCT-STATUS                PIC X(02).
           88  ACCT-FOUND                VALUE '00'.
       01  WS-BUSINESS-DATE              PIC X(08).
       01  WS-TXN-SEQ                    PIC 9(07) VALUE 7000000.
       01  WS-COUNTERS.
           05  WS-READ                   PIC 9(09) VALUE ZERO.
           05  WS-CREDITED               PIC 9(09) VALUE ZERO.
           05  WS-NOT-FOUND              PIC 9(09) VALUE ZERO.
           05  WS-REFERRED               PIC 9(09) VALUE ZERO.
       LINKAGE SECTION.
       01  LK-PARM.
           05  LK-PARM-LEN               PIC S9(04) COMP.
           05  LK-PARM-DATE              PIC X(08).
       PROCEDURE DIVISION USING LK-PARM.
       0000-MAIN.
           MOVE LK-PARM-DATE TO WS-BUSINESS-DATE
           OPEN INPUT DDR-IN
                I-O ACCT-MAST
                EXTEND TXN-OUT
                OUTPUT REF-OUT
           PERFORM UNTIL DDR-EOF
              READ DDR-IN
                 AT END CONTINUE
                 NOT AT END
                    ADD 1 TO WS-READ
                    PERFORM 2000-ONE-RETURN
              END-READ
           END-PERFORM
           CLOSE DDR-IN ACCT-MAST TXN-OUT REF-OUT
           DISPLAY 'KMDDR01 READ      ' WS-READ
           DISPLAY 'KMDDR01 CREDITED  ' WS-CREDITED
           DISPLAY 'KMDDR01 NOT FOUND ' WS-NOT-FOUND
           DISPLAY 'KMDDR01 REFERRED  ' WS-REFERRED
           GOBACK.
      *----------------------------------------------------------------*
       2000-ONE-RETURN.
           MOVE DDR-SORT TO ACCT-SORT
           MOVE DDR-ACCT TO ACCT-NUMBER
           READ ACCT-MAST
           IF NOT ACCT-FOUND
              ADD 1 TO WS-NOT-FOUND
              EXIT PARAGRAPH
           END-IF
           ADD DDR-AMOUNT TO ACCT-LEDGER-BAL
           IF DDR-PAYER-DECEASED
              SET ACCT-BLOCKED TO TRUE
              MOVE ACCT-SORT      TO REF-SORT
              MOVE ACCT-NUMBER    TO REF-ACCT
              MOVE ACCT-HOLDER-ID TO REF-HOLDER
              MOVE 'BEREAVEMENT'  TO REF-REASON
              WRITE REF-RECORD
              ADD 1 TO WS-REFERRED
           END-IF
           MOVE WS-BUSINESS-DATE TO ACCT-LAST-POST-DATE
           REWRITE ACCT-RECORD
           ADD 1 TO WS-TXN-SEQ
           INITIALIZE TXN-RECORD
           MOVE ACCT-KEY         TO TXN-ACCT-KEY
           MOVE WS-BUSINESS-DATE TO TXN-POST-DATE
           MOVE WS-TXN-SEQ       TO TXN-SEQ
           SET TXN-PAYMENT-IN    TO TRUE
           STRING 'DD RETURNED ' DDR-ORIGINATOR
                  DELIMITED BY SIZE INTO TXN-DESC
           MOVE '0000'           TO TXN-MCC
           MOVE DDR-AMOUNT       TO TXN-AMOUNT
           MOVE ACCT-LEDGER-BAL  TO TXN-BAL-AFTER
           MOVE 'KMDDR01'        TO TXN-SOURCE
           MOVE DDR-REF          TO TXN-REF
           WRITE TXN-RECORD
           ADD 1 TO WS-CREDITED.
