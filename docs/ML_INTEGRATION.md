# ML integration boundary

The live preview passes its existing Qt Multimedia video sink to
`backend/pose_pipeline.py` only while its camera and monitoring session are active.
The sampler reads the latest frame up to five times per second. An owned image
crosses the thread boundary. RGB packing and MediaPipe VIDEO inference run on
one worker. Session generations discard late results and reset tracking on resume.

The worker retains all 33 normalized landmarks (x, y, z, visibility and presence)
for the current inference. QML receives only normalized x/y drawing coordinates
or null for unreliable points. The overlay uses the displayed video rectangle
and shares the preview's mirror transform. Hiding it does not disable inference.

`models/pose_landmarker_full.task` is the only model used at this stage.
Posture classes, confidence, correction events and personal calibration require a
later integration. Camera frames are neither stored nor transmitted.
