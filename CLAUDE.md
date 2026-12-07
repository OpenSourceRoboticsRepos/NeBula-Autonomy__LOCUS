# CLAUDE.md

## What this is

LOCUS 2.0 (Reinke et al., RA-L 2022, DOI 10.1109/LRA.2022.3181357): a multi-lidar, lidar-centric
odometry and mapping system from NASA JPL / Team CoSTAR (DARPA SubT). Point clouds from up to three
Velodynes are merged, body-filtered, adaptively voxelized, normals are computed, then a two-stage
GICP (scan-to-scan, then scan-to-submap) registers each scan; GICP covariances are built from the
precomputed normals ("GICP from normals"), and the map is a sliding-window multi-threaded octree or
ikd-tree. Wheel-inertial odometry (WIO) or IMU can be used as a prior (data_integration mode), with
fallback when sensors drop out.

## Layout (ROS 1 catkin packages)

- `locus/` main node (`src/Locus.cc`, `locus_node`), `launch/locus.launch`, `config/lo_settings.yaml`
  (integration mode, adaptive voxelization, sliding-window mapper), `src/sensors_health_monitor.py`.
- `point_cloud_filter/` nodelets: BodyFilter, CustomVoxelGrid, NormalComputation.
- `point_cloud_merger/` merges the 1-3 lidar clouds, handles lidar failure/resurrection.
- `point_cloud_odometry/` scan-to-scan GICP; `point_cloud_localization/` scan-to-submap GICP.
- `multithreaded_gicp/` header-only multithreaded GICP (+ GICP from normals).
- `sensor_description/` URDF + per-robot sensor extrinsics (`config/husky4_sensors.yaml`, ...).
- `scripts/` profiler.py (rate/delay averages, Python 2 `reduce`), simulate_sensors_drops.py
  (makes WIO/IMU bags with gaps), subtract_offset_from_groundtruth.py.
- `tmuxp_config/` tmuxp sessions per NeBula dataset (rosbag play, rviz, roslaunch, recorders).
- Requires the sibling repo `common_nebula_slam` (core_msgs, frontend_utils, geometry_utils,
  parameter_utils, point_cloud_mapper) in the same catkin workspace.

## Build (native)

Ubuntu 20.04 + ROS Noetic (or 18.04 + Melodic), pcl_ros, tf2_sensor_msgs, tf2_geometry_msgs,
eigen_conversions, catkin_tools:

    mkdir -p ws/src && cd ws && catkin init
    catkin config --extend /opt/ros/noetic -DCMAKE_BUILD_TYPE=Release
    git clone https://github.com/NeBula-Autonomy/LOCUS src/locus
    git clone https://github.com/NeBula-Autonomy/common_nebula_slam src/common_nebula_slam
    catkin build -j3 locus point_cloud_merger

## Run

Data: NeBula odometry dataset (https://github.com/NeBula-Autonomy/nebula-odometry-dataset). The
links on that page and in the README are dead; `docker/fetch_dataset_C.sh` pulls a partial dataset C
from the authors' Google-Drive mirror. Upstream run: `roscore` + `tmuxp load
tmuxp_config/run_nebula_odometry_dataset/C_Husky4_Urban_run.yaml` (with rviz, needs a display).
Outputs: `/husky4/locus/odometry` (nav_msgs/Odometry), `/husky4/locus/lidar_callback_duration`.

## Docker (OSRR replication)

- `docker/Dockerfile` (upstream, untouched): osrf/ros:noetic-desktop-full + tmux/tmuxp/catkin tools.
  Builds as is; it contains no workspace (the upstream `docker/cmd` mounts the repo and you build inside).
- `docker/Dockerfile.demo`: FROM the upstream image; adds deps, common_nebula_slam (pinned
  f9aa0d9), catkin Release build with 3 jobs, evo + psutil; CMD `docker/demo/run_demo.sh`.
- `docker/demo/run_demo.sh`: headless equivalent of the C tmuxp session (no rviz/tmux): roscore on
  `$ROS_PORT`, `locus_demo.launch` (copy of locus.launch with `use_gdb:=false` and a `num_threads`
  arg, default 3 instead of the hard-coded 4), rosbag play --clock, recorders, then
  `evaluate.py` (evo APE/RPE vs GT `odometry.bag`, lidar-callback timing, rate/delay, psutil
  CPU/RSS from `proc_profiler.py`). `DROPS=1` replays WIO/IMU bags with gaps
  (`make_drop_bags.py`, same logic as scripts/simulate_sensors_drops.py).
- Usage is in the header of `docker/Dockerfile.demo`.
