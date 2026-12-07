#!/bin/bash
# Fetch a partial copy of NeBula odometry dataset C (Husky4, Satsop urban) for the LOCUS demo:
# imu.bag + odometry.bag (inputs), the first N lidar bags (~537 MB / ~34 s each, default 10),
# and the "extra" files (ground-truth odometry.bag, fiducial_calibration_husky4.yaml,
# husky4_sensors.yaml). The links in nebula-odometry-dataset/pages/dataset.md and the Caltech
# Nextcloud links in the LOCUS README are dead (404 / unreachable, 2026-12); the authors posted a
# Google-Drive mirror of Google-Takeout zips in nebula-odometry-dataset issues #19/#24:
#   https://drive.google.com/drive/folders/1Jk31CamaZM_XHOU9oysBCw_diTqvtbCv
# Only the needed members are pulled out of those zips with HTTP range requests.
# usage: fetch_dataset_C.sh <out_dir> [N_LIDAR_BAGS=10]
set -e
OUT=${1:?usage: $0 <out_dir> [n_lidar_bags]}; N=${2:-10}
HERE=$(cd $(dirname $0) && pwd)
mkdir -p $OUT/rosbag
get() { # zip_id member out
  [ -f "$3" ] && { echo "have $3"; return; }
  for t in 1 2 3; do python3 -I $HERE/fetch_zip_member.py "$1" "$2" "$3" && return; sleep 10; done; exit 1; }
GT=1R0n_aNAtWESShzUz3MCSgH4VarDEGzbr   # _ground_truth-20250124T153559Z-001.zip
for f in husky4_sensors.yaml fiducial_calibration_husky4.yaml odometry.bag; do
  get $GT _ground_truth/C_Urban_Husky4_gt/$f $OUT/$f; done
get 1FI0rdgDpeT7n6e58jD_NotZrpvImY3L4 C_Urban_Husky4/imu.bag $OUT/rosbag/imu.bag
get 1FI0rdgDpeT7n6e58jD_NotZrpvImY3L4 C_Urban_Husky4/odometry.bag $OUT/rosbag/odometry.bag
# index  zip-id  bag  (C_Urban_Husky4-20250123T162325Z-0xx.zip)
while read i id bag; do
  [ $i -lt $N ] || continue
  get $id C_Urban_Husky4/$bag $OUT/rosbag/$bag
