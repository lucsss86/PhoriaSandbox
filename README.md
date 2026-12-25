<div align="center">

<img src="assets/delirium-icon.png" width="100" alt="Delirium logo">

# Phoria:Sandbox - Delirium Sandbox

**Originally made by PVCPC, improved and ported to android by r_4d** See [NOTICE](NOTICE) for project attribution. IF USING THE CODE, CREDIT R_4D OR THE GITHUB. 

**A little sandbox about physics, Euphoria ragdolls, and random bs.**

A lightweight Godot playground powered by **Open Delirium++** — our modified native Delirium 0.9.3 SDK. 

so,to resume it! - It is a source accurate recreation of the iconic and fun.. Euphoria Dynamic Motion Synthesis, from the GTA IV gameplay, but with stand-in numbers and no need for the game, integrated into a sandbox to play around!

[Explore the SDK](https://github.com/lucsss86/Open-Delirium-PlusPlus) · [Upstream Delirium](https://github.com/PVCPC/delirium-physics) · [Controls](#getting-started) · [My story](#how-did-i-even-get-here)

</div>

Ever wanted to build a ridiculous contraption, throw a ragdoll at it, watch it try to save itself, and then make the ragdoll skate? Yeah. Me too.

This started as a physics experiment and somehow became a whole game. Delirium Sandbox is a place to mess around with active ragdolls, physical animation, AI, little worlds and a bunch of ideas that probably should've stayed experiments. The goal is to keep it fun, lightweight and genuinely physical — not just a floppy body with an upright spring pretending to be Euphoria.

## The good stuff

### Upgraded Playroom & Physical Homer

<!-- showcase:fred -->

![fred gameplay](docs/showcase/fred.gif)

[MP4 clip](docs/showcase/fred.mp4)


The classic playroom. Push, pull, throw, grab, freeze and experiment with native balance, stepping, bracing, recovery and reactions. Spawn different bodies, tune their behavior, and see how they handle the exact same situation differently.

**Meet Fred.** Toggle the model in either spawnmenu(in the models category) and new Homers use the periwinkle-blue Fred model. Teams can recolor him; underneath the skin, the same 21-body physical rig is doing the work.

### Player Sandbox

<!-- showcase:player -->

![player gameplay](docs/showcase/player.gif)

[MP4 clip](docs/showcase/player.mp4)


Actually be the ragdoll. Explore with first- or third-person cameras, run, jump, climb, drive, aim, use the physgun and tools, or dive straight into trouble. Shot reactions can coexist with physical movement and aiming, rather than automatically taking all your controls away. Get-up, active ragdoll, held poses and the dolphin dive give you more ways to play with physics.

There is a proper healthbar, expressive Homer icons, damage, persistent dismemberment and a death screen that is a little too judgmental. **You Ragdolled..**

### AI Homers, Freds & monsters

<!-- showcase:ai -->

![ai gameplay](docs/showcase/ai.gif)

[MP4 clip](docs/showcase/ai.mp4)


Make teams fight, give them physically attached weapons, or let smart NPCs hang out in the city. Fighters, swordsmen, lancers, sheriffs, ninjas and other roles have their own combat decisions. NPCs can react to threats, surrender, flee, interact and use vehicles.

Mutated and Distorted Homers bring randomized bodies and relentless combat into the mix. There are spiders, native animal experiments and a body-part editor for adding or spawning physical appendages. Not all of those appendages are part of the native balance solver yet — we're still experimenting.

### Animator

<!-- showcase:animator -->

![animator gameplay](docs/showcase/animator.gif)

[MP4 clip](docs/showcase/animator.mp4)


Make a pose. Add a key. Let physics take over. Add a muscular key and make the body try to reach it while gravity and contact are still doing their thing.

- Pose keys, **Physics Here** intervals and PSAnimateStable muscular keys.
- Blue previous-pose and red next-pose onion skins.
- Limb-shaped selection and joint hierarchy markers.
- Recorded physics playback; edits keep the earlier recorded frames and re-simulate the affected suffix.

It's a physical animation playground as much as it is a sandbox.

### Map Maker & contraptions

<!-- showcase:map -->

![map gameplay](docs/showcase/map.gif)

[MP4 clip](docs/showcase/map.mp4)


Build a little test chamber or an entire ridiculous obstacle course. Resize geometry, position ramps and platforms, add motion, weld parts, save maps and experiment with the complex-mechanism tools, wiring and sensors. Then let your creations meet a Homer. For science, obviously.

### Skate 3 mode

Yes. A skate mode in a ragdoll sandbox.

An experimental native Skate 3-inspired reconstruction path with skating, off-board movement, tricks, scoring, skate parks, Hall of Meat-style damage feedback and original-style HUD work. It is a separate mode with its own backend; availability depends on the platform and required compatible assets. The Linux showcase build does not include a working native skate backend, so there is no fake skating clip here.

This is a fan experiment, not an official Skate 3 release or a replacement for the retail game. But! it uses the native rust skate 3 gameplay from delirium(with my skate 3 files) compiled for android and windows too.

### More little things

Compact and expanded spawnmenus, adjustable touch layouts, customizable PC controls, settings, different maps, props, weapons, first-person arms, local LAN hosting and multiplayer experiments. The project targets PC and Android with a Godot GL Compatibility renderer and mobile-conscious optimizations. Platform and multiplayer feature parity are still work in progress.

## Wait, what is Open Delirium++?

[**Open Delirium++**](https://github.com/lucsss86/Open-Delirium-PlusPlus) is the native SDK project that powers this sandbox. It builds on PVCPC's Rust-based [Delirium 0.9.3](https://github.com/PVCPC/delirium-physics), but instead with a standalone/no-game work.

**No-game** means that.. 
- you wont need a separate game(Such as GTA IV or Skate 3) to run it, which the original delirium needed. This eases up alot of the game size, because it already has the needed binaries approximated and included into the files!
- (you dont need to download anything else..)

Delirium already provided the important part: active ragdolls, physical muscles, constraints, collisions and native reactions.. basically all of euphoria. Our work adds integration, exposes more controls, adds some new stuff that makes it even more euphoria, and extends that foundation for interactive experiments.

| Layer | Upstream Delirium | Open Delirium++ / Sandbox additions |
| --- | --- | --- |
| Physics | Native articulated bodies and behavior tasks | Standalone SDK integration, more host-facing behavior controls |
| Balance and reactions | Native balance, stepping and reactions | Footing-aware handoff, optional BodyTurn, hazard and protection coordination |
| Physical animation | Native muscle/behavior foundation | PSAnimateStable ownership modes, muscular keyframes and recorded simulation |
| Bodies | Native humanoid and animal functionality | Additional profile/task exposure, experimental appendage drives and tools |
| Game host | Original engine/demo integration | Godot playground, player controls, AI, editors and multiple experimental modes |

This isn't the original proprietary NaturalMotion Euphoria source code, nor a claim of perfect GTA IV or RDR2 parity. It's a project inspired by dynamic motion synthesis, with a real native solver at its core.


## Getting started

Open `project.godot` in a compatible Godot 4.x editor and run the project. Development captures use Godot 4.7.2 with the bundled native extension. Choose a platform with the appropriate native libraries; a missing backend is not silently replaced with a fake solver. Some modes require additional compatible data.

**PC:** WASD to move, mouse to look, Q for spawnmenu, Tab for weapons, B for gestures, F to get up, G/T for ragdoll modes, V to dive, F2 to release the mouse. Main Menu → Settings → PC Bindings lets you change your controls. Touch controls have their own editable layout.

This is an active development project. Android performance and multiplayer behavior vary by device/build; things can break. If they do, that is part of the experiment, not a feature. Probably.

## Credits & licenses

- **PVCPC** — upstream Delirium and the original native physics/behavior engine.
- **ronokopl** — standalone/no-game work in the Delirium lineage.
- **iamthedrag** — creator of the [Godot Advanced Locomotion System](https://iamthedrag.itch.io/godot-advanced-locomotion-system) port used as the basis of the Player Sandbox locomotion system.
- **NaturalMotion** — Euphoria and dynamic motion synthesis, the inspiration for all of this.
- Godot, Rust and the open-source tools that make the project possible.
- Skate 3 belongs to its respective rights holders. This project is not affiliated with EA or NaturalMotion.

See [LICENSE](LICENSE) (GPL v3) and the [SDK's credits and data provenance](https://github.com/lucsss86/Open-Delirium-PlusPlus). Third-party reference assets and game data have their own rights and requirements; the code license does not grant rights to redistribute proprietary assets.

## How did I even get here?

Hey! I'm 15, turning 16 next year, and I'm a huge fan of Euphoria dynamic motion synthesis.

It all started when I tried making **NerveLab**, a recreation of Euphoria using deep reinforcement learning(didnt go quite well,became pretty sloppy..). I wanted to understand why these ragdolls felt like actual little people trying not to fall over, instead of just bodies waiting to hit the ground.

Then came **PhysHavoc**. After that I started messing around with Morpheme Connect 3.6.2 and the Euphoria runtime, learning more about how the behaviors work. I uploaded **Euphorix** to my YouTube channel, **r_4d**, and kept experimenting.

Eventually I found Delirium, started improving it, exposing more of its behaviors and bringing it into Godot. Somewhere along the way, a physics recreation turned into this full, lightweight sandbox with its own modes, tools, characters and pretty much anything I could think of adding.

I'm still learning. There's a lot I want to improve, and probably a lot of very strange things I'll end up adding. But I just really like making physical characters feel alive.

And, well... that's Delirium Sandbox. Have fun making Homers do things they probably shouldn't.
