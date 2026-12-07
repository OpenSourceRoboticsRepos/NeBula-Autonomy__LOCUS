---
venue: RAL
year: 2022
repo: NeBula-Autonomy__LOCUS
url: https://github.com/NeBula-Autonomy/LOCUS
commit: 84c0fed
paper: "LOCUS 2.0: Robust and Computationally Efficient Lidar Odometry for Real-Time 3D Mapping"
languages: C++, Python
ros: ROS 1 Noetic
upstream_docker: Dockerfile works (env only, no workspace/build inside)
replication_files: CLAUDE.md, docker/Dockerfile.demo, docker/demo/ (run_demo.sh, locus_demo.launch, evaluate.py, proc_profiler.py, make_drop_bags.py, bag_span.py), docker/fetch_dataset_C.sh, docker/fetch_zip_member.py
base_image: osrr/nebula-autonomy__locus:upstream (docker/Dockerfile, FROM osrf/ros:noetic-desktop-full)
gpu_required: no
data: downloaded partial NeBula dataset C (Husky4 urban), first 10 of 68 lidar bags + imu/odometry bags + GT extras, 5.3 GB
demo: headless rosbag play of a 340 s / 129 m segment of dataset C through LOCUS 2.0 (2 lidars, 3 threads), evo APE/RPE vs released GT, per-scan timing, psutil CPU/RSS; optional WIO/IMU dropout run
run_command: docker build -f docker/Dockerfile -t osrr/nebula-autonomy__locus:upstream docker && docker build -f docker/Dockerfile.demo -t osrr/nebula-autonomy__locus:demo . && docker run --rm --cpus=3 -e ROS_DOMAIN_ID=381 -v <data>/C_Husky4_Urban_Alpha1:/data osrr/nebula-autonomy__locus:demo
result: partial
result_detail: "Dataset C first 340 s (128.7 m, partial): 3376 poses, APE max 0.283 m / mean 0.179 m (0.14% of distance; paper full run: max 0.16 m, mean 0.24%), RPE 0.67%/10 m; lidar callback 18.7 ms mean; locus_node CPU 76% mean / 141% max, 0.32 GB RSS; WIO+IMU dropout run: APE max 0.280 m; PASS"
fixes: dataset links dead (Drive 404, Caltech Nextcloud unreachable), used authors' Drive mirror from dataset issue #19/#24 with HTTP-range extraction of zip members; added sibling repo common_nebula_slam (pinned f9aa0d9); fiducial_calibration yaml was never loaded as ROS params (start pose at origin), loaded it into /husky4/fiducial_calibration; launch copy with use_gdb false and 3 threads instead of hard-coded 4; numpy 1.20.3 pin for evo with Ubuntu scipy 1.3.3, plus packaging; os.getloadavg for old psutil
image_size: 5.0 GB
build_minutes: 7
work_minutes: 55
date: 2026-12-07
---

## Summary

LOCUS 2.0 builds in Docker (ROS Noetic, catkin Release, 3 jobs) and runs headless on the public
NeBula odometry dataset C. I could only get a partial segment: the first 10 of the 68 lidar bags,
which gives 340 s and 128.7 m of the 757 m run. The run also uses the full IMU and wheel-inertial
odometry (WIO) bags and the released ground-truth (GT) trajectory. On this segment LOCUS published
3376 poses at about 10 Hz. Translation APE without alignment, from the fiducial start pose, was
max 0.283 m and mean 0.179 m. The paper reports, for the full dataset C, APE max 0.16 m and mean
0.24 %. CPU use was about 76 % mean for locus_node and memory about 0.3 GB. A second run with
simulated WIO and IMU dropouts gave the same accuracy, and LOCUS switched between odometry and IMU
integration. The demo prints `[demo] RESULT: PASS`.

## Repository

- ROS 1 catkin packages: `locus` (main node), `point_cloud_filter`, `point_cloud_merger`,
  `point_cloud_odometry` (scan-to-scan GICP), `point_cloud_localization` (scan-to-submap GICP),
  `multithreaded_gicp`, `sensor_description`. They need the sibling repo `common_nebula_slam`
  (core_msgs, utils, point_cloud_mapper).
- Upstream `docker/Dockerfile` provides only an environment: osrf/ros:noetic-desktop-full plus
  tmux/tmuxp/catkin_tools. `docker/cmd` mounts the repo and you build inside the container.
- Running is done through tmuxp sessions (`tmuxp_config/`), which launch rosbag play, rviz,
  `locus.launch` and rosbag recorders. `scripts/` holds profiler.py (rate/delay averages),
  simulate_sensors_drops.py and subtract_offset_from_groundtruth.py.
- No neural networks. No baselines are bundled: LOCUS 1.0, FAST-LIO and LINS are not in the repo.

## Steps

1. **Upstream Dockerfile.** `docker build -f docker/Dockerfile docker` works as is (tagged
   `:upstream`). It contains no workspace.
