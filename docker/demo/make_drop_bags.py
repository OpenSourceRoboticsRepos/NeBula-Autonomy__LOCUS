#!/usr/bin/env python3
"""Same logic as scripts/simulate_sensors_drops.py (keep messages only inside 'health' windows,
seconds from the first message), with the windows given on the command line for our segment.
usage: make_drop_bags.py <in_odom.bag> <in_imu.bag> <out_dir> <odom_drop_from> <odom_drop_to> <imu_drop_from> <imu_drop_to>"""
import sys, rosbag
robot_name = "husky4"
odom_topic = "/" + robot_name + "/hero/wio_ekf/odom"
imu_topic = "/" + robot_name + "/vn100/imu_wori_wcov"
io, ii, out = sys.argv[1:4]
of, ot, imf, imt = map(float, sys.argv[4:8])
odom_health = [[0, of], [ot, 1e9]]
imu_health = [[0, imf], [imt, 1e9]]
def filt(inb, outb, topic, health):
    first = None; kept = dropped = 0
    with rosbag.Bag(outb, 'w') as o:
        for _, msg, t in rosbag.Bag(inb).read_messages(topics=[topic]):
            if first is None: first = t
            el = (t - first).to_sec()
            if any(a < el < b for a, b in health): o.write(topic, msg, t); kept += 1
            else: dropped += 1
    print('[drops] %s: kept %d dropped %d (windows %s)' % (topic, kept, dropped, health))
filt(io, out + '/husky4_wio_drop.bag', odom_topic, odom_health)
filt(ii, out + '/husky4_imu_drop.bag', imu_topic, imu_health)
