#!/bin/bash
# eval_hard_watch: la fiecare checkpoint nou, evalueaza pe
# sft_hard_holdout (items grele multi-pas). Ruleaza DUPA
# evalul generic (lazy — done-file separat, poate rula paralel).
SEEN=""
while true; do
  for DIR in ${CKDIR_GLOB:-./models/run_v*/}; do
    [ -d "$DIR" ] || continue
    TAG=$(basename "$DIR")
    LATEST=$(ls -d "${DIR}checkpoint-"* 2>/dev/null | sort -t- -k2 -n | tail -1 | grep -oP "checkpoint-\K\d+")
    KEY="${TAG}:hard:${LATEST}"
    if [ -n "$LATEST" ] && [[ " $SEEN " != *" $KEY "* ]]; then
      SEEN="$SEEN $KEY"
      EVAL_CKPT="${DIR}checkpoint-${LATEST}" \
        "${PYTHON:-python3}" \
        "${EVAL_SCRIPT:-./eval_hard_holdout.py}" \
        >> /tmp/neo_eval_hard.log 2>&1
    fi
  done
  sleep 90
done
