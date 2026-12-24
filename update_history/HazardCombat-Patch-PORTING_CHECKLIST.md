# Hazard & Combat update

- Predictive hazard avoidance enabled by default in Reactions, with speed/mass-weighted retreat or lateral evasion, compact native wall brace, and low-hazard torso curl. Deliberate tool poses and active native injury reactions retain priority.
- Sustained upright airborne recovery enabled by default, 3 seconds (adjustable 2–5), using a raw native BodyBalance request only. Existing supported upright recovery preserved; no airborne teleport or forced pose.
- Physical punch speed and impulse limits increased; ordinary contacts no longer automatically request full reactions. Exceptional contacts can request a localized native ShotTask without gunfire/audio/weapon damage. Native task duration is unchanged; only post-task lock is shortened. Forearm guard targets narrowed.
- ARM64 studio bridge rebuilt; original native solver, Euphoria and Rust Skate libraries and assets preserved.
- Offline policy/geometry/timing checks passed; Godot 4.4+ unavailable, so actual parser, gameplay, balance persistence and performance are unverified.

# Creator Studio update — implementation and validation status

- Implemented: independent Physics Here ranges, both-edge drag handles, per-part pose registration, masked native state setter, legacy animation file support, cached simulation preview, MP4/MJPEG full-duration frame capture, output copy dialog, H.264 conversion helper.
- Implemented: Map maker editor with outlined selection, move/rotate/resize drag modes, exact transform and size, mass/color/gravity, freeze/unfreeze, duplicate/delete, locked 6DOF welds, ping-pong/spin and taxi waypoint loops, target scores, sandbox damage and contact latch, fictional native reaction turret, named JSON maps/export/import, animation scene persistence.
- ARM64 bridge compile: passed. Native core libraries and original Skate library unchanged.
- Offline MP4 format fixtures: FFmpeg decoded all 3 with expected dimensions, duration, rate and frame count. These are independent Python fixtures of the layout, NOT actual Godot capture.
- Remaining: Godot 4.4 import/parser, actual Android rendering/export/permissions, simultaneous pose+physics behavior, dynamic welded collision behavior, vehicle navigation, hazard simulation, performance and UI usability. Actual runtime tests are not claimed.
- Limitations: MJPEG video-only MP4 (H.264 conversion available separately); 40 props/64 native collider sections; native proxy shapes for non-box geometry; fixed built-in base scenery; NPC state not in map files; hazards opt-in in Animator; no exact deterministic injury replay.

---

# Homer interactions update — Rust-only Skate

- Player camera: C / Camera cycles third person, head-attached first person and free camera. Camera-relative turn progresses through head, torso and body; native/animation modes retain their own owners.
- Physgun: equip Physgun; hold left mouse / HOLD to grab the centre reticle target. Release to drop. E / Rotate yaws, I / Tilt pitches (Shift reverses on desktop), mouse wheel or Near/Far adjusts distance. F / Freeze locks the selected target; G releases freeze on desktop, and a fresh grab unfreezes. Visible tool and reusable beam/bounding box. Tool pose is an IK overlay, not a separately simulated gun.
- Physical Homer Fists: hold either independent hand pad to reach and grip near contacted surfaces, props or actors. Raise held stick to pull on static anchors. Crouch button / Ctrl toggles leg flex; uncrouch to pull upward. Release the pad to release the grip. Grip is a bounded force adapter, capped at 650 N per hand, with a 0.60 m break distance; not an exact welded joint.
- Emotional AI: personality, relationship and witness-driven grief, approach, kneel, farewell, comfort, body-drag attempt and protective intercept/dive attempt. Native impacts remain authoritative; no guaranteed interception or invulnerability. Uses existing nonverbal voice system.
- Previous locomotion targets, native libraries, original assets, rendering settings and Rust Skate engine preserved. No Direct Skate reconstruction revived.
- Offline lexical/resource and arithmetic checks only. Godot parser, Android execution, pose quality, climbing and AI encounter behavior have not been verified in-engine. Run tools/check_godot_parse.sh with a suitable Godot executable and test native ARM64 on-device.

# Direct Skate Part 12 — compiled binary and upstream source recovery

**Not an independent playable engine.** The original Rust Skate session and existing game mode are retained. This update preserves Part 11's camera work and adds one recovered source handler with the actual physics-side root calculation. No RAM or behavioral parity claim.

## Part 12 delivered
- [x] Inspected the original compiled ARM64 Skate and room libraries, both of which contain the unimplemented stock-gameplay error.
- [x] Confirmed executable cross-reference to the error format in the actual Skate leaf dispatcher at `0x953fd0` / `0x953fd4` (see `tests/skate_binary_audit.json`).
- [x] Inspected the supplied original Xbox `default.xex` header. Payload is encrypted and normally compressed; code extraction was not available here. It is not included in this project archive.
- [x] Found newer upstream source, commit `2e16697797c8358d16f747a8259354ff2921041a`, with the actual `AirDismounting` handler (TU3 Begin82BB93E0, Update82BB94C0).
- [x] Ported original float32 frame capture, marker membership, persistent frame count, request bit20 and one-frame physics bit28 publication.
- [x] Ported original known-air heading and COM root calculations (TU3 82BDE7B8), including reverse-axis Gram-Schmidt and rigid inverse. The state owner must supply the canonical reckoning and COM values. Existing VMX estimate approximations remain; exact bit parity is not established.
- [x] Native host fixtures passed; Android ARM64 bridge compiled; GDScript diagnostic added but not executed here.