done <<'LIST'
0 1p-KVMcn5PTbedgiV08Mim5Fv559TiYS5 husky4_lidar_2020-02-21-15-04-16_0.bag
1 1p-KVMcn5PTbedgiV08Mim5Fv559TiYS5 husky4_lidar_2020-02-21-15-04-50_1.bag
2 1p-KVMcn5PTbedgiV08Mim5Fv559TiYS5 husky4_lidar_2020-02-21-15-05-24_2.bag
3 1K9AZnCk7bEXoPEQ5XRRaypZRXjvZvs14 husky4_lidar_2020-02-21-15-05-58_3.bag
4 1ijlr6jWEQBMkf3L6GQ_HgP2wDgEoIpxj husky4_lidar_2020-02-21-15-06-33_4.bag
5 1GSrU6-Edc8sbHJ0nxtNC_UuXKCUVbrSQ husky4_lidar_2020-02-21-15-07-07_5.bag
6 1yyJbbg07RDYDuvVxHfWOIbk2QAafMbhx husky4_lidar_2020-02-21-15-07-41_6.bag
7 1-mpWxVPT9ZSw6NlSWBrO4--GxM61iZzf husky4_lidar_2020-02-21-15-08-15_7.bag
8 1yyJbbg07RDYDuvVxHfWOIbk2QAafMbhx husky4_lidar_2020-02-21-15-08-49_8.bag
9 1-mpWxVPT9ZSw6NlSWBrO4--GxM61iZzf husky4_lidar_2020-02-21-15-09-24_9.bag
10 1ApaeK0TqTiivK8pBCSACJm2BJ1_oVxsx husky4_lidar_2020-02-21-15-09-58_10.bag
11 1BC1WnKxB1Io5dzi-3XWuS87btWqNHurU husky4_lidar_2020-02-21-15-10-33_11.bag
12 1BC1WnKxB1Io5dzi-3XWuS87btWqNHurU husky4_lidar_2020-02-21-15-11-07_12.bag
13 1WlqIZdEuogJBYHwHEfRNXXoPRtctNHox husky4_lidar_2020-02-21-15-11-41_13.bag
14 1C1-fnR2-YXaTVAFSo0fITqHWqctPBAlV husky4_lidar_2020-02-21-15-12-15_14.bag
15 1-mpWxVPT9ZSw6NlSWBrO4--GxM61iZzf husky4_lidar_2020-02-21-15-12-50_15.bag
16 1C1-fnR2-YXaTVAFSo0fITqHWqctPBAlV husky4_lidar_2020-02-21-15-13-24_16.bag
17 1BC1WnKxB1Io5dzi-3XWuS87btWqNHurU husky4_lidar_2020-02-21-15-13-58_17.bag
18 1xbiW4blBOBUErnYP2qky-phlN4LY8PWF husky4_lidar_2020-02-21-15-14-32_18.bag
19 1C1-fnR2-YXaTVAFSo0fITqHWqctPBAlV husky4_lidar_2020-02-21-15-15-07_19.bag
20 1xbiW4blBOBUErnYP2qky-phlN4LY8PWF husky4_lidar_2020-02-21-15-15-41_20.bag
21 1C1-fnR2-YXaTVAFSo0fITqHWqctPBAlV husky4_lidar_2020-02-21-15-16-16_21.bag
22 1FI0rdgDpeT7n6e58jD_NotZrpvImY3L4 husky4_lidar_2020-02-21-15-16-50_22.bag
23 1WlqIZdEuogJBYHwHEfRNXXoPRtctNHox husky4_lidar_2020-02-21-15-17-24_23.bag
24 1WlqIZdEuogJBYHwHEfRNXXoPRtctNHox husky4_lidar_2020-02-21-15-17-58_24.bag
25 1BC1WnKxB1Io5dzi-3XWuS87btWqNHurU husky4_lidar_2020-02-21-15-18-32_25.bag
26 1hjuXeZde4ZvO45oFRlLlAo2OBphXv49S husky4_lidar_2020-02-21-15-19-06_26.bag
27 1ApaeK0TqTiivK8pBCSACJm2BJ1_oVxsx husky4_lidar_2020-02-21-15-19-40_27.bag
28 1ERDReBogWHqAtFzuYPcN2YzW6iBG-1WH husky4_lidar_2020-02-21-15-20-14_28.bag
29 1ApaeK0TqTiivK8pBCSACJm2BJ1_oVxsx husky4_lidar_2020-02-21-15-20-48_29.bag
30 1hjuXeZde4ZvO45oFRlLlAo2OBphXv49S husky4_lidar_2020-02-21-15-21-22_30.bag
31 1ERDReBogWHqAtFzuYPcN2YzW6iBG-1WH husky4_lidar_2020-02-21-15-21-56_31.bag
32 1hjuXeZde4ZvO45oFRlLlAo2OBphXv49S husky4_lidar_2020-02-21-15-22-30_32.bag
33 1xbiW4blBOBUErnYP2qky-phlN4LY8PWF husky4_lidar_2020-02-21-15-23-04_33.bag
34 1471SYNxOeWAi0aRorBS4_uB4DZCIMfrB husky4_lidar_2020-02-21-15-23-38_34.bag
35 1471SYNxOeWAi0aRorBS4_uB4DZCIMfrB husky4_lidar_2020-02-21-15-24-12_35.bag
36 1yyJbbg07RDYDuvVxHfWOIbk2QAafMbhx husky4_lidar_2020-02-21-15-24-46_36.bag
37 1ERDReBogWHqAtFzuYPcN2YzW6iBG-1WH husky4_lidar_2020-02-21-15-25-21_37.bag
38 1471SYNxOeWAi0aRorBS4_uB4DZCIMfrB husky4_lidar_2020-02-21-15-25-55_38.bag
39 1qfTBEmnSAdi_mfb-tb3Tny9BWhB9lVHq husky4_lidar_2020-02-21-15-26-29_39.bag
40 1CxECXg3FfmjmzjyP1Vz54k1CaPvNxUDO husky4_lidar_2020-02-21-15-27-03_40.bag
41 1K9AZnCk7bEXoPEQ5XRRaypZRXjvZvs14 husky4_lidar_2020-02-21-15-27-37_41.bag
42 1CxECXg3FfmjmzjyP1Vz54k1CaPvNxUDO husky4_lidar_2020-02-21-15-28-11_42.bag
43 1C3-Sd0QeFPOmU0w13LUpFmV_d95FhyQS husky4_lidar_2020-02-21-15-28-45_43.bag
44 1Sg_wNj_50Ydkhuy0JvRf9FHadFO5Q5jT husky4_lidar_2020-02-21-15-29-19_44.bag
45 1FI0rdgDpeT7n6e58jD_NotZrpvImY3L4 husky4_lidar_2020-02-21-15-29-53_45.bag
46 1C3-Sd0QeFPOmU0w13LUpFmV_d95FhyQS husky4_lidar_2020-02-21-15-30-28_46.bag
47 1qfTBEmnSAdi_mfb-tb3Tny9BWhB9lVHq husky4_lidar_2020-02-21-15-31-02_47.bag
48 1JEqX10Tt0bcwC7GYAxefBPRGFfw_v0rh husky4_lidar_2020-02-21-15-31-36_48.bag
49 1TOVeLgdn78gsnMgkbbnzYNvoQ6OekTZA husky4_lidar_2020-02-21-15-32-11_49.bag
50 1K9AZnCk7bEXoPEQ5XRRaypZRXjvZvs14 husky4_lidar_2020-02-21-15-32-45_50.bag
51 1TOVeLgdn78gsnMgkbbnzYNvoQ6OekTZA husky4_lidar_2020-02-21-15-33-19_51.bag
52 1ijlr6jWEQBMkf3L6GQ_HgP2wDgEoIpxj husky4_lidar_2020-02-21-15-33-54_52.bag
53 1Sg_wNj_50Ydkhuy0JvRf9FHadFO5Q5jT husky4_lidar_2020-02-21-15-34-28_53.bag
54 1ijlr6jWEQBMkf3L6GQ_HgP2wDgEoIpxj husky4_lidar_2020-02-21-15-35-02_54.bag
55 1JEqX10Tt0bcwC7GYAxefBPRGFfw_v0rh husky4_lidar_2020-02-21-15-35-37_55.bag
56 1JEqX10Tt0bcwC7GYAxefBPRGFfw_v0rh husky4_lidar_2020-02-21-15-36-11_56.bag
57 1CxECXg3FfmjmzjyP1Vz54k1CaPvNxUDO husky4_lidar_2020-02-21-15-36-45_57.bag
58 1qfTBEmnSAdi_mfb-tb3Tny9BWhB9lVHq husky4_lidar_2020-02-21-15-37-20_58.bag
59 1K9AZnCk7bEXoPEQ5XRRaypZRXjvZvs14 husky4_lidar_2020-02-21-15-37-54_59.bag
60 1FI0rdgDpeT7n6e58jD_NotZrpvImY3L4 husky4_lidar_2020-02-21-15-38-28_60.bag
61 1TOVeLgdn78gsnMgkbbnzYNvoQ6OekTZA husky4_lidar_2020-02-21-15-39-02_61.bag
62 1C3-Sd0QeFPOmU0w13LUpFmV_d95FhyQS husky4_lidar_2020-02-21-15-39-36_62.bag
63 1Sg_wNj_50Ydkhuy0JvRf9FHadFO5Q5jT husky4_lidar_2020-02-21-15-40-10_63.bag
64 1GSrU6-Edc8sbHJ0nxtNC_UuXKCUVbrSQ husky4_lidar_2020-02-21-15-40-44_64.bag
65 1GSrU6-Edc8sbHJ0nxtNC_UuXKCUVbrSQ husky4_lidar_2020-02-21-15-41-17_65.bag
66 1ijlr6jWEQBMkf3L6GQ_HgP2wDgEoIpxj husky4_lidar_2020-02-21-15-41-51_66.bag
67 1GSrU6-Edc8sbHJ0nxtNC_UuXKCUVbrSQ husky4_lidar_2020-02-21-15-42-25_67.bag
LIST
echo "dataset C (partial: first $N lidar bags) in $OUT"; du -sh $OUT
