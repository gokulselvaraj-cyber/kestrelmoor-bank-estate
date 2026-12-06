      *================================================================*
      * ERRHAND  - COMMON ABEND HANDLING. NEEDS WS-ABEND-* FIELDS.
      *================================================================*
       9999-ABEND.
           DISPLAY '*** ' WS-PROGRAM-ID ' ABEND ' WS-ABEND-CODE
           DISPLAY '*** REASON: ' WS-ABEND-REASON
           DISPLAY '*** RECORDS READ: ' WS-RECORDS-READ
           MOVE 16 TO RETURN-CODE
           STOP RUN.