2. **Dataset links were dead.**
   - The Google-Drive folder links in nebula-odometry-dataset `pages/dataset.md` return 404 for
     every dataset; dataset A's rosbag folder opens but is empty.
   - The README's Caltech Nextcloud host (nextcloud.robotics.caltech.edu) is unreachable
     ("No route to host").
   - In dataset issues #19 and #24, an author (femust-fieldai) posted a public mirror folder,
     `1Jk31CamaZM_XHOU9oysBCw_diTqvtbCv`. It holds Google-Takeout zips, including 21 parts
     `C_Urban_Husky4-*.zip` (~1.4–2 GB each) and `_ground_truth-*.zip`.
   - I wrote `docker/fetch_zip_member.py`. It reads each zip's central directory with HTTP Range
     requests and pulls out only the needed members, checking size and CRC32.
   - `docker/fetch_dataset_C.sh` maps the lidar bag index to its zip and fetches `imu.bag`,
     `odometry.bag`, lidar bags 0–9, and from the ground-truth zip `odometry.bag`,
     `fiducial_calibration_husky4.yaml` and `husky4_sensors.yaml`. Total 5.3 GB, about 10 minutes.
   - No sign-up was needed.
3. **Paper numbers.** From the arXiv PDF, Table III, dataset C, LOCUS 2.0: APE max 0.16 m, APE mean
   0.24 %, CPU 114.79 / 198.00 % (labelled max / mean; the columns look swapped), max memory
   1.30 GB. Table I note: dataset C uses only 2 lidars, which matches `NUM_VLP: '2'` in
   `C_Husky4_Urban_run.yaml`.
4. **`docker/Dockerfile.demo`.**
   - Starts FROM the upstream image and adds the tf2/eigen_conversions/pcl_ros packages.
   - Clones `common_nebula_slam` pinned at f9aa0d9 and copies only the catkin packages.
   - Runs `catkin build -j3 -p1 locus point_cloud_merger` in Release: all 13 packages build in
     5.6 minutes with no source fixes.
5. **Headless run script, `docker/demo/run_demo.sh`.** It replaces the tmuxp session, without rviz
   or tmux:
   - roscore on port 11681 and `use_sim_time`.
   - `locus_demo.launch`, a copy of `locus.launch` with `use_gdb` defaulting to false and a
     `num_threads` arg (default 3). Upstream hard-codes 4 threads for husky.
   - rosbag play of all bags with `--clock --hz=1000 -u <span of the lidar bags>` and the topic list
     from the tmuxp config.
   - rosbag record of `/husky4/locus/odometry` and `lidar_callback_duration`, plus `rostopic hz`
     and `rostopic delay`, as in the tmuxp config.
   - A psutil sampler (`proc_profiler.py`; the paper also uses psutil).
   - `evaluate.py`, built on evo: APE without alignment, APE after SE3 alignment, rotation APE,
     RPE over 10 m, timing, rate and delay, and CPU and RSS.
6. **Problems found in the 40 s smoke test.**
   - `Can't find fiducials, using origin`. `PointCloudOdometry` reads `fiducial_calibration/*`
     parameters, but nothing in the repo loads the `~/.ros/fiducial_calibration_husky4.yaml` that
     tmuxp copies there (the NeBula base launch presumably did). Without it, odometry starts at
     the origin while GT starts at (-2.53, -0.05, 0.14). Fix: `rosparam load` the file into
     `/husky4/fiducial_calibration`.
   - evo pulled numpy 1.24, which breaks Ubuntu's scipy 1.3.3 (`np.typeDict`). Fix: pin
     numpy==1.20.3 and add `packaging`.
   - The old python3-psutil has no `getloadavg`. Fix: use `os.getloadavg`.
   - I also moved the pip layer after the catkin build and the COPY of the packages, so edits to
     the demo scripts no longer trigger a rebuild.
7. **Full run** on the 341 s segment, rate 1.0: PASS.
8. **Dropout run (`DROPS=1`).** `make_drop_bags.py` applies the same windowing as
   `scripts/simulate_sensors_drops.py` (keep messages only inside "health" windows), rescaled to
   the segment:
   - WIO is removed from 153 s to 239 s (4263 messages).
   - IMU is removed from 171 s to 205 s (1706 messages).
   - LOCUS logs `Unable to retrieve odometry_msg ...` and `Integrating imu`, then `Integrating odom`
     again. The trajectory stayed accurate: PASS.

## Result

Full run (host load average 9.6 during the run, container `--cpus=3`, 3 GICP/normal threads):

```
[demo] lidar bags: 10; segment start=1582326256.043, play 341s from +0s at rate 1.0
[demo] threads=3 lidars=2 drops=0; host load: 5.46 7.53 8.61
[demo] bag play finished after 342s wall; host load: 10.78 9.81 9.24
[demo] segment 340 s, 128.7 m; LOCUS odometry poses 3376, matched to GT 3372/3383
[demo] APE (no alignment): max 0.283 m, mean 0.179 m (0.139 % of distance), rmse 0.193 m
[demo] per-scan lidar callback: mean 18.67 ms, max 53.98 ms; locus_node CPU mean 76.0 % max 140.5 %; max RSS 0.316 GB
[demo] RESULT: PASS
```

