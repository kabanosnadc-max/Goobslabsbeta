# GoobTest

Gorilla-style VR movement test for Meta Quest, made with Godot 4.7.2.

## Install
1. Turn on developer mode for your headset (Meta Horizon phone app).
2. Sideload `GoobTest.apk` with SideQuest, or run `adb install -r GoobTest.apk`.
3. On the headset open Library, filter to Unknown Sources, and start GoobTest.

## Controls
- Push against floors, walls, the stump or the trunk with your hands to move and climb.
- Let go while pushing fast to jump.
- Right stick left/right: snap turn.
- B or Y: back to the start.

## Tuning (top of player.gd)
`ARM_REACH`, `JUMP_BOOST`, `MAX_SPEED`, `SLIP`, `GRAVITY`.

## Building
Push to GitHub and the Actions workflow builds the APK (find it under the run's artifacts),
or run `bash build.sh` on Linux.
`goobtest.keystore` is a throwaway test key (password `android`). Don't use it for a store release.

## Credits
Goob model: base body "Gorilla tag fangame playermodel" (Sketchfab), CC BY 4.0. Textures by the game author.
OpenXR loader: The Khronos Group (Apache-2.0 / MIT).


## GoobLabs update
- The supplied `GoobsLabfinal.glb` laboratory scene is included as `assets/goobslabsfinal.glb` and loaded as the main environment.
- A player-model loading preview is shown during startup.
- Press the left controller menu button to open/close the floating VR control panel. Point the left controller at a panel button and press the left trigger to select it.
- Menu tabs: Overview, Settings, Customization, Servers and Mod Menu.
- Settings and customization currently provide local UI controls. Server discovery and external mod loading are placeholders because this project does not include a multiplayer backend or mod-loader implementation.
- The previous test-map mirror frame is not part of the new laboratory GLB; the existing mirrored avatar logic remains in the project.

The source project was updated, but an APK export still needs Godot 4.7.2, Android export templates, Java 17 and Android build-tools. Run `bash build.sh` on a configured Linux machine, or push the project to GitHub and run the included Actions workflow.
