# Embedding and existing ragdolls

## What runs now

`include/fred_runtime.h` is the full existing V52 character-runtime C ABI with a small engine-free type header. It loads a compatible Morpheme network/animation set, creates real Euphoria character instances, advances their native PhysX simulation, accepts movement/forces/reactions and returns part/bone transforms. No Studio, renderer, legacy PhysHavoc controller or training code is required. The sample uses the supplied 20-part rig. The fixed-capacity actor-slot logic in the V52 implementation is preserved; this is not a new unbounded crowd runtime.

This build uses its **own PhysX scene**. It does not currently attach Euphoria directly to arbitrary engine-owned rigid bodies. The C header is a binary boundary, not a replacement physics backend. Do not pass UE/Unity/Godot physics-body pointers into it.

## Engine-owned simulation versus a mirrored scene

A mirrored integration can run the packaged runtime, copy static boxes/spheres and supported props into its scene, and retarget returned poses onto a visible mesh. Feed player interactions back as physical impulses. The packaged bridge supports box/sphere props, not arbitrary mesh/terrain import. Dynamic props require one declared physics owner; synchronizing two independently simulated copies without an explicit authority scheme does not create a coupled simulation. Pose copying alone does not make contacts with engine-native bodies work.

A direct existing-ragdoll integration requires a new backend that supplies body transforms/velocities, masses/inertias, joint frames/limits, contacts and scene queries to the Euphoria character/body/limb abstractions, then applies resulting motor/torque demands through the host solver in the correct update order. The current implementation is coupled to Morpheme's PhysX rig classes. That backend and general-purpose rig builder are **not implemented in this kit**. Start at `euphoriaCore/erBody`, `erLimb`, `erLimbIK`, `erContactFeedback`, `physics/mrPhysicsRig` and its PhysX3 implementation.

A different skeleton also needs topology, bind frames, limb chains, physical shapes and compatible cooked-network data. Loading an arbitrary Unity/UE/Godot ragdoll is not an implemented API operation. The included sample network is not a reconstruction of the separate Fred v4 authoring graph.

## Host loop

1. Load the native library and create a scene using real filesystem paths to its `.nmb` and animation assets. Return failure to the caller if loading fails.
2. Establish the rig/bone mapping by name, not engine array index. Choose coordinate basis, units and bind offsets explicitly.
3. On one simulation thread, submit controls and host geometry updates; advance fixed 1/120-second ticks, then read states. Do not simultaneously mutate/read/select actor slots on different threads. Apply a bounded catch-up budget chosen by the host.
4. Convert complete world transforms through a basis matrix: p_host = scale * B * p_runtime and R_host = B * R_runtime * inverse(B). Convert linear velocity and pseudovectors correctly; for a reflected basis angular velocity/torque require the determinant factor. Retarget bind-frame offsets and compute local transforms through each host parent's inverse. Do not guess quaternion component swaps.
5. Interpolate presentation between completed states. Drive a visual skeleton or explicitly designated kinematic targets; do not overwrite a second dynamic solver's ragdoll transforms every render frame and call it a motor integration.
6. Destroy actors/scenes before unloading the library. Shared runtime globals and allocator setup are not claimed to be safe for arbitrary plugin reloads/concurrent scene creation.

## Entry points by host

| Host | Integration entry | Still needed |
| --- | --- | --- |
| UE5 C++ | C ABI header; load DLL/SO and resolve exports | Engine module packaging, coordinate/rig mapping, geometry sync or native physics backend |
| Unity C# | `bindings/EuphoriaNative.cs` P/Invoke declarations | Native plugin import settings, component lifecycle, rig/geometry adapter |
| Godot C# | Same engine-free C# declarations | Native library placement, skeleton/scene adapter and lifecycle |
| Godot C++ | C ABI through an extension | Extension packaging and ragdoll backend/retargeting |
| Rust | `bindings/euphoria_ffi.rs` declarations | Library loading/link setup, safe ownership wrapper and engine adapter |
| Other C/C++ hosts | Public C header and headless example | Scene/rig conversion and application integration |

The C# and Rust files are reference declarations, not tested engine plug-ins. Their toolchains were not available in this workspace. The Linux C example is compiled and executed. Windows and Android libraries come from the previous V52 build; these bindings have not been launched on those platforms. Windows binaries in this kit are named `ph_euphoria_runtime.dll` to match the reference P/Invoke name. Native C++ link setups must generate a compatible import library or resolve exports dynamically. Do not reuse a GNU import archive blindly with an MSVC toolchain.
