# Phoria repository instructions

**Owner's hard requirement: freeze the approved v3.4.0 native SDK.** Never compile/recompile, replace, update or regenerate any native SDK, physics, Skate or bridge binary, even for exports, without a new explicit owner authorization. No automatic workflow may do so. Use already committed native binaries for Godot exports. The approved native SDK includes the network fix, removal of balancing brace and balancing windmill (airborne only), and Yield fix. This branch's exact approved SDK snapshot is ae5c87210632bf935637b23f2abc994bf234851a. Verify the bin tree against the lock before and after all edits and exports. For a platform lacking approved binaries (including iOS), stop and report; never substitute a different compiled SDK. Do not re-enable retired native-build workflows.

The owner authorized a single iOS-only build from exact upstream commit 2ff3653bf97b6edf44e1572fbdea45a8fd4b871c. The verified XCFramework was archived in GitHub Actions run 50706652846, artifact 17398851376 (Phoria-v34-iOS-native-sdk), and is intended for the v3.8.0 release as Phoria-v34-iOS-native-sdk.zip. Reuse that archive for any future iOS exports; verify its internal SHA256SUMS.txt and provenance. Never rerun the one-time native build or compile any SDK, including iOS, without fresh explicit owner authorization.

**One-time ARM64 optimization rebuild authorized by the owner (2026-12-27).**
Only the Android ARM64 runtime was superseded by the exact verified upstream source 606a62762683e171236eb8bcca1ed5a60b51a65d.
The current branch bin tree after that approved integration is cb1a2a91d0c4841c11ff1a83ed88feaf3e4b2751; see NATIVE-SDK-LOCK-ARM64.txt.
All other existing binary freeze instructions remain in effect. No further native rebuilds or replacements without fresh owner authorization.

Owner authorized one-time optimized runtime installation from run 52163021880, source 606a62762683e171236eb8bcca1ed5a60b51a65d. See NATIVE-SDK-LOCK-OPTIMIZED-v4-windows-avx2.txt. Other binaries remain frozen.

Owner explicitly authorized the adaptive survival SDK and matching bridges from 7e764e40940d00394d49716b4b91bb06fbc207cc; see NATIVE-SDK-SURVIVAL-SHA256.txt. Other binaries remain frozen.

Owner explicitly authorized the social grip, Weak Brace, physical get-up SDK and matching bridges from 09dfc08d06be1809d6e14b708103448846c16810; see NATIVE-SDK-SURVIVAL-SHA256.txt. Other binaries remain frozen.

Owner authorized the V6.0 sustained Weak Brace SDK and matching bridges from bb0ed737b125016fe7a2d7cfc5cde4dfe9df8822; see NATIVE-SDK-SURVIVAL-SHA256.txt. Other binaries remain frozen.
