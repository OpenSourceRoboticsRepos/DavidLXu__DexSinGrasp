#!/bin/bash
# Reduced PPO training check (teacher pipeline): train from scratch on TRAIN_OBJ surrounding objects
# (default 0 = the curriculum's single-object stage) in TRAIN_CHUNKS chunks of TRAIN_ITERS PPO
# iterations with TRAIN_ENVS envs. Each chunk resumes from the previous checkpoint and is followed by
# a test (NUM_ENVS x DEMO_EPISODES episodes), giving a success-rate learning curve. Between chunks
# the script waits until the GPU is below COOL_C degrees C (if nvidia-smi is available).
# The paper's schedule is 1000 envs x 10000 iterations per curriculum stage.
set -uo pipefail
TRAIN_ENVS="${TRAIN_ENVS:-1000}"
TRAIN_ITERS="${TRAIN_ITERS:-500}"
TRAIN_CHUNKS="${TRAIN_CHUNKS:-1}"
TRAIN_OBJ="${TRAIN_OBJ:-0}"
NUM_ENVS="${NUM_ENVS:-10}"
EPIS="${DEMO_EPISODES:-10}"
COOL_C="${COOL_C:-75}"
OUT="${DEMO_OUT:-$(mktemp -d)}"
[ -d "${DATA_DIR:-/data}/Assets/urdf" ] || { echo "[train] run docker/fetch_data.sh first"; echo "[train] RESULT: FAIL"; exit 1; }
cd /opt/project/DexSinGrasp/dexgrasp || exit 1
prev=""
sr=""
for k in $(seq 1 "$TRAIN_CHUNKS"); do
  resume=()
  [ -n "$prev" ] && resume=(--model_dir "$prev")
  rm -rf /opt/project/Logs/Results/results_train
  start=$(date +%s)
  python run_online.py --task StateBasedGrasp --algo ppo --seed 0 --rl_device cuda:0 --headless \
    --num_envs "$TRAIN_ENVS" --max_iterations "$TRAIN_ITERS" --config dedicated_policy.yaml \
    --expert_id 2 --surrounding_obj_num "$TRAIN_OBJ" "${resume[@]}" > "$OUT/train_chunk$k.log" 2>&1
  rc=$?
  grep -a -E "Training iteration|Traceback|Error" "$OUT/train_chunk$k.log" | tail -3
  ckpt=$(find /opt/project/Logs/Results/results_train -name "model_${TRAIN_ITERS}.pt" | head -1)
  [ $rc -eq 0 ] && [ -n "$ckpt" ] || { echo "[train] chunk $k failed (exit $rc)"; echo "[train] RESULT: FAIL"; exit 1; }
  cp "$ckpt" "$OUT/model_chunk$k.pt"
  prev="$OUT/model_chunk$k.pt"
  echo "[train] chunk $k: $((k * TRAIN_ITERS)) iterations total, $(( $(date +%s) - start )) s"
  python run_online.py --task StateBasedGrasp --algo ppo --seed 0 --rl_device cuda:0 --headless \
    --config dedicated_policy.yaml --expert_id 2 --surrounding_obj_num "$TRAIN_OBJ" --num_envs "$NUM_ENVS" \
    --test --test_iteration "$EPIS" --model_dir "$prev" > "$OUT/test_chunk$k.log" 2>&1
  sr=$(grep -a "Final success_rate" "$OUT/test_chunk$k.log" | tail -1 | awk -F/ '{print $(NF-1)}')
  echo "[train] after $((k * TRAIN_ITERS)) iterations: test success rate ${sr:-none} ($((NUM_ENVS * EPIS)) episodes)"
  if [ "$k" -lt "$TRAIN_CHUNKS" ] && command -v nvidia-smi >/dev/null; then
    while t=$(nvidia-smi --query-gpu=temperature.gpu --format=csv,noheader | head -1) && [ "$t" -gt "$COOL_C" ]; do sleep 30; done
  fi
done
echo "[train] checkpoints and logs in $OUT"
[ -n "$sr" ] && echo "[train] RESULT: PASS (final success rate $sr)" || { echo "[train] RESULT: FAIL"; exit 1; }
