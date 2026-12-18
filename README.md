# llm-training-ops

> Small, battle-tested watchers for long LLM training runs —
> checkpoint stability detection, safe restarts, automatic evals.

**Author / Owner:** Condei Valentin · **License:** PROPRIETARY — permission required + attribution (see LICENSE)
**Contact:** valentincondei@yahoo.com

---

## The pain

A 400k-step training run takes weeks. In that time you need to:
- notice when a checkpoint is **fully written** (size-stable),
- swap the served model **without** killing the trainer,
- run evals **automatically** on new checkpoints,
- survive crashes, OOMs and retries — unattended.

These 4 scripts do exactly that. They kept a 1.9B model's training
loop healthy for hundreds of hours on a single RTX 3060.

## The tools

| script | what it does |
|---|---|
| `probe_watcher_v2.py` | every new `ckpt_*.pt` → runs your probe script, stores `probes/probe_<step>.txt`. GPU if >5.5GB free, else CPU. Retries on GPU fail, gives up after 8 with a marker. |
| `eval_watcher.sh` | waits for target checkpoint → verifies size-stable → restarts the chat service → waits for health → runs eval suite. |
| `eval_hard_watch.sh` | runs a "hard holdout" eval whenever a new `checkpoint-N` dir appears — tracks reasoning-skill loss over training. |
| `ckpt_restart_watcher.sh` | the armored restart: stability check → backup → `torch.load` integrity test → restart → verify. |

## Pattern they share (steal this)

```
wait for file → confirm SIZE STABLE (mtime+size twice)
→ act (restart/eval/probe) → VERIFY the result → log
```

Never trust "the file appeared" — confirm it stopped growing.

## Configuration (env vars, nothing hardcoded)

```bash
CKDIR=./checkpoints PYTHON=python3 PROBE=./probe_chat.py \
  ./probe_watcher_v2.py
CKDIR=./checkpoints TARGET=ckpt_942000.pt \
  UI_SERVICE=my-chat-ui UI_URL=http://localhost:8095 \
  EVAL_SCRIPT=./eval_suite.py ./eval_watcher.sh
```

Requires: bash, python3, curl, systemctl (for service restarts).

---

© 2026 Valentin Condei — all rights reserved.
Use requires written permission; usage must credit the author
in the training/model description. Contact: valentincondei@yahoo.com