## Exact MotionGraph registration audit
182 / 191 types; 8,230 / 8,305 enabled records. Nine types / 75 records remain. This is source-handler coverage, not live gameplay completeness.

| Operation | Records | Missing implementation |
|---|---:|---|
| IsArmChannelPlaying | 2 | Original channel-membership rule |
| IsDropInWithoutTransition | 1 | Original drop-in transition flag/rule |
| AngleAdjustByAnimationEndLessThan | 32 | Original moving-object angle-adjust computation |
| EnterSkitchingBehaviour | 1 | Vehicle attachment lifecycle |
| SkitchingBehaviour | 1 | Physical attachment and controls |
| SkitchingPosition | 30 | Side and attachment position predicates |
| IsSkitchingWithAbsorb | 2 | Absorption predicate |
| IsSkitchShimmying | 4 | Shimmy predicate |
| SkitchShimmyingBehaviour | 2 | Shimmy lifecycle |

The older binary recognizes the skitching behavior names in its parser but contains a runtime error fallback in leaf execution; the six condition names are not found as contiguous strings, which is not conclusive on its own because optimized AArch64 comparisons can inline fragments. The matched source parser and dispatch fallback confirm no recovered implementation in the checked revisions. The newer upstream source also has no executable branch for the remaining three skitch behavior types or matching conditions. Do not register assumed implementations. The nine require further retail executable analysis or a newer verified source implementation. Original stock graph records are preserved intact.

### Reference sources
- https://github.com/SK8-ENGINE/skate-3-rust-engine/blob/2e16697797c8358d16f747a8259354ff2921041a/crates/skate-game/src/graph_host/motion_air_dismounting.rs
- https://github.com/SK8-ENGINE/skate-3-rust-engine/blob/2e16697797c8358d16f747a8259354ff2921041a/crates/skate-core/src/physics/skeleton_air_frames.rs
- https://github.com/SK8-ENGINE/skate-3-rust-engine/blob/2e16697797c8358d16f747a8259354ff2921041a/crates/skate-core/src/physics/skeleton_root.rs
- https://github.com/lucsss86/deliorium-sandbox/blob/godot-skate-092/crates/skate-host/src/graph_host/motion_execute_leaf.rs

## Independent engine gates (separate from operation-count audit)
- [ ] Authentic input processing, per-state physics execution and output publication owners (`process_input`, `state_update`, `publish`).
- [ ] Sustained live MotionGraph execution with real publications, rail discovery, tricks, off-board locomotion, board possession and wipeouts.
- [ ] External entity collision feedback and Delirium Euphoria handoff.
- [ ] Complete original camera graph, manager, shot/rig/compass, avoidance and shake-data owner integration. Part 11 ports core camera math and trajectory collision only.
- [ ] Resolve two absent literal targets: `NB_LAND_JUMPOUT_BWD_TO_RUN_FWD`, `B_NOCOMPLY_L_G`.
- [ ] Device/Godot replay parity, stability, startup and peak RSS measurements.
- [ ] Activate direct Skate gamemode and remove `libdelirium_skate.so` only after independent gameplay passes.

## Planned after the independent engine is ready (requested by user)
- [ ] Multiple skater Homers, each with independent state/animation/physics ownership.
- [ ] AI riding, off-board locomotion, tricks, interactions with player and objects, and Euphoria reactions.
- [ ] Original Skate 3 gesture selection and gesture input integration.
- [ ] Full original APT GUI and scoring runtime, beyond existing original artwork/HOM HUD.

## Part 14 — integrated directly on the supplied Part 12 archive
- [x] Added a reconstructed independent board owner: open, fixed-step controls, stock steering/push/braking kernels, full board primitive contacts, seven solved transforms and observed output. No `skate_open`, `skate_step`, or `skate_poll` in this owner. The existing native bridge library is still required.
- [x] Compiled host mirror ran 120 consecutive board ticks; 120 grounded, 4.741 m travel, 3.008 m/s peak. Godot device diagnostic available in Skate settings; not executed here.
- [x] Native-pose gameplay session overlay: trick lines, score banking, bails, timed score challenge, markers and menu; reconstructed score rules rather than retail exact values. Live skating still uses the existing Rust Session.
- [x] Camera fallback adapter using 243 decoded stock shot profiles; valid native output remains authoritative in Auto. Low/high fallback selection, shot transitions, obstacle rays, roll, sandbox orbit and camera ownership preserved. The fallback is not the complete retail CameraMan graph.
- [x] Integrated GUI menu and HUD while preserving original authored artwork, Hall of Meat and touch controls. All 24 original APT movies and related assets retained; export filters explicitly include their formats. Original bytecode is not executed by the replacement GUI.
- [x] Added asset audit and headless smoke-test source. GDScript runtime/headless test not executed (Godot unavailable).

### Still missing for full independence
- [ ] Complete real input/physical state publication owners for the attached skater, integrate direct skeleton and sustained MotionGraph into live play; offboard, rail, jump, skitch, and Euphoria external handoff on direct path.
- [ ] Nine exact stock MotionGraph operation types / 75 records unchanged from Part 12.
- [ ] Original camera manager graph, full subject publication and native shake/compass/trajectory ownership on direct path.
- [ ] Full original APT movie execution (VM, imports, display lists, native game callbacks, input, scoring and unsupported movies).
- [ ] Device replay, Android/Windows compilation and execution; retain Session until independent gameplay validated.

