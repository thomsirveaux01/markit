#!/bin/bash
# q.sh <string> <file>  -> runs DOS FIND with a properly quoted string
python3 /root/dostype.py "find \"$1\" $2"
