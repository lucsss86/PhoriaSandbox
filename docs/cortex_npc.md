# Cortex — NPC cognition and physical expression

Cortex uses existing native APIs and is integrated with Physical Binding + Soft Idle. The combined Linux project passed 41 Cortex and 48 creator/physical-binding smoke checks. Existing verified native binaries are reused; no rebuild.

## Play

Spawn a Civilian, Homer AI, Smart Civilian, or another AI actor. Approach the NPC in Player Sandbox, or bring the playroom camera close. The nearest visible NPC has an **Interact [E]** button beside its head. Click/tap it or press E. Choose a category and a ready-made phrase, or enter a custom message. Enter/Send submits; Escape/Close exits. Text bubbles appear above speaking NPCs. The transcript contains the individual actor's recent speech. NPCs may refuse commands or leave the conversation in danger. Fullscreen/phone layouts use the existing Godot UI and render viewport. The conversation overlay is disabled in network sessions, animation and skate modes.

Cortex uses authored language, a lightweight intent parser, personal facts (for example “My name is Lucas”, “I like pizza”, “What do I like?”), recent dialogue, memory and mood. It is not an LLM and cannot answer arbitrary questions; unknown requests trigger clarification. The 168 authored response stems across 21 intents and contextual sentence modifiers produce 10,752 distinct possible lines. The premade phrase menu has 10 categories. Responses are text, not newly synthesized audio.

Punches can provoke counterattack, cowering, fleeing, verbal defiance or standing one's ground. Courage, aggression, fear, resilience, humor, patience, experience and a small stochastic term influence choices. Standing one's ground does not disable damage. Native reactions, restrained states and specialized combat/monster controllers keep their existing authority. No stock character idle was changed.

Requests include following, staying, giving space, waving, pushing, lifting and kicking nearby suitable movable objects. Existing native procedural reach/grasp/locomotion functions are used, with existing PSAnimateStable muscle targets and kick leg targets. A request can fail because of distance, visibility, physical ability, object weight or danger. Learning uses measured object displacement/lift rather than contact alone. Individual motor skills update over time; role-level motor learning is saved to `user://cortex_motor_learning.json`. Individual social/episodic memories are bounded and live for the spawned actor's lifetime. This is an incremental cognitive system, not a neural-network brain or unrestricted physical planner.

## Verification

`godot --headless --path . res://tests/cortex_smoke.tscn -- --studio-direct`

Local Godot 4.7.2 with existing native binaries: 21 checks, zero failures, no GDScript runtime errors. Project shutdown still reports existing resource/allocator cleanup warnings. The tests exercise a reconstructed local project with matching integration-source files, not a full Android build. The mobile touch UI and every possible physical manipulation scenario have not been exhaustively tested.
