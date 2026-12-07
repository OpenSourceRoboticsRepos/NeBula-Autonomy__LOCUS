#!/bin/bash
# Headless LOCUS 2.0 run on (a partial segment of) NeBula odometry dataset C, then evaluation.
# Mirrors tmuxp_config/run_nebula_odometry_dataset/C_Husky4_Urban_run.yaml without tmux/rviz:
# roscore + rosbag play (--clock) + locus.launch + rosbag record/rostopic hz/delay, then
# evo APE/RPE vs the ground-truth odometry.bag, per-scan timing and psutil CPU/RSS profile.
# Expects /data laid out as in the README:
#   /data/fiducial_calibration_husky4.yaml /data/husky4_sensors.yaml /data/odometry.bag (GT)
#   /data/rosbag/{imu.bag,odometry.bag,husky4_lidar_*.bag}
set -u
DATA=${DATA:-/data}
ROS_PORT=${ROS_PORT:-11681}
RATE=${RATE:-1.0}
START=${START:-0}
NUM_VLP=${NUM_VLP:-2}
NUM_THREADS=${NUM_THREADS:-3}
DROPS=${DROPS:-0}
RUN_NUMBER=${RUN_NUMBER:-osrr$([ "$DROPS" = 1 ] && echo _drops)}
ROBOT_NAME=husky4
OUT=$DATA/locus_$RUN_NUMBER

source /root/locus_ws/devel/setup.bash
export ROS_MASTER_URI=http://localhost:$ROS_PORT
export ROS_HOSTNAME=localhost
log() { echo "[demo] $*"; }
PIDS=()
cleanup() {
  for p in "${PIDS[@]}"; do kill -INT $p 2>/dev/null; done; sleep 3
  for p in "${PIDS[@]}"; do kill -TERM $p 2>/dev/null; done; sleep 1
  pkill -f rosmaster 2>/dev/null; pkill -f roscore 2>/dev/null; PIDS=()
}
fail() { log "ERROR: $*"; log "RESULT: FAIL"; cleanup; exit 1; }

for f in fiducial_calibration_$ROBOT_NAME.yaml ${ROBOT_NAME}_sensors.yaml odometry.bag rosbag/imu.bag rosbag/odometry.bag; do
  [ -f $DATA/$f ] || fail "missing $DATA/$f (see docker/fetch_dataset_C.sh)"
done
ls $DATA/rosbag/${ROBOT_NAME}_lidar_*.bag >/dev/null 2>&1 || fail "no lidar bags in $DATA/rosbag"
rm -rf $OUT; mkdir -p $OUT

read T0 T1 < <(python3 /root/demo/bag_span.py $DATA/rosbag) || fail "cannot read bags"
DUR=${DURATION:-$(python3 -c "print(int($T1-$T0-$START-1))")}
log "lidar bags: $(ls $DATA/rosbag/${ROBOT_NAME}_lidar_*.bag | wc -l); segment start=$T0, play ${DUR}s from +${START}s at rate $RATE"
log "threads=$NUM_THREADS lidars=$NUM_VLP drops=$DROPS; host load: $(cut -d' ' -f1-3 /proc/loadavg)"

ODOM_BAG=$DATA/rosbag/odometry.bag; IMU_BAG=$DATA/rosbag/imu.bag
if [ "$DROPS" = 1 ]; then
  # scripts/simulate_sensors_drops.py pattern (WIO lost 650-740 s, IMU lost 680-710 s of a run)
  # rescaled to our segment: WIO lost from 45% to 70% of the segment, IMU from 50% to 60%.
  python3 /root/demo/make_drop_bags.py $ODOM_BAG $IMU_BAG $OUT \
    $(python3 -c "d=$START+$DUR; print(d*.45, d*.70, d*.50, d*.60)") || fail "drop bags"
  ODOM_BAG=$OUT/husky4_wio_drop.bag; IMU_BAG=$OUT/husky4_imu_drop.bag
fi

