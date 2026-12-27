# Quest Game

A VR game for Meta Quest 3, running on the headset itself with no PC. You are a monster hunting gorillas in a creepy lab. Early version: the robot, arm-swing movement, and gorillas you can catch, throw and smack. See [GAME_PLAN.md](GAME_PLAN.md).

- Engine: Godot 4.8
- Starting point: [Godot XR Template](https://github.com/GodotVR/godot-xr-template)
- Third-party work and licences: [CREDITS.md](CREDITS.md)

## Build

Needs Godot 4.8 with its Android export templates, a Java 17 JDK and the Android SDK. In Godot, choose Project > Install Android Build Template, then export the "Android Quest" preset.

Private files: [vault](https://github.com/dassey/private/tree/main/projects/quest-game) (owner only). Restore with `./vault.sh pull`.
