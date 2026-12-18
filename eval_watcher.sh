#!/bin/bash
# eval_watcher.sh — la aparitia ckpt_669000: restart neo-ui (serveste
# ckpt nou) + eval identitate/regresie automat. NU atinge neo-train.
DIR=${CKDIR:-./checkpoints}
TARGET=${TARGET:-ckpt_N.pt}   # checkpointul asteptat
ST=${ST:-./eval_watcher_status.txt}
echo "[$(date '+%F %T')] eval-watcher start — tinta $TARGET" > $ST
while true; do
  if [ -f "$DIR/$TARGET" ]; then
    s1=$(stat -c%s "$DIR/$TARGET"); sleep 20; s2=$(stat -c%s "$DIR/$TARGET")
    if [ "$s1" = "$s2" ] && [ "$s1" -gt 10000000000 ]; then break; fi
  fi
  sleep 30
done
echo "[$(date '+%F %T')] ckpt stabil ($s1) — restart neo-ui" >> $ST
systemctl --user restart "${UI_SERVICE:-my-chat-ui}"
# asteapta UI sanatos (model load poate dura minute)
ok=0
for i in $(seq 1 60); do
  if curl -sf -m 5 "${UI_URL:-http://localhost:8095}/ask?q=test" -o /dev/null 2>&1; then ok=1; break; fi
  sleep 10
done
if [ $ok -eq 0 ]; then
  echo "[$(date '+%F %T')] UI NU a raspuns in 10min — ABORT eval" >> $ST
  exit 1
fi
echo "[$(date '+%F %T')] UI ok — pornesc eval ckpt_669000" >> $ST
"${PYTHON:-python3}" -u "${EVAL_SCRIPT:-./eval_suite.py}" "$(basename $TARGET .pt)" > "${EVAL_LOG:-./eval.log}" 2>&1
echo "[$(date '+%F %T')] eval terminat — vezi ${EVAL_LOG:-./eval.log} + evals/" >> $ST
