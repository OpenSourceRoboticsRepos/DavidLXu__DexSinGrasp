# DexSinGrasp (RAL 2026) in Docker: Isaac Gym Preview 4 + torch 1.13.1/cu117 + pytorch3d 0.7.3.
#
# Isaac Gym is not redistributable: download IsaacGym_Preview_4_Package.tar.gz from
# https://developer.nvidia.com/isaac-gym/download (accept the licence), extract it into
# <isaacgym_dir> (so that <isaacgym_dir>/isaacgym/python exists) and pass it as a build context.
#
# Build:
#   docker build --build-context isaacgym=<isaacgym_dir> -t osrr/davidlxu__dexsingrasp:demo .
# Data (assets, random arrangements, pretrained teacher/student, about 150 MB, public Google Drive links):
#   docker run --rm -v <data>:/data osrr/davidlxu__dexsingrasp:demo bash docker/fetch_data.sh
# Demo (evaluates the released D-8/R-8 teachers and the vision-based student, headless):
#   docker run --rm --gpus all -e NVIDIA_DRIVER_CAPABILITIES=all -v <data>:/data \
#       osrr/davidlxu__dexsingrasp:demo
# Options (environment): DEMO_EPISODES (test iterations of NUM_ENVS episodes, default 10),
#   NUM_ENVS (default 10), DEMO_STAGES (default "teacher_D8 teacher_R8 student_D8 student_R8").
# Short training check: docker run ... osrr/davidlxu__dexsingrasp:demo bash docker/train_check.sh
FROM nvidia/cuda:11.7.1-runtime-ubuntu20.04

ENV DEBIAN_FRONTEND=noninteractive \
    PIP_NO_CACHE_DIR=1 \
    PYTHONUNBUFFERED=1
RUN apt-get update && apt-get install -y --no-install-recommends \
        python3.8 python3.8-dev python3-pip g++ git libgomp1 \
        libvulkan1 libgl1 libegl1 libglib2.0-0 libsm6 libxext6 libxrender1 libx11-6 \
    && rm -rf /var/lib/apt/lists/* \
    && ln -sf /usr/bin/python3.8 /usr/bin/python \
    && mkdir -p /usr/share/vulkan/icd.d \
    && printf '{"file_format_version":"1.0.0","ICD":{"library_path":"libGLX_nvidia.so.0","api_version":"1.3"}}\n' \
        > /usr/share/vulkan/icd.d/nvidia_icd.json

RUN python -m pip install --upgrade "pip<24.1" "setuptools<70" wheel \
    && python -m pip install --extra-index-url https://download.pytorch.org/whl/cu117 \
        torch==1.13.1+cu117 torchvision==0.14.1+cu117 \
    && python -m pip install --no-index --no-deps \
        -f https://dl.fbaipublicfiles.com/pytorch3d/packaging/wheels/py38_cu117_pyt1131/download.html \
        pytorch3d==0.7.3 \
    && python -m pip install "numpy==1.23.5" "matplotlib==3.5.1" "gym==0.23.1" tqdm ipdb \
        opencv-python-headless transforms3d addict yapf h5py sorcery psutil pynvml lxml GPUtil \
        trimesh scikit-learn fast-simplification tensorboard "imageio<2.28" ninja pyyaml scipy \
        fvcore iopath transformations absl-py gdown wandb
# glvnd EGL vendor file for the NVIDIA driver: without it the NVIDIA Vulkan ICD fails
# ("Could not get 'vkCreateInstance'") and Isaac Gym segfaults when it creates a graphics device
RUN apt-get update && apt-get install -y --no-install-recommends libusb-1.0-0 python3-tk \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /usr/share/glvnd/egl_vendor.d \
    && printf '{"file_format_version":"1.0.0","ICD":{"library_path":"libEGL_nvidia.so.0"}}\n' \
        > /usr/share/glvnd/egl_vendor.d/10_nvidia.json \
    && python -m pip install "open3d==0.18.0" "accelerate<1" plyfile regex

COPY --from=isaacgym isaacgym /opt/isaacgym
RUN cd /opt/isaacgym/python && python -m pip install --no-deps -e .

WORKDIR /opt/project
COPY DexSinGrasp /opt/project/DexSinGrasp
COPY docker /opt/project/docker
RUN cd /opt/project/DexSinGrasp && python -m pip install --no-deps -e . \
    && cd pytorch_kinematics-default && python -m pip install --no-deps -e .
ENV PYTHONPATH=/opt/isaacgym/python:/opt/project/DexSinGrasp:/opt/project/DexSinGrasp/pytorch_kinematics-default \
    LD_LIBRARY_PATH=/usr/local/lib/python3.8/dist-packages/torch/lib \
    DATA_DIR=/data

RUN useradd -m -u 1000 user \
    && ln -s /data/Assets /opt/project/Assets \
    && ln -s /data/random_arrangements /opt/project/DexSinGrasp/dexgrasp/random_arrangements \
    && mkdir -p /opt/project/Logs \
    && chown -R user:user /opt/project
USER user
# pre-compile gymtorch for the non-root user
RUN python -c "import isaacgym; from isaacgym import gymtorch" || true
CMD ["bash", "/opt/project/docker/run_demo.sh"]