Further metrics from `report.json`:

- APE after SE3 alignment: rmse 0.039 m, max 0.116 m.
- Rotation APE: mean 0.48°, max 3.9°.
- RPE over 10 m: mean 0.067 m, which is 0.67 % drift.
- Lidar callback: median 17.9 ms, p95 29.2 ms.
- Odometry rate 9.97 Hz; delay (sim time) 0.21 s mean.
- Whole pipeline (locus_node, nodelets, merger): CPU 135 % mean / 208 % max; RSS 0.66 GB.

Comparison with Table III of the paper, dataset C:

| | APE max [m] | APE mean | CPU [%] | max memory [GB] |
|---|---|---|---|---|
| Paper, full 24 min run, 4 threads | 0.16 | 0.24 % | 114.8 / 198.0 | 1.30 |
| This run, first 5.7 min only, 3 threads | 0.283 | 0.179 m = 0.14 % of 128.7 m | 76 mean / 141 max (locus_node) | 0.32 (locus_node) |

Dropout run (`DROPS=1`, host load 11.4): 3370 poses; APE max 0.280 m, mean 0.180 m;
RPE 0.62 %/10 m; lidar callback 18.5 ms mean, 71 ms max; CPU 75.6 % mean; RESULT: PASS.

## How to reproduce

```
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/NeBula-Autonomy__LOCUS.git
cd NeBula-Autonomy__LOCUS
# partial dataset C (first 10 lidar bags + imu/odometry + GT extras, ~5.3 GB) from the authors' Drive mirror
bash docker/fetch_dataset_C.sh <data>/C_Husky4_Urban_Alpha1 10
docker build -f docker/Dockerfile -t osrr/nebula-autonomy__locus:upstream docker
docker build -f docker/Dockerfile.demo -t osrr/nebula-autonomy__locus:demo .
docker run --rm --name osrr_locus --cpus=3 -e ROS_DOMAIN_ID=381 \
  -v <data>/C_Husky4_Urban_Alpha1:/data osrr/nebula-autonomy__locus:demo
# sensor-dropout variant
docker run --rm --name osrr_locus --cpus=3 -e ROS_DOMAIN_ID=381 -e DROPS=1 \
  -v <data>/C_Husky4_Urban_Alpha1:/data osrr/nebula-autonomy__locus:demo
```

Results go to `<data>/C_Husky4_Urban_Alpha1/locus_osrr[_drops]/`: `report.json`,
`odometry.bag`, `lidar_callback_duration.bag`, `profile.csv`, `rate.txt`, `delay.txt` and
`locus.log`. The files are created as root.

## Limitations / notes

- **Partial segment.** Only the first 340 s and 128.7 m of dataset C (757 m, 24:21) were run, so
  the APE numbers are not directly comparable with the full-run Table III values. The absolute
  error is in the same range (0.28 m vs 0.16 m max). Pass `fetch_dataset_C.sh <dir> 43` to get the
  bags covering the whole GT span (~23 GB).
- **Data availability.** The official dataset links are dead. The mirror is an author's personal
  Drive folder, posted in GitHub issues, and may disappear too. The zip IDs are hard-coded in
  `fetch_dataset_C.sh`.
- **CPU and memory are not like-for-like.**
  - The run used 3 threads instead of the paper's 4, on a shared host with load average ~10.
  - My CPU% covers the locus_node process; Table III does not say exactly which processes it
    counts.
  - Memory is much lower than the paper's 1.3 GB, as expected for a short segment with a
    sliding-window map.
- **Timing.** `lidar_callback_duration` is measured with `ros::Time::now()`, which is sim time under
  `use_sim_time`. It is quantised by the /clock rate, raised here to 1 kHz with `--hz=1000`.
- **Not tested.**
  - No baseline comparison: LOCUS 1.0, FAST-LIO and LINS are not bundled.
  - `scripts/profiler.py` (Python 2 `reduce`) and `subtract_offset_from_groundtruth.py`
    (hard-coded `/Robot_7/pose`) were not used directly. `evaluate.py` does the same parsing and
    evaluates against the GT trajectory, which already starts at the fiducial pose.
- **Repository issue.** The fiducial calibration file is never loaded by anything in the repo.
  Without the `rosparam load` added in the demo, LOCUS starts at the origin and unaligned APE
  against the GT would include a ~2.5 m offset.
- **Scope.** CPU-only and headless: rviz and tmuxp are not used. The GPU is not needed.

## Reviewer note (result changed from success to partial)

LOCUS 2.0 builds and runs on the authors' public NeBula dataset with ground truth, and the measured CPU (76 %
mean), memory (0.32 GB) and error levels are in the paper's range. However, only the first 340 s (128.7 m) of
dataset C were processed, about 17 % of the 757 m run that the paper evaluates, and none of the other datasets in
the paper's tables. Drift and APE statistics over a short initial segment cannot confirm the paper's full-run
numbers (e.g. max 0.16 m, mean 0.24 % of distance), so the result is partial.
