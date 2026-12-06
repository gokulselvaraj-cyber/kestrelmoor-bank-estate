       IDENTIFICATION DIVISION.
       PROGRAM-ID.    KMBAL00.
       AUTHOR.        KESTRELMOOR LEDGER TEAM.
       DATE-WRITTEN.  2012-09-04.
      *================================================================*
      * KMBAL00 - BALANCE ENQUIRY. TRANSACTION KMBI.
      *   CALLED WITH COMMAREA BALCOMM (ACCOUNTS-SERVICE VIA CTG), OR
      *   FROM A 3270 TERMINAL WITH MAP KMBALM (BRANCH STAFF).
      *   RC 00 OK, 04 NOT FOUND, 08 CLOSED, 12 FILE ERROR.
      *================================================================*
       ENVIRONMENT DIVISION.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  WS-RESP                       PIC S9(08) COMP.
       01  WS-KEY.
           05  WS-KEY-SORT               PIC X(06).
           05  WS-KEY-ACCT               PIC X(08).
           COPY ACCTREC.
           COPY KMBALM.
       01  WS-EDIT-BAL                   PIC -(10)9.99.
       LINKAGE SECTION.
       01  DFHCOMMAREA.
           COPY BALCOMM.
       PROCEDURE DIVISION.
       0000-MAIN.
           IF EIBCALEN = 0
              PERFORM 2000-TERMINAL
           ELSE
              PERFORM 1000-COMMAREA
           END-IF
           EXEC CICS RETURN END-EXEC.
      *----------------------------------------------------------------*
       1000-COMMAREA.
           MOVE BAL-SORT TO WS-KEY-SORT
           MOVE BAL-ACCT TO WS-KEY-ACCT
           PERFORM 3000-READ-ACCOUNT
           EVALUATE TRUE
              WHEN WS-RESP = DFHRESP(NOTFND)
                 SET BAL-NOT-FOUND TO TRUE
                 MOVE ZERO TO BAL-LEDGER
              WHEN WS-RESP NOT = DFHRESP(NORMAL)
                 SET BAL-ERROR TO TRUE
                 MOVE ZERO TO BAL-LEDGER
              WHEN ACCT-CLOSED
                 SET BAL-CLOSED TO TRUE
                 MOVE ZERO TO BAL-LEDGER
              WHEN OTHER
                 SET BAL-OK TO TRUE
                 MOVE ACCT-LEDGER-BAL TO BAL-LEDGER
           END-EVALUATE.
      *----------------------------------------------------------------*
       2000-TERMINAL.
           EXEC CICS RECEIVE MAP('KMBALM') MAPSET('KMBALM')
                INTO(KMBALMI) RESP(WS-RESP) END-EXEC
           MOVE SORTCI TO WS-KEY-SORT
           MOVE ACCTNI TO WS-KEY-ACCT
           PERFORM 3000-READ-ACCOUNT
           IF WS-RESP = DFHRESP(NORMAL)
              MOVE ACCT-LEDGER-BAL TO WS-EDIT-BAL
              MOVE WS-EDIT-BAL     TO BALO
              MOVE ACCT-HOLDER-ID  TO HOLDERO
              MOVE ACCT-PRODUCT    TO PRODO
              MOVE SPACES          TO MSGO
           ELSE
              MOVE 'ACCOUNT NOT FOUND' TO MSGO
           END-IF
           EXEC CICS SEND MAP('KMBALM') MAPSET('KMBALM')
                FROM(KMBALMO) DATAONLY END-EXEC.
      *----------------------------------------------------------------*
       3000-READ-ACCOUNT.
           EXEC CICS READ FILE('ACCTMST')
                INTO(ACCT-RECORD)
                RIDFLD(WS-KEY)
                KEYLENGTH(14)
                RESP(WS-RESP)
           END-EXEC.
