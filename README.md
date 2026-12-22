# Stasis Agent

A third-person stealth-action shooter about bending time. You play Nocturne, an agent who can stop time mid-dive, mark targets and drop them all in one motion, or slip past and silently drop guards before anyone knows he is there. The game is a story campaign of four missions.

Made in [Godot 4.8](https://godotengine.org/).

## Missions

1. **Mission 01: Penthouse.** Start in a back alley at the foot of the tower, slip past the guards in the loading yard, and ride a freight lift up the outside of the building to the sky dock. From there, infiltrate the gala and climb the tower floor by floor: the ballroom, a grand staircase to the gallery, a stairwell to the conservatory (with guarded mezzanine walkways above), and a last stair to the Host's Study. Steal the ledger and get out across the skybridge to the helipad.
2. **Mission 02: Ashen Citadel.** Sneak into a fortress-monastery at dusk. Stay unseen, or the bells ring and the gates drop.
3. **Mission 03: Meridian Skyline.** Cross eleven rooftops at dawn to reach a helipad. Time leap the gaps or use the boards, ladders and fire escapes.
4. **Mission 04: The Hollow Tomb.** Follow a dirt road across a moonlit field to a lone mausoleum and take its stair down into a vast buried tomb. Fight the Syndicate's dig crews and the dead they woke, then face the Hollow Warden in the pit. Its fireballs bounce one to four times before they explode, and the blast circle only shows on the bounce before the last. If you fall in the pit, you restart at its door.

## Gameplay

- **Stealth.** In the story missions, guards start out unaware. They spot you by sight and hear your footsteps when you walk or sprint near them (sprinting is louder). Crouching makes you silent and harder to see. A guard who hears something turns to look, and if he sees you he raises the alarm. A small tag above your weapon shows when your footsteps can be heard.
- **Ammo.** Ammo is limited. Downed guards drop ammo boxes; walk over one to refill the gun in your hand.
- **Suppressed pistol.** Every level starts you with the 92FS-SD suppressed pistol. Guards never hear its shots, and a guard killed with it drops silently. A guard you wound but don't kill will still raise the alarm, so aim for the head.
- **Time Leap.** Stop time and dive, firing while you fly.
- **Mark & Execute.** Tag enemies, then take them all out at once.
- **Dead-Eye Focus.** Hold to slow time and line up shots.
- **Kinetic Takedown.** Get close and press E to drop an enemy in one strike.
- **Phantom Stride.** A fast tactical sprint.
- **Loadout.** Before every mission you pick a sidearm and a longarm (or leave the longarm slot empty) while the briefing plays. Each gun takes a muzzle, magazine, sight, handling part and finish, and the bars show what each part changes. Your choice is remembered. If you die, R puts you straight back in with the same guns and L lets you change them first.
- **Weapons.** You carry two guns, a sidearm and a longarm, and can swap them for others you find along the way:

  | Gun | Type |
  | --- | --- |
  | 92FS-SD | Suppressed 9mm pistol |
  | VX-9 SMG | Full-auto submachine gun (loud) |
  | M590 Breacher 12G | 12-gauge riot shotgun |
  | Blackhawk .50 Magnum | .50-calibre hand cannon |
  | SR-25 Valkyrie DMR | Marksman rifle |
  | Vanta Coil Carbine | 3-round-burst rail carbine |

  Walk up to a gun and it lights up with an outline and an **E** prompt; press E to pick it up or swap it for the gun in your hand. Ammo is limited, so grab what enemies drop.
- **Melee.** Pistol whips, hooks and rifle-butt strikes.
- **Gun handling.** Nocturne aims a pistol with both hands, arms out in front. Rifles, SMGs and shotguns are raised with the stock in his shoulder and his cheek on it. While crouched he holds the gun in close to his chest.
- **Cover and crouch.** Press Q next to a low wall or piece of furniture to take cover. He crouches just deep enough to keep his head below the top edge, all the way down to a kneeling huddle behind knee-high cover. Aim to rise up and shoot over it. Crouching is slower but silent, and your aim is steadier and your recoil lighter while crouched.
- **Enemies.** Riflemen, breachers, grenadiers, marksmen and armoured juggernauts. They notice you, call for help and move in instead of all appearing at once.
- **Camera and HUD.** The camera orbits freely around Nocturne; he only turns when you aim or move. The HUD stays out of the way: a health dial and your gun and ammo in the bottom-left corner, and a small T-shaped crosshair. The objective only appears when you press Tab, then fades. Everything else is in the pause menu.

## Controls

| Key | Action |
| --- | --- |
| WASD | Move |
| Shift | Sprint |
| Left mouse | Fire |
| Right mouse | Aim down sights |
| R | Reload |
| Middle mouse | Swap shoulder (left / right) |
| Space | Time leap: stop time, then dive |
| X (hold) | Dead-eye focus |
| Alt | Mark target |
| Ctrl | Execute marked targets |
| E | Melee strike / takedown, or pick up the gun you are standing at |
| Q | Take / leave cover |
| C | Crouch (silent movement) |
| 1–2 / mouse wheel | Switch gun slot |
| Tab | Show the objective for a few seconds |
| Esc | Pause menu |
| F5 | Quick save |

Press **Esc** in a mission to pause. The pause menu lets you resume, save, view the controls and change settings, quit to the main menu, or quit the game. Mouse sensitivity, volume, field of view and invert-Y can be changed there or from **Controls** in the main menu.

## Running the game

1. Install [Godot 4.8](https://godotengine.org/download) (the standard version, not .NET).
2. Clone this repository:
   ```
   git clone https://github.com/SeanHazley/Stasis-Agent.git
   ```
3. Open Godot, choose **Import**, and select the `project.godot` file in the cloned folder.
4. Press **F5** (or the Play button) to run.

The first time it opens, Godot imports the textures and sounds, which takes a moment.

## Project layout

| Folder | Contents |
| --- | --- |
| `scenes/` | The main scene plus the player, enemy and portrait scenes |
| `scripts/` | All game code: player, enemies, menus, HUD, levels and story missions |
| `shaders/` | Visual effects: the stasis colour grade, enemy outlines, floors |
| `assets/` | Fonts, character portraits and sound effects |
| `tests/` | Automated probes that play through levels and check the results |
| `addons/godot_ai/` | The Godot AI editor plugin (MIT licence), a development tool and not part of the game |

## Tests

The `tests/` folder holds scripts that drive the game automatically and report pass or fail. For example, this plays through Mission 03 and saves screenshots:

```
godot --path . --resolution 1280x720 -s tests/rooftops_probe.gd -- screenshots
```

`tomb_probe.gd` checks Mission 04 in parts: add `layout`, `walk`, `balls`, `boss`, `looks`, `zombies`, `lone` or `retry` after the output folder. `stealth_probe.gd` checks the stealth rules (silent crouching, heard footsteps, the suppressed pistol, gun pickups). `pose_probe.gd` photographs Nocturne aiming each gun and checks that his head stays below the edge of low cover; pass a cover height in metres after the output folder (for example `-- screenshots 1.2`). `hud_cam_probe.gd` checks the HUD, the free camera and the pause menu, and `enemy_lookbook_probe.gd` takes close-up shots of every enemy type. `combat_probe.gd` and `style_probe.gd` can run without a window by adding `--headless`. Some probes play the story missions and can overwrite your save file, so back it up first.

## Credits

The sound effects were made with [ElevenLabs](https://elevenlabs.io/) Sound Effects.
