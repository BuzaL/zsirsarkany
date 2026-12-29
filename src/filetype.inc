; All files but the first one are SEQ: nobody can load and start them by themselves. The KERNAL loads them all the same, with this behind the name
; ("LOAD" opens a program file otherwise); our own loaders look at the type in the directory.
FILE_TYPE = $81
.define FILE_SUFFIX ",S"
