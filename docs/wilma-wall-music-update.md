# Wilma, wall response and music update

Wilma rest frames and local joint anchors now follow her ART asset instead of male idle rotations. Male motion clips are retargeted, not original female animations. The default Homer eye style, lilac color and actual rendered Homer and Wilma menu previews are included.

Native wall handling uses the existing arm-protection mechanism, immediate activation, a brief contact-plane latch, and a bounded palm impulse upon confirmed contact. Object attention can turn the upper torso farther; headlook reset is retained.

Music settings accept a session-only masked YouTube Data API key and playlist URL/ID. Public/unlisted playlist metadata and links import with pagination; local authorized audio import remains separate. Private/personalized playlists require OAuth, not included. No live key was available for testing; API pagination was tested with mocked responses.

Tests: model catalog 20/20, Wilma alignment 13/13 including six retargeted clips and 180 native steps, wall brace immediate with push diagnostic on two distances, all three ABI checks passed. Existing resource cleanup warnings at test exit. Android/Windows not device-tested.
