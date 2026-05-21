# Camera Subsystem Specification — Game Field View


## 1. Input → Camera Translation (LookAtTranslator)

Translates raw input messages into camera commands.

### 1.1 Scroll Modes

| Mode | Trigger | Description |
|---|---|---|
| `SCROLL_KEY` | Arrow keys | Directional scroll via keyboard |
| `SCROLL_RMB` | Right mouse button hold+drag | Drag-to-scroll |
| `SCROLL_SCREENEDGE` | Mouse at screen edge | Auto-scroll at edge, mouse pointer should change to arrow near the screen edge |
| `SCROLL_NONE` | — | No scrolling |

### 1.2 Input Actions

| Input | Camera Response |
|---|---|
| Arrow keys | Scroll in direction |
| RMB hold + drag | Scroll by offset from anchor point |
| MMB hold + drag | Rotate camera yaw |
| MMB click | Reset camera to defaults (angle, pitch, zoom, pivot) |
| Mouse wheel | Zoom in/out |
| Ctrl+F1..F8 | Save camera bookmark |
| F1..F8 | Restore camera bookmark |

### 1.3 Scroll Speed Calculation


## 2. Camera Configuration (GlobalData INI)

Key camera-related INI fields parsed in `GlobalData.cpp`:

| Field | Type | Default | Description |
|---|---|---|---|
| `CameraPitch` | `Real` (degrees) | INI-defined | Default camera pitch |
| `CameraYaw` | `Real` (degrees) | INI-defined | Default camera yaw |
| `MaxCameraHeight` | `Real` | INI-defined | Maximum camera altitude |
| `MinCameraHeight` | `Real` | INI-defined | Minimum camera altitude |
| `ViewportHeightScale` | `Real` [0..1] | INI-defined | World viewport height fraction (for control bar) |
| `HorizontalScrollSpeedFactor` | `Real` | INI-defined | Base scroll speed (X) |
| `VerticalScrollSpeedFactor` | `Real` | INI-defined | Base scroll speed (Y) |
| `KeyboardScrollFactor` | `Real` | INI-defined | Keyboard scroll speed multiplier |
| `ScrollAmountCutoff` | `Real` | INI-defined | Height adjustment cutoff speed |
| `CameraAdjustSpeed` | `Real` | INI-defined | Auto-height adjustment rate |
| `EnforceMaxCameraHeight` | `Bool` | INI-defined | Clamp height while scrolling |
| `ShakeSubtleIntensity` | `Real` | INI-defined | Subtle shake intensity |
| `ShakeNormalIntensity` | `Real` | INI-defined | Normal shake intensity |
| `ShakeStrongIntensity` | `Real` | INI-defined | Strong shake intensity |
| `ShakeSevereIntensity` | `Real` | INI-defined | Severe shake intensity |
| `ShakeCineExtremeIntensity` | `Real` | INI-defined | Cinematic extreme shake |
| `ShakeCineInsaneIntensity` | `Real` | INI-defined | Cinematic insane shake |
| `MaxShakeIntensity` | `Real` | INI-defined | Maximum shake clamp |
| `MaxShakeRange` | `Real` | INI-defined | Maximum shake radius |
| `CameraAudibleRadius` | `Real` | INI-defined | Audio hearing radius from camera |
| `DisableCameraMovement` | `Bool` | INI-defined | Disable all camera movement |
| `SaveCameraInReplay` | `Bool` | false | Save camera in replay |
| `UseCameraInReplay` | `Bool` | INI-defined | Use saved camera in replay |



## 8. Script Actions (Camera Control)

Possible script actions

| Script Action | View Method |
|---|---|
| `CameraLookAt` | `lookAt(pos)` |
| `CameraMoveTo` | `moveCameraTo(pos, frames, shutter, orient)` |
| `CameraMoveAlongPath` | `moveCameraAlongWaypointPath(way, frames, shutter, orient)` |
| `CameraZoom` | `zoomCamera(finalZoom, ms)` |
| `CameraPitch` | `pitchCamera(finalPitch, ms)` |
| `CameraRotate` | `rotateCamera(rotations, frames)` |
| `CameraRotateToward` | `rotateCameraTowardObject(id, ms, holdMs)` |
| `CameraShake` | `shake(epicenter, shakeType)` |
| `CameraLock` | `setCameraLock(id)` |
| `CameraViewFilter` | `setViewFilter(type)`, `setViewFilterMode(mode)` |
| `CameraFade` | `setFadeParameters(frames, direction)` |
| `CameraTimeMultiplier` | `setTimeMultiplier(multiple)` |
| `CameraModifier` | `cameraModFinalZoom()`, `cameraModFinalPitch()`, etc. |
