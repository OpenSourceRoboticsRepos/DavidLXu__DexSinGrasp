# CLAUDE.md

DexSinGrasp (RAL 2026): a unified RL policy for dexterous object singulation and grasping in dense
clutter with a LEAP hand on a moving base in Isaac Gym. State-based teacher policies are trained with
PPO over a curriculum (single object, then dense D-4/D-6/D-8 and random R-4/R-6/R-8 arrangements with
n surrounding objects); a vision-based student (PointNet point-cloud encoder) is distilled from the
teachers' trajectories by behaviour cloning.

## Layout

- `DexSinGrasp/dexgrasp/run_online.py`: Isaac Gym entry point (PPO training/testing of teachers,
  `--algo ppo`; student testing, `--algo dagger_value`).
- `DexSinGrasp/dexgrasp/run_offline.py`: offline distillation of the student from collected trajectories.
- `DexSinGrasp/dexgrasp/tasks/state_based_grasp.py`: the task (rewards, arrangements, cameras).
- `DexSinGrasp/dexgrasp/cfg/`: env (`state_based_grasp.yaml`), algorithm (`ppo/`, `dagger_value/`) and
  model/reward configs (`train/dedicated_policy.yaml`, `train/universal_policy_vision_based.yaml`).
- `DexSinGrasp/dexgrasp/utils/general_utils.py`: paths. `PROJECT` is the parent of the inner
  `DexSinGrasp/` folder; it must contain `Assets/` and `Logs/`. `random_arrangements/` lives in
  `DexSinGrasp/dexgrasp/` (relative to the working directory).
- `DexSinGrasp/pytorch_kinematics-default`: vendored pytorch_kinematics.

Test output: `Final success_rate: <dir>/<mean>/<iterations>`, with per-iteration average steps in
`Logs/Results/.../test_*/final_average_step.txt`. The paper's tables use 10 envs x 10 iterations.

## Docker (replication)

- `Dockerfile`: nvidia/cuda 11.7.1 runtime (Ubuntu 20.04), Python 3.8, torch 1.13.1+cu117,
  pytorch3d 0.7.3 (prebuilt wheel), Isaac Gym Preview 4 from a named build context
  (`--build-context isaacgym=<dir>`; not redistributable). Non-root `user`.
- `docker/fetch_data.sh`: downloads Assets, random arrangements, teacher D8/R8 and student weights
  (public Google Drive links in the README) into the `/data` volume.
- `docker/run_demo.sh` (default CMD): headless evaluation of teacher D-8, teacher R-8, student D-8 and
  student R-8; prints `[demo] RESULT: PASS|FAIL`.
- `docker/train_check.sh`: short PPO training run (reduced schedule) followed by a test of the
  trained checkpoint.

Run with `--gpus all -e NVIDIA_DRIVER_CAPABILITIES=all` (the student needs camera rendering).
See the Dockerfile header for the exact commands.