roscore -p $ROS_PORT > $OUT/roscore.log 2>&1 & PIDS+=($!)
for i in $(seq 30); do rosparam list >/dev/null 2>&1 && break; sleep 1; done
rosparam set /use_sim_time true
cp $DATA/fiducial_calibration_$ROBOT_NAME.yaml ~/.ros/
# The initial pose (start of the GT trajectory) is read by point_cloud_odometry from the
# parameter 'fiducial_calibration/...'; nothing in this repo loads the file copied to ~/.ros
# (the NeBula base-station launch did), so load it into the robot namespace here.
rosparam load $DATA/fiducial_calibration_$ROBOT_NAME.yaml /$ROBOT_NAME/fiducial_calibration
cp $DATA/${ROBOT_NAME}*.yaml $(rospack find sensor_description)/config/

roslaunch /root/demo/locus_demo.launch robot_namespace:=$ROBOT_NAME number_of_velodynes:=$NUM_VLP \
  num_threads:=$NUM_THREADS > $OUT/locus.log 2>&1 & PIDS+=($!)
python3 /root/demo/proc_profiler.py $OUT/profile.csv & PIDS+=($!)
rosbag record -O $OUT/odometry.bag /$ROBOT_NAME/locus/odometry > /dev/null 2>&1 & PIDS+=($!)
rosbag record -O $OUT/lidar_callback_duration.bag /$ROBOT_NAME/locus/lidar_callback_duration > /dev/null 2>&1 & PIDS+=($!)
rostopic hz /$ROBOT_NAME/locus/odometry -w3 > $OUT/rate.txt 2>&1 & PIDS+=($!)
rostopic delay /$ROBOT_NAME/locus/odometry -w3 > $OUT/delay.txt 2>&1 & PIDS+=($!)
sleep 10

log "playing bags ..."
SECONDS=0
rosbag play $DATA/rosbag/${ROBOT_NAME}_lidar_*.bag $ODOM_BAG $IMU_BAG -q -s$START -u$DUR -r$RATE --clock --hz=1000 \
  --topics /$ROBOT_NAME/velodyne_points /$ROBOT_NAME/velodyne_front/velodyne_points /$ROBOT_NAME/velodyne_rear/velodyne_points \
  /$ROBOT_NAME/hero/wio_ekf/odom /$ROBOT_NAME/vn100/imu_wori_wcov > $OUT/play.log 2>&1
log "bag play finished after ${SECONDS}s wall; host load: $(cut -d' ' -f1-3 /proc/loadavg)"
sleep 5
cleanup
grep -iE "error|exception|died|segmentation" $OUT/locus.log | head -5

python3 /root/demo/evaluate.py $OUT $DATA/odometry.bag $(python3 -c "print($T0+$START, $T0+$START+$DUR)") > $OUT/report.txt 2> $OUT/evaluate.err \
  || { tail -20 $OUT/evaluate.err; fail "evaluation failed"; }
cat $OUT/report.txt
python3 - $OUT/report.json <<'EOF'
import json, sys
r = json.load(open(sys.argv[1]))
a = r['ape_trans_noalign']; t = r.get('lidar_callback_ms', {}); c = r.get('locus_node_cpu_pct', {})
print('[demo] segment %.0f s, %.1f m; LOCUS odometry poses %d, matched to GT %d/%d' % (
    r['segment_s'], r['gt_distance_m'], r['est_poses'], r['matched_poses'], r['gt_poses_in_segment']))
print('[demo] APE (no alignment): max %.3f m, mean %.3f m (%.3f %% of distance), rmse %.3f m' % (
    a['max'], a['mean'], r['ape_mean_pct_of_distance'], a['rmse']))
print('[demo] per-scan lidar callback: mean %s ms, max %s ms; locus_node CPU mean %s %% max %s %%; max RSS %s GB' % (
    t.get('mean'), t.get('max'), c.get('mean'), c.get('max'), r.get('locus_node_max_rss_gb')))
ok = r['matched_poses'] > 0.5 * r['gt_poses_in_segment'] and r['est_poses'] > 5 * r['segment_s'] and a['max'] < 2.0
print('[demo] RESULT: %s' % ('PASS' if ok else 'FAIL'))
sys.exit(0 if ok else 1)
EOF
