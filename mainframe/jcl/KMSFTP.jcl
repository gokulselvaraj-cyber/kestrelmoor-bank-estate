//KMSFTP   PROC DSN=,TARGET=,HOST='sftp-landing.kestrelmoor.internal'
//*----------------------------------------------------------------*
//* KMSFTP - SEND ONE DATASET TO THE LANDING ZONE OVER SFTP.
//*   KEY FROM RACF KEYRING KMSFTP.RING, NO PASSWORD IN THIS PROC.
//*   CONNECTION SETTINGS ARE IN MEMBER KMPARM01.
//*----------------------------------------------------------------*
//SFTP     EXEC PGM=BPXBATCH,
//         PARM='SH /u/kmbatch/bin/sftp_put.sh &DSN &TARGET &HOST'
//STDOUT   DD SYSOUT=*
//STDERR   DD SYSOUT=*
//STDENV   DD DSN=KM.PROD.PARMLIB(KMPARM01),DISP=SHR
//         PEND
