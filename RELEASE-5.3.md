# 5.3 - The Advanced Physics Update!

hey guys!! this one's a pretty big update 😛

i've been working on making the animator way less annoying to use, while giving you a lot more control over the physical animation itself. also made quite a few changes to the playroom!

## Animator rework
- new joint-based animation system!! instead of having to constantly add pose, physics and muscle keys, you can now choose which individual parts of the character are animated and which ones are simulated.
- added the new POSE and PHYS tools. orange/yellow dots are pose-controlled joints, crimson red dots are physics-controlled joints.
- moving a character part at the current timeline position automatically records its pose.
- released parts behave like a passive ragdoll by default, retaining the native physics and damping.
- you can add behaviours to the timeline and let the released parts react while the posed parts follow your animation.
- added physics trajectories! you can make a physical joint follow a path through forces instead of just teleporting it along a line.
- trajectories have editable sections for making curves, their own duration on the timeline, and adjustable speed and force. hold the trajectory bar to configure them.
- added FBX animation importing for Mixamo-style humanoid animations.
- older animation tracks still have their legacy evaluator for compatibility.

## Characters & physics
- fighters now have physical kicks using animation-driven muscle targets and physical contacts, with new combat motion channels.
- fixed the get-up animations being sped up! they now use their original FBX playback durations.
- before the get-up animation starts, the muscles try to bring the character towards its starting pose. if the character can't quite align, the transition falls back to smooth blending instead of getting stuck.
- reworked Modern Fred's collision fit and removed the constant collider repositioning that was interfering with dragging and physical interaction.
- classic Fred is still the default character. Modern Fred's collision fit is improved, but isn't 100% perfect yet.

## Playroom
- the banana peel is now an actual modeled banana peel lol. stepping on it can make a moving foot slip through physical impulses.
- added a modeled hollow traffic cone (yes, you can put it on Fred's head).
- added a new Vehicles category! the taxi and police cruiser are now there, alongside two new variants (Civic sedan and Utility wagon).
- added experimental car destruction!! impacts can crumple the car mesh and alter the nearby collision sections. it's a localized deformation system for now, not a full soft-body vehicle simulation.

## Visuals
- improved the vignette: a brighter middle and darker corners.

## Builds
- Android ARM64 / ARM32, Windows AVX / NoAVX and Linux x64 are available.
- the app version is now 5.3, not just the release title.
- all five export jobs passed using the existing V4 native binaries.
- iOS is not included in this release for now.
- the new physics tools, vehicle damage and kicks are still experimental and need more hands-on playtesting. feel free to report weird stuff!

thanks for playing phoria!! :D

**PC:** extract the whole ZIP (or Linux tar.gz) before running the game.  
**Android:** pick the APK that matches your device's architecture.
