       IDENTIFICATION DIVISION.
       PROGRAM-ID.    KMEODCHK.
       AUTHOR.        KESTRELMOOR LEDGER TEAM.
       DATE-WRITTEN.  2025-02-03.
      *================================================================*
      * KMEODCHK - END OF DAY CHECK. COMPARES KMPOST01 CONTROL TOTALS
      *   WITH THE PAYMENTS EXPORT TRAILER COUNT. RC 8 WHEN THEY DIFFER
      *   SO CONTROL-M HOLDS KMSTMT AND PAGES THE LEDGER ON-CALL.
      *================================================================*
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT CTL-IN   ASSIGN TO CTLIN
                  ORGANIZATION IS SEQUENTIAL
                  FILE STATUS IS WS-CTL-STATUS.
           SELECT PAY-IN   ASSIGN TO PAYIN
                  ORGANIZATION IS SEQUENTIAL
                  FILE STATUS IS WS-PAY-STATUS.
       DATA DIVISION.
       FILE SECTION.
       FD  CTL-IN
           RECORDING MODE IS F.
           COPY CTLTOTS.
       FD  PAY-IN
           RECORDING MODE IS F.
           COPY PAYREC.
       WORKING-STORAGE SECTION.
       01  WS-CTL-STATUS                 PIC X(02).
           88  CTL-EOF                   VALUE '10'.
       01  WS-PAY-STATUS                 PIC X(02).
           88  PAY-EOF                   VALUE '10'.
       01  WS-BUSINESS-DATE              PIC X(08).
       01  WS-PAY-COUNT                  PIC 9(09) VALUE ZERO.
       01  WS-PAY-TOTAL                  PIC S9(13)V99 VALUE ZERO.
       01  WS-CTL-COUNT                  PIC 9(09) VALUE ZERO.
       01  WS-CTL-FOUND                  PIC X VALUE 'N'.
       LINKAGE SECTION.
       01  LK-PARM.
           05  LK-PARM-LEN               PIC S9(04) COMP.
           05  LK-PARM-DATE              PIC X(08).
       PROCEDURE DIVISION USING LK-PARM.
       0000-MAIN.
           MOVE LK-PARM-DATE TO WS-BUSINESS-DATE
           OPEN INPUT CTL-IN PAY-IN
           PERFORM UNTIL PAY-EOF
              READ PAY-IN
                 AT END CONTINUE
                 NOT AT END
                    ADD 1 TO WS-PAY-COUNT
                    ADD PAY-AMOUNT TO WS-PAY-TOTAL
              END-READ
           END-PERFORM
           PERFORM UNTIL CTL-EOF
              READ CTL-IN
                 AT END CONTINUE
                 NOT AT END
                    IF CTL-PROGRAM = 'KMPOST01'
                       AND CTL-BUSINESS-DATE = WS-BUSINESS-DATE
                       MOVE 'Y' TO WS-CTL-FOUND
                       COMPUTE WS-CTL-COUNT = CTL-RECORDS-OK
                                            + CTL-RECORDS-REJECTED
                    END-IF
              END-READ
           END-PERFORM
           CLOSE CTL-IN PAY-IN
           EVALUATE TRUE
              WHEN WS-CTL-FOUND = 'N'
                 DISPLAY 'KMEODCHK NO KMPOST01 TOTALS FOR '
                         WS-BUSINESS-DATE
                 MOVE 12 TO RETURN-CODE
              WHEN WS-CTL-COUNT NOT = WS-PAY-COUNT
                 DISPLAY 'KMEODCHK COUNT MISMATCH FILE=' WS-PAY-COUNT
                         ' POSTED+REJECTED=' WS-CTL-COUNT
                 MOVE 8 TO RETURN-CODE
              WHEN OTHER
                 DISPLAY 'KMEODCHK OK ' WS-PAY-COUNT ' PAYMENTS'
                 MOVE 0 TO RETURN-CODE
           END-EVALUATE
           GOBACK.
