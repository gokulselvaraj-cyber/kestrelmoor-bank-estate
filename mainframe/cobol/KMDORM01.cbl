       IDENTIFICATION DIVISION.
       PROGRAM-ID.    KMDORM01.
       AUTHOR.        KESTRELMOOR LEDGER TEAM.
       DATE-WRITTEN.  2018-08-30.
      *================================================================*
      * KMDORM01 - MONTHLY DORMANCY MARKING.
      *   AN ACTIVE ACCOUNT WITH NO POSTING FOR 15 MONTHS OR MORE IS
      *   MARKED DORMANT (ACCT-STATUS 'D'). A DORMANT ACCOUNT STILL
      *   EARNS INTEREST BUT CANNOT MAKE PAYMENTS UNTIL THE CUSTOMER
      *   CONTACTS US. WRITES KM.LEDGER.STATUSFEED FOR ACCOUNTS-SERVICE.
      *================================================================*
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT ACCT-MAST ASSIGN TO ACCTMST
                  ORGANIZATION IS INDEXED
                  ACCESS MODE IS SEQUENTIAL
                  RECORD KEY IS ACCT-KEY
                  FILE STATUS IS WS-ACCT-STATUS.
           SELECT FEED-OUT  ASSIGN TO FEEDOUT
                  ORGANIZATION IS SEQUENTIAL.
       DATA DIVISION.
       FILE SECTION.
       FD  ACCT-MAST.
           COPY ACCTREC.
       FD  FEED-OUT
           RECORDING MODE IS F.
       01  FEED-RECORD.
           05  FEED-DATE                 PIC X(08).
           05  FEED-SORT                 PIC X(06).
           05  FEED-ACCT                 PIC X(08).
           05  FEED-STATUS               PIC X(01).
           05  FILLER                    PIC X(57).
       WORKING-STORAGE SECTION.
       01  WS-ACCT-STATUS                PIC X(02).
           88  ACCT-EOF                  VALUE '10'.
       01  WS-DORMANT-MONTHS             PIC 9(02) VALUE 15.
       01  WS-WORK.
           05  WS-RUN-DATE               PIC 9(08).
           05  WS-CUTOFF                 PIC 9(08).
           05  WS-CUT-YYYY               PIC 9(04).
           05  WS-CUT-MM                 PIC 9(02).
           05  WS-LAST-POST              PIC 9(08).
       01  WS-COUNTERS.
           05  WS-READ                   PIC 9(09) VALUE ZERO.
           05  WS-MARKED                 PIC 9(09) VALUE ZERO.
       LINKAGE SECTION.
       01  LK-PARM.
           05  LK-PARM-LEN               PIC S9(04) COMP.
           05  LK-PARM-DATE              PIC X(08).
       PROCEDURE DIVISION USING LK-PARM.
       0000-MAIN.
           MOVE LK-PARM-DATE TO WS-RUN-DATE
           PERFORM 1000-CUTOFF
           OPEN I-O ACCT-MAST
                OUTPUT FEED-OUT
           PERFORM UNTIL ACCT-EOF
              READ ACCT-MAST NEXT RECORD
                 AT END CONTINUE
                 NOT AT END
                    ADD 1 TO WS-READ
                    PERFORM 2000-CHECK
              END-READ
           END-PERFORM
           CLOSE ACCT-MAST FEED-OUT
           DISPLAY 'KMDORM01 READ   ' WS-READ
           DISPLAY 'KMDORM01 MARKED ' WS-MARKED
           GOBACK.
      *----------------------------------------------------------------*
      * CUTOFF = RUN DATE MINUS 15 MONTHS, SAME DAY OF MONTH.
       1000-CUTOFF.
           COMPUTE WS-CUT-YYYY = WS-RUN-DATE (1:4)
           COMPUTE WS-CUT-MM = WS-RUN-DATE (5:2) - 3
           SUBTRACT 1 FROM WS-CUT-YYYY
           IF WS-CUT-MM < 1
              ADD 12 TO WS-CUT-MM
              SUBTRACT 1 FROM WS-CUT-YYYY
           END-IF
           STRING WS-CUT-YYYY WS-CUT-MM WS-RUN-DATE (7:2)
                  DELIMITED BY SIZE INTO WS-CUTOFF.
      *----------------------------------------------------------------*
       2000-CHECK.
           IF NOT ACCT-ACTIVE
              EXIT PARAGRAPH
           END-IF
           MOVE ACCT-LAST-POST-DATE TO WS-LAST-POST
           IF WS-LAST-POST < WS-CUTOFF
              SET ACCT-DORMANT TO TRUE
              REWRITE ACCT-RECORD
              MOVE LK-PARM-DATE TO FEED-DATE
              MOVE ACCT-SORT    TO FEED-SORT
              MOVE ACCT-NUMBER  TO FEED-ACCT
              MOVE 'D'          TO FEED-STATUS
              WRITE FEED-RECORD
              ADD 1 TO WS-MARKED
           END-IF.
