#!/bin/bash
# Evaluate the released DexSinGrasp policies headless in Isaac Gym on the paper's test settings
# (D-8 dense and R-8 random arrangements, NUM_ENVS envs x DEMO_EPISODES test iterations).
set -uo pipefail
D="${DATA_DIR:-/data}"
NUM_ENVS="${NUM_ENVS:-10}"
EPIS="${DEMO_EPISODES:-10}"
STAGES="${DEMO_STAGES:-teacher_D8 teacher_R8 student_D8 student_R8}"
OUT="${DEMO_OUT:-$(mktemp -d)}"
for f in "$D/Assets/urdf" "$D/random_arrangements" "$D/teacher/teacher_model_D8.pt" "$D/student/model_best.pt"; do
  [ -e "$f" ] || { echo "[demo] missing $f: run docker/fetch_data.sh first"; echo "[demo] RESULT: FAIL"; exit 1; }
done
SDIR=/opt/project/Logs/Results/results_distill/random/universal_policy/distill_student_model
mkdir -p "$SDIR" && cp -n "$D/student/model_best.pt" "$SDIR/model_best.pt"
cd /opt/project/DexSinGrasp/dexgrasp || exit 1
status=0
for s in $STAGES; do
  kind="${s%_*}"; arr="${s#*_}"
  case "${arr:0:1}" in D) eid=2;; R) eid=3;; *) echo "bad stage $s"; exit 2;; esac
  n="${arr:1}"
  if [ "$kind" = teacher ]; then
    python run_online.py --task StateBasedGrasp --algo ppo --seed 0 --rl_device cuda:0 --headless \
      --config dedicated_policy.yaml --expert_id "$eid" --surrounding_obj_num "$n" --num_envs "$NUM_ENVS" \
      --test --test_iteration "$EPIS" --model_dir "$D/teacher/teacher_model_${arr:0:1}8.pt" > "$OUT/$s.log" 2>&1
  else
    python run_online.py --task StateBasedGrasp --algo dagger_value --seed 0 --rl_device cuda:0 --headless \
      --num_envs "$NUM_ENVS" --config universal_policy_vision_based.yaml --test --test_iteration "$EPIS" \
      --model_dir distill_student_model --save_camera True --table_dim_z 0.6 --expert_id "$eid" \
      --surrounding_obj_num "$n" > "$OUT/$s.log" 2>&1
  fi
  rc=$?
  st=$(find /opt/project/Logs -name final_average_step.txt -newer "$OUT" -printf '%T@ %p\n' 2>/dev/null | sort -n | tail -1 | cut -d' ' -f2-)
  [ -n "$st" ] && echo "[demo] $s average steps per test iteration: $(tr '\n' ' ' < "$st")"
  touch "$OUT"
  sr=$(grep -a "Final success_rate" "$OUT/$s.log" | tail -1)
  echo "[demo] $s exit=$rc ${sr:-no success line}"
  [ $rc -eq 0 ] && [ -n "$sr" ] || { status=1; tail -20 "$OUT/$s.log"; }
done
echo "[demo] logs in $OUT"
[ $status -eq 0 ] && echo "[demo] RESULT: PASS" || echo "[demo] RESULT: FAIL"
exit $status
