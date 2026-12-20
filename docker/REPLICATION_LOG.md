---
venue: RAL
year: 2026
repo: DavidLXu__DexSinGrasp
url: https://github.com/DavidLXu/DexSinGrasp
commit: 840aff2
paper: "DexSinGrasp: Learning a Unified Policy for Dexterous Object Singulation and Grasping in Densely Cluttered Environments"
languages: Python
ros: none
upstream_docker: none
replication_files: CLAUDE.md, Dockerfile, .dockerignore, docker/fetch_data.sh, docker/run_demo.sh, docker/train_check.sh
base_image: nvidia/cuda:11.7.1-runtime-ubuntu20.04
gpu_required: "yes"
data: "downloaded Isaac Gym Preview 4 (official NVIDIA archive, click-through licence, no login, 201 MB); Assets, random arrangements, teacher D8/R8 and student weights from the README's public Google Drive links (about 150 MB)"
demo: headless Isaac Gym evaluation of the released D-8/R-8 teachers and the vision-based student, 10 envs x 10 test iterations each (the paper's 100 evaluations), plus a reduced from-scratch PPO training check
run_command: "docker build --build-context isaacgym=<isaacgym_dir> -t osrr/davidlxu__dexsingrasp:demo . && docker run --rm -v <data>:/data osrr/davidlxu__dexsingrasp:demo bash docker/fetch_data.sh && docker run --rm --gpus all -e NVIDIA_DRIVER_CAPABILITIES=all -v <data>:/data osrr/davidlxu__dexsingrasp:demo"
result: success
result_detail: "released policies, 100 episodes each (10 envs x 10): teacher D-8 96% (paper 97), avg steps 127 (138); teacher R-8 97% (94), 81 steps (103); student D-8 83% (84); student R-8 86% (88); reduced PPO check, single-object stage from scratch (3000 of the paper's 10000 iterations per stage, 62 min): test success 0% after 500 iterations, 100% from 1000 on"
fixes: Isaac Gym via a named build context (not redistributable); pytorch3d 0.7.3 prebuilt py38/cu117/pyt1131 wheel instead of a source build; open3d, accelerate, plyfile, regex missing from setup.py; python3-tk for a stray `from turtle import done` in ppo.py; glvnd EGL vendor file for the NVIDIA driver (without it the Vulkan ICD fails and Isaac Gym segfaults when creating the graphics device that the headless task always requests); --headless added to the README test commands
image_size: 8.9 GB
build_minutes: 25
work_minutes: 85
date: "2026-12-20"
---

## Summary

The released DexSinGrasp code builds in Docker with Isaac Gym Preview 4 (official NVIDIA archive,
no login) and evaluates headless on an RTX 3080 Laptop GPU. The released teachers and the
vision-based student reproduce the paper's success rates on its 8-object settings within 3 points
over 100 episodes each (teacher D-8 96 % vs 97 %, R-8 97 % vs 94 %; student D-8 83 % vs 84 %, R-8
86 % vs 88 %). The teachers also need fewer steps than the paper reports. The full training
curriculum (7 stages x 10000 PPO iterations, about 1 s per iteration here, about 20 GPU-hours) is
beyond the budget. A reduced from-scratch single-object PPO run (3000 iterations, 62 min) went from
0 % to 100 % test success (100 episodes) after 1000 iterations, so the training pipeline learns.
That is the curriculum's easiest stage only.

## Repository

- Python 3.8, torch 1.13, Isaac Gym Preview 4. `DexSinGrasp/dexgrasp/run_online.py` trains and tests
  teacher policies with PPO (`--algo ppo`, state-based, LEAP hand on a moving base) and tests the
  distilled vision-based student (`--algo dagger_value`, PointNet on rendered point clouds);
  `run_offline.py` distils the student from collected teacher trajectories.
- Curriculum (README): single object, then dense D-4, D-6, D-8 (`--expert_id 2`), then random R-4,
  R-6, R-8 (`--expert_id 3`), each 1000 envs x 10000 PPO iterations starting from the previous stage.
- Released: assets, random arrangements, the D-8 and R-8 teachers and the student
  (`model_best.pt`); the distillation dataset link in the README is empty.
- No Dockerfile, no tests. `pytorch3d` is built from git in `install.sh`.

## Steps

Target (paper Tables II and III, 100 evaluations per setting): teacher success 97 % on D-8 and 94 %
on R-8 (average steps 138 and 103), student 84 % on D-8 and 88 % on R-8. Pass criterion written
before the runs: each released policy within about 10 points of the paper's success rate over
100 episodes with the README's test commands (10 envs x 10 test iterations).

1. Isaac Gym Preview 4: `https://developer.nvidia.com/isaac-gym-preview-4` still redirects, without
   login, to the tarball (201 MB) behind the click-through licence. Used as a named build context.
2. Data: Assets.zip (29 MB), random_arrangements.zip (25 MB), teacher_model_D8.pt/R8.pt (17 MB each)
   and student model_best.pt (88 MB) fetched with gdown from the README's public links
   (`docker/fetch_data.sh`), mounted at `/data`.
3. Dockerfile: CUDA 11.7.1 runtime on Ubuntu 20.04, Python 3.8, torch 1.13.1+cu117, pytorch3d 0.7.3
   from the official prebuilt wheel index for py38/cu117/torch 1.13.1 (no CUDA toolkit needed),
   setup.py's dependencies installed explicitly (the package and pytorch_kinematics with `--no-deps`).
   First build 25 min (mostly the 1.8 GB torch wheel).
4. First run: `ModuleNotFoundError: No module named 'open3d'`. A scan of all imports found open3d,
   accelerate, plyfile and regex missing (the rest are optional or local modules). Added.
5. Second run: segfault right after `GPU Pipeline: enabled`. The task sets
   `graphics_device_id = device_id` even when headless (it needs camera sensors), and a minimal Isaac
   Gym script with a camera segfaulted the same way. `VK_LOADER_DEBUG=error` showed
   `Could not get 'vkCreateInstance' via 'vk_icdGetInstanceProcAddr' for ICD libGLX_nvidia.so.0`;
   the same error appears in a plain ubuntu:22.04 container with vulkaninfo, so it is the container
   setup, not Isaac Gym. Fix: add the glvnd EGL vendor file `10_nvidia.json`
   (`libEGL_nvidia.so.0`), which the container toolkit does not provide on this host (driver
   580.196). With it the minimal camera script and the task run.
6. Third run: `ModuleNotFoundError: No module named 'tkinter'` from `from turtle import done` in
   `algorithms/rl/ppo/ppo.py` (unused import). Fix: install python3-tk rather than edit the file.
7. Evaluation run (below), 24.5 min for the four settings; then a reduced training check.

## Result

`docker run --rm --gpus all -e NVIDIA_DRIVER_CAPABILITIES=all -v <data>:/data osrr/davidlxu__dexsingrasp:demo`
(default: 10 envs x 10 test iterations per setting, seed 0), 24.5 min wall time:

```
[demo] teacher_D8 average steps per test iteration: 128 125 141 131 127 132 106 122 120 141
[demo] teacher_D8 exit=0 Final success_rate: 0000_seed0_expert2_obj8/0.960/10
[demo] teacher_R8 average steps per test iteration: 92 80 77 72 86 82 80 87 80 76
[demo] teacher_R8 exit=0 Final success_rate: 0000_seed0_expert3_obj8/0.970/10
[demo] student_D8 exit=0 Final success_rate: 0000_seed0/0.830/10
[demo] student_R8 exit=0 Final success_rate: 0000_seed0/0.860/10
[demo] RESULT: PASS
```

| Setting (100 episodes) | Paper SR | Ours SR | Paper avg steps | Ours avg steps |
|---|---|---|---|---|
| Teacher D-8 (Table II) | 97 % | 96 % | 138 | 127 |
| Teacher R-8 (Table III) | 94 % | 97 % | 103 | 81 |
| Student D-8 (Table II) | 84 % | 83 % | 159 | not logged |
| Student R-8 (Table III) | 88 % | 86 % | 114 | not logged |

The success rate is the code's `successes` metric: the object reached the goal height at some
point in the 300-step episode. That is the value the README's test commands report. The stricter
`final_successes` (object still at the goal at the end) printed by the student test averages 72 %
(D-8) and 77 % (R-8). The student test does not record average steps. Earlier one-iteration smoke
runs gave teacher D-8 90 % and student D-8 90 % (10 episodes each).

### Training check (reduced)

Throughput: PPO with the paper's 1000 envs uses about 4.1 GB of VRAM and takes about 1.0 s per
iteration (101 iterations in 129 s including startup), so one curriculum stage (10000 iterations)
takes about 2.8 h and the whole curriculum about 20 h. Budget used: the single-object stage
trained from scratch, 1000 envs, seed 0, 6 chunks x 500 = 3000 iterations (30 % of one stage).
Each chunk resumes from the previous checkpoint and ends with a 10-episode test; the GPU cools to
75 C between chunks. A 101-iteration probe ended with reward -0.17 and 0 % success, as expected
that early.

Outcome (`docker/train_check.sh`, 6 chunks of about 620 s each, 62 min of training plus tests
and cool-down, exit 0):

```
[train] after 500 iterations: test success rate 0.000 (100 episodes)
[train] after 1000 iterations: test success rate 1.000 (100 episodes)
[train] after 1500 iterations: test success rate 1.000 (100 episodes)
[train] after 2000 iterations: test success rate 1.000 (100 episodes)
[train] after 2500 iterations: test success rate 1.000 (100 episodes)
[train] after 3000 iterations: test success rate 1.000 (100 episodes)
[train] RESULT: PASS (final success rate 1.000)
```

Training-time logs (1000 envs): the success rate was 0.0-0.003 with reward -0.28 to -0.06 in
chunk 1. It rose to 0.70-0.77 in chunk 2 and 0.99-0.996 in chunks 5-6 (reward about 2.2). Average
steps to success fell from 265 (chunk 1) to 62-72 (chunk 6). The PPO training pipeline learns, but
single-object grasping is the curriculum's easiest stage. This check does not reproduce the
cluttered D-n/R-n teachers, which would need the remaining curriculum (about 18 more GPU-hours here).

## How to reproduce

```bash
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/DavidLXu__DexSinGrasp.git
cd DavidLXu__DexSinGrasp
# download IsaacGym_Preview_4_Package.tar.gz from https://developer.nvidia.com/isaac-gym/download
# (accept the licence) and extract it into <isaacgym_dir> (so that <isaacgym_dir>/isaacgym exists)
docker build --build-context isaacgym=<isaacgym_dir> -t osrr/davidlxu__dexsingrasp:demo .
mkdir -p <data> && chmod 777 <data>
docker run --rm -v <data>:/data osrr/davidlxu__dexsingrasp:demo bash docker/fetch_data.sh
# evaluation of the released teachers and student (about 25 min on an RTX 3080 Laptop)
docker run --rm --gpus all -e NVIDIA_DRIVER_CAPABILITIES=all -v <data>:/data osrr/davidlxu__dexsingrasp:demo
# reduced PPO training check (single-object stage from scratch, 6 x 500 iterations, with tests)
docker run --rm --gpus all -e NVIDIA_DRIVER_CAPABILITIES=all -v <data>:/data \
  -e TRAIN_ITERS=500 -e TRAIN_CHUNKS=6 osrr/davidlxu__dexsingrasp:demo bash docker/train_check.sh
```

## Limitations / notes

- Only the released D-8/R-8 teachers and the student were evaluated. D-4/D-6/R-4/R-6 and the
  irregular-clutter Table V need their own stage teachers or settings (the student could be run
  with `DEMO_STAGES="student_D4 ..."`, not done for time). Baselines (GraspReward-Only, Multi-Stage)
  are not released.
- The distillation dataset is not released (empty README link), so the student was not retrained.
  The full teacher curriculum (about 20 GPU-hours here) was not run; only the reduced
  single-object check.
- GPU required (Isaac Gym PhysX GPU pipeline and camera rendering for the student). No CPU path was
  tried.
- Host-specific fix: the NVIDIA container toolkit on this host does not provide the glvnd EGL vendor
  file, so the image writes one. It is harmless where the toolkit already provides it.
- The GPU reached 87 C during the student evaluation. The training check pauses between chunks.
