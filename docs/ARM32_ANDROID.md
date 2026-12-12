# Phoria Sandbox ARM32

This Android-only branch starts at main commit f061a0bf8031f30b7dc7f0ddaced2b645d355b83. Gameplay, Studio V3.6, built-in Endorphin and graphics assets are unchanged. No checked-in ARM64 or desktop native binaries remain in this branch. The branch workflow compiles the core native SDK from Open Delirium++ commit 9fad7865cc0d8466b19d651814cca374ec025046, the Skate host and C bridge for ARMv7, then exports a single-ABI Godot APK. It verifies actual ELF headers, SDK symbols, APK ABI and signature before uploading. No dummy physics or renamed ARM64 binaries.

The optional Fred/Morpheme diagnostic advisor library (libph_euphoria_runtime.so) is not included because matching ARMv7 source is not available in this checkout. Its diagnostic scene may be unavailable; normal Delirium physics is separate. APK is debug-signed for sideloading only, with separate package ID org.delirium.studio.arm32 so it does not replace the main app. CI signing keys are ephemeral, so subsequent builds may require uninstalling the previous test APK. No device gameplay or memory/performance claim until tested.

Download from Actions → Phoria Android ARM32 → successful run → PhoriaSandbox-ARM32-APK. The SDK source is pinned, but the current ARM64 binary was not rebuilt for byte-comparison; ARM32 parity must be tested. 
