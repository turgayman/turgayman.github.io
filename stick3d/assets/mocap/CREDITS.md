# Motion capture

The data used in this project was obtained from mocap.cs.cmu.edu.
The database was created with funding from NSF EIA-0196217.

The CMU Graphics Lab Motion Capture Database is free for use in research and commercial
projects worldwide. BVH conversions of the database by Bruce Hahne (cgspeed), taken from
github.com/una-dinosauria/cmu-mocap.

`clips.bin` / `clips.json` are built from these takes by `tools/mocap_build.py`
(cut, turned to face forward, retargeted onto the game's stick body, resampled to 60 fps).
Takes used: 13_17, 16_15, 16_35, 02_07, 87_03, 88_06, 90_05, 90_16, 90_18, 118_01,
135_04, 135_07, 135_09, 135_11, 140_01, 140_08, 144_20.