## Part 15 — independent attached-skater owner
- [x] A new selectable Direct Skate backend bypasses `skate_open`, `skate_poll`, `skate_step`, and `skate_mount` on its live path; keeps the original native bridge kernels, stock assets and 206-float pose publication format.
- [x] Shared stock board/skeleton solver with 26 skater bodies, 22 skeleton joints, original sampled pose, 48 skater drives, deck-relative targets, world contacts and feedback. This is a reconstructed target owner, not complete two-way rider/board coupling.
- [x] Host-native moving attached fixture: 120 ticks, 120 grounded, 4.741 m, 3.008 m/s peak, 0.088 m maximum hip error. Ollie fixture: 180 ticks, 68 airborne ticks, 1.525 m deck rise and landing. The latter drives the stock jump kernel directly, not end-to-end Flick-it input.
- [x] Gameplay wiring for push, steer, brake, experimental ollie, on-foot Delirium walking, near-board remount, session marker resets, mobile controls and Euphoria handoff. These Godot paths are implemented but not executed here.
- [x] Optional stock clip selection/blending; conservative default uses stock idle pose. Not full MotionGraph execution.
- [x] Direct-only packaging excludes `libdelirium_skate.so` and its GDExtension dependency entry, disables the reference selector, and selects direct by default. ELF dynamic dependency inspection does not show this library as a required dependency of studio/room. Runtime loading on device is not verified.
- [ ] Independent full authored attached/offboard MotionGraph execution, original push/foot placement, full two-way coupling, all flip/grind/manual/skitch/gesture paths and parity.
- [ ] 9 missing original MotionGraph types / 75 enabled records unchanged; 182/191 types, 8230/8305 records.
- [ ] Original CameraMan graph and complete original APT VM/runtime; Part 14 camera/GUI fallback retained.
- [ ] Godot import/parser check, Android startup/play, stability and performance; no new APK or Windows build. Keep dual-mode reference as rollback.

## Part 16 — original controller and physical-input publication
- [x] Port original gamepad conversion, 18-action map, controller state/timers, and riding/steering/manual/anticipation/trick-intention rules to the existing C bridge (38 intent slots, explicit presence masks).
- [x] Route direct attached-skater steering, pushing and braking through the source-derived controller. Original Session path retained. Direct F/touch grab now maps to a trigger instead of the stock left-foot push button; grab intent does not mean completed physical grab.
- [x] Port physical-input subkernels: ground/teleport timing and wheel flags, force-braking gate, ground history, prepared jump velocity, animation packet field/flag mapping. Godot adapter requires actual owner fields and exposes these to frame services; not a full live process_input owner.
- [x] Host C tests: controller fixtures and 2,400 deterministic randomized ticks; 32 wheel-mask/stance combinations and packet/math fixtures; 120 coupled riding ticks using native controller; 180-tick launch/landing fixture using native controller plus explicit stock jump kernel.
- [x] Rebuild Android ARM64 studio GDExtension; preserve original Rust Skate Session and all assets. Device smoke test source extended, not executed.
- [ ] Original platform pad-history/startup, live actor flag/threshold publication, full ProcessedPhysicsInput/state_update/publish owners and sustained authored MotionGraph execution. Direct experimental owner currently supplies actor flags=0, threshold=0.1, auto-push disabled; source arithmetic bit parity not established.
- [ ] Remaining 9 MotionGraph operation types / 75 enabled records unchanged. Original camera manager and original APT runtime unchanged from Part 14. Full flips, grinds, skitch and gesture execution remain incomplete.
- [ ] Godot import, Android play, Windows build and device performance not verified. Keep dual mode until parity is demonstrated.

Source revision for Part 16: https://github.com/lucsss86/deliorium-sandbox/tree/38e834e27d28f57033dd55a8f4134200fdc8fdcf/crates/skate-core/src/input and https://github.com/lucsss86/deliorium-sandbox/tree/38e834e27d28f57033dd55a8f4134200fdc8fdcf/crates/skate-core/src/player/input_phase . See bridge/skate_input.inc and tests/validation_092_direct_part16.txt.

