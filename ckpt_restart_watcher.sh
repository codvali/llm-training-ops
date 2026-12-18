#!/bin/bash
# ckpt_restart_watcher.sh — restart blindat la ckpt_666000
# faze: stabilitate -> backup -> torch.load test -> restart -> verify
# status: $ST (configurabil)
DIR=${CKDIR:-./checkpoints}
TARGET=${TARGET:-ckpt_N.pt}
ST=${ST:-./restart_watcher_status.txt}
LOG=${TRAIN_LOG:-./train.log}
echo "[$(date '+%F %T')] watcher start — tinta $TARGET" > $ST
while true; do
  if [ -f "$DIR/$TARGET" ]; then
    s1=$(stat -c%s "$DIR/$TARGET"); sleep 20; s2=$(stat -c%s "$DIR/$TARGET")
    if [ "$s1" = "$s2" ] && [ "$s1" -gt 10000000000 ]; then break; fi
  fi
  sleep 30
done
echo "[$(date '+%F %T')] ckpt detectat stabil ($s1 bytes) — backup" >> $ST
cp "$DIR/$TARGET" "$DIR/safe_points/pre_restart_$TARGET" 2>>$ST
echo "[$(date '+%F %T')] backup facut — torch.load test" >> $ST
"${PYTHON:-python3}" -c "
import torch
c=torch.load('$DIR/$TARGET',map_location='cpu',weights_only=False)
assert 'model' in c and 'step' in c, 'structura gresita'
print('LOAD OK step=%s'%c['step'])
" >> $ST 2>&1
if [ $? -ne 0 ]; then
  echo "[$(date '+%F %T')] LOAD FAIL — ABORT, trainerul continua neatins" >> $ST
  exit 1
fi
echo "[$(date '+%F %T')] LOAD OK — restart neo-train" >> $ST
systemctl --user restart neo-train
sleep 90
if systemctl --user is-active --quiet neo-train && grep -q 'resume ok step=666000' $LOG && tail -300 $LOG | grep -q 'corpus=209'; then
  echo "[$(date '+%F %T')] RESTART OK — resume 666000 + corpus curat" >> $ST
else
  echo "[$(date '+%F %T')] RESTART SUSPECT — verifica manual $LOG" >> $ST
fi
