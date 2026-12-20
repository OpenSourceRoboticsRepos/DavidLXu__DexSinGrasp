#!/bin/bash
# Fetch the public DexSinGrasp data (README links) into $DATA_DIR (default /data):
# Assets/, random_arrangements/, teacher/teacher_model_{D8,R8}.pt, student/model_best.pt (about 150 MB).
set -euo pipefail
D="${DATA_DIR:-/data}"
mkdir -p "$D"
cd "$D"
[ -d Assets ] || { gdown 1wMcJFjTKa5bFGTdD4JgIJ9o8eB2sgSd8 -O Assets.zip && python -m zipfile -e Assets.zip . && rm Assets.zip; }
[ -d random_arrangements ] || { gdown 1vFf_4PwfW6BUaI3Q71vEws2a-jQvYP0R -O ra.zip && python -m zipfile -e ra.zip . && rm ra.zip; }
[ -f teacher/teacher_model_R8.pt ] || gdown --folder 18n6XpfUP6Z80IDsSK_2RslAjtRWX7_mm -O teacher
[ -f student/model_best.pt ] || gdown --folder 1zJpoEV0fOZG4m3I3d-U3wQ3YjBF4ZK71 -O student
ls -la "$D" "$D/teacher" "$D/student"
echo "[fetch] done"