## Part 17 — live gameplay publication and authored graph connection
- [x] Port numeric FilteredState category/counter update from `skate-core/src/physics/filtered_state.rs` to native input-phase opcode 4; retain exact air/stair delays, nonspecific counters, state IDs, and offboard/teleport category rules. Cached grind identity is not reconstructed.
- [x] Call the existing native state-prefix, ground-history and prepared-jump publication kernels on every direct attached tick using measured contacts, board pose and velocities. Only the static attached-state adapter is implemented; actor flags, animation packet, state-specific managers, actual stance, and dynamic services are incomplete. Prepared jump publication is diagnostic and does not replace launch ownership.
- [x] Add opt-in authored ActionGraph and strict authored MotionGraph paths to the Direct Skate settings. Pass controller and gesture intentions, partial physical publication and graph outputs into the existing solver/pose owner. Conditioned axes feed the PAT gesture recognizer. Missing physical fields and missing operations fail explicitly instead of supplying invented successful transitions.
- [x] Native host verification: 6,000 randomized filtered-state cases and explicit sequence checks; 2,400 controller ticks; 32 wheel/stance combinations; 120 coupled riding ticks and 180 coupled jump ticks with filtered state publication, actual contact observations and original solver. The jump fixture still directly invokes the launch kernel. These tests do not execute GDScript or prove authored graph replay parity.
- [x] Retain original Session backend and resources; rebuild ARM64 studio bridge. Default direct behavior unchanged apart from conditioned gestures and partial publication; authored options remain experimental.
- [ ] Complete real `process_input`, state-specific `state_update`, post-solve `publish`, animation packet feedback and every live graph input. In particular, MotionGraph may halt immediately on an unprovided field; no sustained authored graph run verified.
- [ ] Full flip, grind, manual, slide, offboard, skitch, moving-object and external-Euphoria physics ownership; standalone kernels do not constitute complete gameplay. Existing reference path preserved.
- [ ] Original operation audit remains 182/191 types, 8230/8305 enabled records. Unresolved operation guards do not count as ports; one reconstructed arm-channel predicate is a diagnostic only. Two missing animation targets unchanged.
- [ ] Full original camera and APT GUI runtime, Godot parser/startup, device play and Windows compilation remain unverified/incomplete. No APK generated. Do not remove the reference library yet.

Source: https://github.com/lucsss86/deliorium-sandbox/blob/38e834e27d28f57033dd55a8f4134200fdc8fdcf/crates/skate-core/src/physics/filtered_state.rs and the corresponding skate-host physics/controls.rs, physics/player_state/{publication,selection}.rs, graph_host/motion_gameplay_conditions.rs. Host test transcript: `tests/validation_092_direct_part17.txt`.

## Part 18 — direct trick gameplay integration
- [x] Replace Ollie-only admission with stock PAT trick names, corresponding stock clip sampling and a reconstructed angular-rate controller. Supports Ollie, Nollie, Kickflip, Heelflip, PopShuvit, FSPopShuvit, VarialKickflip, VarialHeelflip, InwardHeelflip, Hardflip, 360PopShuvit, FS360PopShuvit, 360Flip, Laserflip, 360Hardflip and 360InwardHeelflip, plus available stance-prefixed variants. Nollie uses the common launch kernel; original nose-pop mechanics are not yet exact.
- [x] Publish measured rotation and landing evidence before confirming flip trick names; keep the existing bail and score cancellation path. Native landing-quality kernel used. Restore idle blend after trick. Stock grab clip selection and proximity evidence added, not original hand-board constraint ownership.
- [x] Connect source-derived manual PID and target kernels with reconstructed truck-pivot steering; rail contact gates and native grind force/orientation kernels connected to marked park rails. Reconstructed 50-50 / boardslide admission; only aligned rail fixture verified. M/N keyboard shortcuts request manual/nose manual.
- [x] Host-native mirror validation: 16 aerial cases x 180 ticks with stock clip samples, including 14 rotation variants; two 120-tick manual cases each sustained 57 consecutive one-truck frames; 120-tick rail fixture sustained 58 consecutive real contact frames, moved 1.073 m. Actual native solver/board constraints and stock clips used for aerial tests; manual/rail fixtures do not test their authored clip paths. The host launch is explicit, not an end-to-end PAT test.
- [x] Add on-device Direct kickflip gameplay test and Godot smoke script. Both are unexecuted here. Original reference backend, native binaries and assets retained; no new Android APK or Windows build.
- [ ] Verify Godot parser/startup and full Flick-it-to-landing, offboard, manual and rail entry in actual Godot/Android. Rail fixture starts over the rail, so airborne entry is unproven. Full hand/footplants, advanced grinds, skitching, powerslides, true board grabs, body flips and full physical state manager still need integration/verification. Authored ActionGraph/MotionGraph strict execution remains experimental; original camera and APT VM not completed. Original audit stays 182/191 types and 8230/8305 records. Reconstructed coordinator is not a retail state-machine port.

See `scripts/skate_direct/trick_runtime.gd`, `attached_session.gd`, `tools/test_skate_part18_tricks.py`, `tests/validation_092_direct_part18.txt` and `tests/part18_smoke.gd`. Native kernels reused from Part 17; no native bridge rebuild was required.

## Part 19 — skitching and stock pose composition correction
- [x] Correct direct fallback clip evaluation: compose the decoded additive animation with the original `RIG_TPOSE` using native pose Add before hierarchy evaluation, including initial pose. This follows the Rust `animation_pose/authored_clips.rs` implementation at revision `38e834e27d28f57033dd55a8f4134200fdc8fdcf` and the existing authored playback tree. Previously the direct fallback collapsed limb translations; previous pelvis/board tests alone did not validate the limbs. The strict authored graph already has its own bind composition.
- [x] Reconstructed direct taxi skitch world service: discover body-local grip rails, reach with stock limb lengths, confirm solved hand proximity, apply bounded horizontal traction to the native board and skater bodies and equal/opposite impulse to the taxi. Release on button up, brake, lost grip, invalid target, excessive relative speed or dismount. Use stock left/right skitch brake cycle as a stable tow pose; original push/shimmy/absorption animation handlers are not complete.
- [x] Direct mode G/RB/mobile SKITCH; T or Skate settings test taxi spawns beside board, accelerates after grip, parks on release or after 18 m. Score label requires eight measured moving grip ticks. Camera fallback selects skitch shot. Retain reference Session unchanged. These are new host world-service implementations, not a retail skitch state-machine port.
- [x] Compiled host-native skitch mirror with stock clip and corrected rig: 120 total ticks, 86 attached, maximum grip gap 0.167 m, release observed, 1.975 m travel; simulated 1450 kg taxi anchor/reaction, not Godot VehicleBody3D. Corrected rig regression tests: riding, ollie, kickflip, heelflip, pop shuvit, 360 flip, both manuals, rail-contact fixture. See `tests/validation_092_direct_part19.txt`. Prior full aerial suite numbers are historical; not all variants retested after rig correction.
- [ ] Godot parsing/startup and live vehicle skitch, mobile controls, scoring and release need device verification. Airborne rail entry, powerslides, hand/footplants, body flips, true board grab constraints, advanced grinds and exact original skitch graph/state ownership remain unfinished. Nine original operation types unresolved (182/191 registered); original camera and APT execution remain partial. No APK or new native device binary; unchanged native solver used.

## Part 20 — predictive grind admission, powerslide forces, body-flip scalar

Source revision: `lucsss86/deliorium-sandbox@38e834e27d28f57033dd55a8f4134200fdc8fdcf`.
- [x] Port GrindAir five-point projection and contact-kind selection from `crates/skate-core/src/physics/grind_air/{prediction,selection,targets}.rs`; bake eight-frame stock parameters from `crates/skate-host/src/physics/grind_air_settings.rs`. The finite-edge rejection and multi-edge choice are independent host adapters. Native packet 33.
- [x] Feed predictive lateral assist into DirectAir; actual imported truck/deck contacts still gate admission. Connect source family-specific airborne lateral removal (`grind_contact/entry.rs`), grind-control kernel 20 and orientation kernel 19. Contact-position family classifier is a host reconstruction, not the full retail investigator. 50-50, boardslide, nose/tail slide and single-truck labels/stock clip paths are wired; not individually validated in Godot. Darkslide and full blunt/crooked/smith/feeble, retail contact manager, GrindAir angle accumulator and entry-impact checks remain incomplete.
- [x] Port `crates/skate-core/src/player/slide_state/forces.rs` angular correction and sliding force to packet 34 using the smooth-surface stock curves. DirectSlide uses measured velocity, direction, angular velocity and stock low-speed slide animations. Entry uses the rising-query rule from `input/power_sliding.rs`; the graph stop-time/exit owner is simplified. Force and angular-displacement dispatch are bounded host adapters. Full wheel material, wall ride, manual and native slide transitions are not complete.
- [x] Port scalar update from `crates/skate-core/src/air/body_flip.rs` with stock smoothing, max speed and easy-mode perfect-flip flag. Packet 35, native tests only. The spin/combined-transform owner and live board/rider inversion are NOT connected.
- [ ] Handplant complete physical support/trajectory and release; source `skate-host/src/physics/handplant` requires additional geometry and state services.
- [ ] Board grab physical joint/force ownership; previous proximity/animation check retained, not a physical board grip.
- [ ] Full MotionGraph missing operations and state services, full original camera and APT runtime.
- [ ] Run actual Godot/Android end-to-end gameplay. Native fixture success is not device verification.

Validation: `tools/test_skate_part20.py` passed 7 prediction cases, 51 slide checks, 720 flip scalar ticks. Previous Part 18 script's default attached-riding test and numerical assertions passed. ARM64 bridge compiled. No APK or Windows executable produced; reference Rust Session library retained unchanged.

## Part 21 — air interactions and parser hardening

- [x] BodyFlipSignal gesture/takeoff window logic derived from `skate-core/src/input/body_flip_signal.rs`. The Part 20 native `air/body_flip.rs` scalar kernel now drives a coupled deck/rider target frame. Requested-rate and orientation-servo glue are reconstructed host adapters; the complete retail air reckoning owner is not ported.
- [x] Native front/back body-flip host-mirror fixtures (180 ticks each): both return to an upright landing; deck measured ~6.207 radians in each direction, maximum hip-position tracking error 0.124 m. This is not a Godot gesture-to-landing run.
- [x] Native bounded point-grip drive (operation 36), physically links two dynamic bodies or a dynamic body to static world; angular freedom retained. Both isolated native attach/release fixtures passed (60+15 ticks each). New spring/damping/strength and hand/board anchor selection are host reconstruction, not recovered retail values.
- [x] Live direct grab adapter: stock grab animation plus hand IK targets, three consecutive proximity ticks before enabling real native hand/board constraints, release on trigger release or separation. Full coupled grab and scoring verification remain outstanding.
- [~] Handplant candidate window geometry from `skate-host/src/physics/handplant/contact.rs` and seven stock point graphs; original handplant clips, bounded hand/world grip and contact confirmation connected. Connected-edge merge, retail handplant trajectory/rotation, release animation and end-to-end test still missing. No full handplant claim.
- [x] Corrected front-truck nosegrind clip selection; added contact-loss timeout. Preserved vertical left-stick axes in direct keyboard/mobile control path for slide/body-flip gesture recognition.
- [x] Five explicit typed declarations in `board_session.gd` to avoid dynamic return type inference failures; `tools/check_godot_parse.sh` for a true Godot 4.4 import and per-script parser run. Godot binary unavailable here (download/network failed); cannot certify all parser errors fixed.
- [x] ARM64 bridge rebuilt. Native Part 20 regressions and stock-clip kickflip regression passed; exact logs in `tests/validation_092_direct_part21.txt`.
- [ ] Remaining: verified full coupled board grabs, handplant/footplant trajectory and release, all grind families and airborne approach-to-contact, full slide state lifecycle, strict original state/ActionGraph/MotionGraph ownership (182/191 operation types remain the previous audit), original camera/APT, Godot import/device startup/play. Reference Rust backend retained. No new APK or desktop executable.

## Part 22 — footplants and interaction lifecycle improvements

Source revision: `lucsss86/deliorium-sandbox@38e834e27d28f57033dd55a8f4134200fdc8fdcf`.
- [x] Extract stock footplant manager parameters, including eight-point radial-speed curve, from the supplied collections; implement `footplant/ground.rs::start` curve and release mathematics in native operation 37. Native test compares 240 nondegenerate cases and one degenerate case against a separate mathematical transcription. Duration 0.080–0.250 s; maximum absolute reference difference 0.000002.
- [~] Direct footplant controller: descending sphere sweeps, stock 35-degree launch-direction limit, deck-bounds and leg-angle checks, two-bone toe reach, bounded foot/world point drive, curved COM target, release velocity and stock left/right plant/exit clips. P or mobile Footplant; stock one-foot intents also recognized in air. Candidate, trajectory query, force dispatch and clipping are host adapters, not a complete retail Footplant state. Graph publishes measured candidate timing and active duration. Completion requires contact confirmation and later landing. No actual coupled footplant gameplay run yet.
- [~] Source powerslide stop clock uses the three extracted `anim_motion/power_slide` curves and measured board/velocity alignment. Full retail slide state transitions and material selection remain incomplete.
- [~] Grinds reject steep relative board/rail alignment and excessive transverse approach velocity (source `grind_contact/entry.rs`). Rail regression maintains 58 contact ticks; this is NOT a full airborne entry or all-family test. Blunt/dark and other family variants remain incomplete.
- [~] Board grips retain a deck-local anchor while attached; handplant plays authored entry/cycle/exit and clears active grip on release. Scoring requires stable contact/release rather than an active request. Full retail handplant trajectory and coupled gameplay validation still missing. Body-flip scoring recognizes spaced labels.
- [x] Rebuild Android ARM64 bridge and verify 98 literal preload paths, four footplant and six handplant clip names. Real Godot parser and device execution unavailable. Existing reference Session and original asset banks retained unchanged.
- [ ] Finish original physical-state owner, grind family and full approach-to-contact, handplant trajectory, coupled footplant and board-grab tests, stock camera graph and APT VM, nine original MotionGraph operations, and Godot runtime/device validation. No APK or Windows build.

## Part 23 — confirmed parser signature fixes and handplant trajectory integration

- [x] Fixed the two confirmed Godot parser errors reported from Godot 4.7.2: `action_host.gd` lines 54/56 were defining `_get(String)` and `_set(String, Variant) -> void` with incompatible Object virtual signatures. Rename private helpers to `_action_value`, `_write_motion_intent`, `_has_action_intent`; update every internal call site without altering intent behavior. The dependent attached-session preload chain should no longer fail for those two reasons. No claim that all 36 debugger entries are independent errors or fixed.
- [x] Corrected published stock physical-state IDs from `skate-core/src/player/state.rs`: SlideGround=101 (previously incorrectly RevertGround=102), grind families 401/400/402/403/404/405, HandPlant=600, FootPlant=601. Filtered-state input receives the native category. Handplant phase and three stock animation phase thresholds published instead of an elapsed-tick approximation.
- [~] Ported handplant source-derived apex/ballistic trajectory, outgoing six-angle selection, curve smoothing, time warp, phase estimation, rotation-frame blending, connected edge selection and release velocity calculations from `skate-host/src/physics/handplant/{trajectory,rotation,contact}.rs` and `handplant.rs`. Extracted five additional scalar settings, four eight-point curves, and three animation phase thresholds directly from the original collection bytes. The Godot adapter performs finite world sphere sweeps, bounded root/board guidance, and real hand-to-world point constraint. Declines a launch if no valid landing surface is found (deliberate host safety difference from source fallback). Contact, release, scoring and physics ownership still need coupled in-engine testing; not an exact retail state-machine port.
- [x] Fixed two admission blockers: preserve a recently observed steep wheel-contact normal independently of the regular ground normal, and allow rising ramp launches to enter DirectAir when wheel support is lost. Revised last halfpipe ramp segments to meet the extracted 45-degree slope threshold; added real X-axis coping collision boxes with marked edge metadata. This is a newly authored park change, not an original Skate 3 map. Prevent competing foot/hand/flip target controllers and accidental mutation of the grip list when appending a footplant target.
- [x] Static regression verified all 65 scripts and 99 literal preload paths, no conflicting `_get` / `_set` definitions and renamed call sites. Native Part 20/21/22 kernels passed again; attached 120-tick riding host mirror passed. Independent math mirror checks 240 apex/outgoing/Bezier cases; it does not execute the new GDScript. `tests/part23_script_smoke.gd` and updated `tools/check_godot_parse.sh` run actual Godot parser/dependency and helper tests when Godot 4.4+ is installed.
- [ ] Actual Godot parser, Android device startup/play, full grind classification including darkslide/backslash/truck variants, physical handplant/footplant/board-grab completion, original camera manager/APT runtime and strict original physical/graph ownership are not verified or finished. Godot executable unavailable; attempted download failed. All native libraries and original asset banks preserved byte-for-byte. No new APK or Windows build.

Rust source revision: https://github.com/lucsss86/deliorium-sandbox/tree/38e834e27d28f57033dd55a8f4134200fdc8fdcf/crates/skate-host/src/physics/handplant and `crates/skate-core/src/player/state.rs`. See `tests/validation_092_direct_part23.txt`.

## Part 24 — authored MotionGraph packet integration

- [x] Route evaluated authored pose and animation attributes into solver controls before the physical solve: steering/hard turn, push contact and trajectory speed, brake strength, manual balance, emitted slide and grind controls, exit-grind, air grabs and body-flip signals. Source conventions mapped from `skate-core/src/animation/skeleton_input/{scalar_attributes,contact_events,attribute_finalization}.rs` at `38e834e27d28f57033dd55a8f4134200fdc8fdcf`. The direct host sign boundary is explicit. This is a subset of the original packet dispatcher; jump launch and several state transitions still use reconstructed ownership.
- [x] Add measured body, board, toe, ramp, contact, skitch and grind publications. Geometry classification, turning histories, inferred forces and landing categories are host estimates, not recovered retail state owners.
- [x] Add seven reconstructed handlers: IsArmChannelPlaying, SkitchingPosition, IsSkitchingWithAbsorb, IsSkitchShimmying, EnterSkitchingBehaviour, SkitchingBehaviour and SkitchShimmyingBehaviour. They use the active gesture channel and real single-hand taxi grip/rail movement. Graph shimmy direction is consumed when steering requests movement. Reach and hold requests are published but existing direct grip admission and release still own the physical lifecycle. Both-hand grip is not implemented. Front/back mapping is a host approximation.
- [x] Current registration audit: 189/191 types and 8272/8305 enabled records. Seven added adapters are not recovered original Rust handlers; this is not execution coverage.
- [x] Load extracted stock skitch transition and controller threshold settings. Preserve prior Part 23 parser-signature fix and all original native binaries.
- [x] Static reference/order checks, original native attached-riding regression (120 ticks) and source profile hash checks pass. Add `tests/part24_motion_smoke.gd` to real Godot check script; actual parser/runtime not available here.
- [ ] Two unsupported conditions: IsDropInWithoutTransition (1 record) and AngleAdjustByAnimationEndLessThan (32 records). Their exact algorithms were not available in the inspected reconstruction; active use remains an explicit error instead of an unconditional success.
- [ ] Full retail animation packet finalization, graph-controlled takeoff/landing, all physical state owners, actual complete grind/offboard/vehicle services, two-handed skitch, end-to-end graph execution and parser/device testing. Keep the experimental authored mode opt-in and Rust reference backend intact. Original camera/APT work still incomplete. No new APK or compiled native library in this GDScript update.

### Part 25: launch repair (not an additional gameplay port)

- [x] Fix video-confirmed global `remap` signature collision and both call sites.
- [x] Audit known GDScript globals/virtual name collisions and literal load/preload paths.
- [x] Preserve all prior native source, native library bytes and original graphics/animation assets.
- [x] Lazy-load optional Direct/experimental MotionGraph dependencies, original HUD and fallback camera profiles.
- [x] Pack both recovery animation banks exactly and validate all 1,137,780 float32 words; bound clip/ABIN caches.
- [x] Native attached riding regression (120 ticks).
- [ ] Actual Godot parsing, startup, and Android performance measurement. `tools/check_godot_parse.sh` includes the new test; executable unavailable here.
- [ ] Remaining MotionGraph integration (Part 24 status unchanged: 189/191 registrations, not runtime coverage).

### Part 26: independent gameplay trial
- [x] Default Direct mode selection and stock riding clip transitions; keep authored graph opt-in until verified.
- [x] Port `jump` attribute dispatch and normal jump height finalization subset (source `skate-core/src/animation/skeleton_input/{extended_attributes,attribute_finalization}.rs`, revision 38e834e27d28f57033dd55a8f4134200fdc8fdcf); latch raw PAT event, consume rising jump flag and clear stale request, use stock launch kernel. Complete stock prepared-jump lifecycle is still absent.
- [x] Local graph-error recovery with explicit diagnostic; do not use reference Session for fallback. This is only explicit return-error recovery, not a guarantee against all runtime errors.
- [x] Preserve contact-local grind anchor and add backslash support-side probes/stock noseblunt clip, reconstructed host admission; darkslide remains excluded.
- [x] Wire emitted FootPlanting/GrabWorld; include lowercase binary animation caches in export filter.
- [x] Separate Direct-only test distribution without libdelirium_skate.so; dual archive preserves every original file. ELF dependency checked; native room and Euphoria still required.
- [x] Native riding, rail-start, footplant, powerslide, body-flip scalar and grind-prediction fixtures rerun. Static GDScript source/resource audit and source-provenance checks. No Godot binary available; actual parser and on-device tests remain outstanding.
- [ ] 189/191 operation registrations unchanged. Drop-in-without-transition and moving-object angle adjustment reject inactive states, still explicitly error when their unsupported live services are requested. Full exact physical-state ownership, darkslide and all grind transitions, complete authored camera and APT GUI, and end-to-end graph execution remain incomplete. No new native binary/APK; Direct-only is a test candidate, not proof of successful launch.

## Rust-only Homer optimization
- [x] Remove remaining Direct-only scoring path; no Direct engine directories present.
- [x] Shared physical locomotion and target speeds; faster authored turning and running.
- [x] Staggered AI perception and decisions, prediction, last-seen search, reactive guard, stamina-aware pursuit.
- [x] Cache exact collision packets and render updates; preserve all original native assets and shaders.
- [ ] Godot parser / Android launch, actual speed, stability and FPS measurement on device.


### Homer view follow-up

- [x] Level first-person entry and constant head-height horizontal offset.
- [x] Shared view/head target clamp, gradual head-only tracking.
- [x] Remove idle torso/body turn; moving-only camera-facing target.
- [x] Signed player movement separated from SDK travel-facing messages; AI unchanged.
- [x] Authored backward/strafe clips connected; physical gait target limits retained.
- [x] Static and arithmetic checks; native assets preserved.
- [ ] Godot parser and actual Android/native movement, camera clearance and joint range validation (Godot unavailable here).

### Homer emotional reaction update
- [x] Gunshot hearing pipeline for physical player, AI, legacy animated shot feedback and Playroom tool; distance and occlusion attenuation, capped per-tick queue.
- [x] Personality / fear / stamina decision modes: investigation, retreat, trembling, hands up, pleading, give up, defensive resistance; source identity and aim checks, sustained pose and cooldown logic.
- [x] Native-drive gesture targets, kneeling attempt, relief, reassurance, apology, shrug, celebration, tear-wiping, calling for help; existing voice bank and face mesh expression inputs.
- [x] Danger/witness/grief ownership and source removal handling, surrender-aware cop decision, optional switches and UI previews.
- [x] Offline pure decision policy and bounded arithmetic checks, source/resource audit; prior camera/grip checks retained.
- [ ] Actual Godot parser and runtime smoke, native gesture/kneeling quality, device FPS and launch test. No new native binaries or APK.


## Homer NM injury and expression update

- New `scripts/homer_injuries.gd`: 21-part health ledger, hierarchy-aware impairment, accumulated local gun damage from all three gun paths, blunt injury, and a bounded ground-impact heuristic. Local capacities, fall thresholds, and impairment values are new gameplay tuning rather than original GTA IV parameters. Visual blood and voxel settings are independent of health.
- Native limb separation is requested only when the local health reaches zero (except the root), after host/native task ownership allows it. The native SDK owns detachment and descendant transforms. A detached head sets native death and global health zero; living reactions are not explicitly stopped while a native task reports active. Infinite global-health sandbox mode does not prevent local limb injury or fatal head separation. Leg damage slows or disables movement; injured hands lose grip force and unusable hands cannot grip or punch. UI: Character > Inspect limb health; Gun > Health-based limb separation (on by default).
- AI pain and recovery controller: after native task, shot settling, other controller ownership, velocity and support checks, attempts wound guarding and protective curl, then uses original front/back get-up clip rotations as native muscle targets with initial hand support probes. No transforms, agent replacement, forced impulses, task-stop, or animated get-up are used by this controller. Targets are bounded; timeout and retry preserve native ownership. Native readiness query is used where applicable, and badly disabled legs inhibit standing attempts. Character > AI native muscle recovery / pain toggles this controller; ordinary old animated recovery remains available when disabled.
- Native shot reaction has priority. Repeated shot interruption now refreshes the existing lock instead of clearing incoming transforms again. Shot settling is polled even when dead, fallen or otherwise excluded from animated recovery. SDK task_running does not expose every internal state; complete no-interruption behavior and physical recovery success are not proven. Existing native ShotTask is still the actual source of wound stumbling and fallen shot responses.
- Added Disbelief, Encourage, Worried and Exhausted emotional gestures to social selection and AI preview, and refined fear/anger/sadness/joy/pain eye aperture, blinking, gaze and two-segment eyebrows. Previous emotional AI and player controls remain.
- Validation: `python tools/test_homer_nm.py` runs arithmetic/source checks only. The Godot executable is absent here, so actual editor parsing, native reaction conflicts, stable muscle get-up, limb separation, and FPS must be tested on device. Original native binaries, assets, and render/physics settings are unchanged. No Direct Skate reconstruction was reintroduced.

## Homer Studio update
- [x] Six selectable overlays, translucent shell and independent per-mode alpha settings (session-only).
- [x] Immediate native sever request on depleted limb, retry and fatal head/root checks.
- [x] Body discovery memory, personality-based responses, aid selection and fictional CPR-like helper pose; native reaction ownership retained where detected.
- [x] Standing Physgun arm-only follow targets and compact reach.
- [x] Lazy live shader/material/light/environment parameter editor; sliders, numeric fields, toggles, colors and enums.
- [x] Three XL maps and extended native floor mesh within bridge capacity.
- [x] Support-relative bounded prop traction and opposite prop impulse.
- [x] Offline arithmetic/source checks; prior animation sample data preserved.
- [ ] Actual Godot parse/launch, native cut timing, aid pose, prop slip, shader visual validation and device profiling. No Godot executable available. No new native binary or APK.
