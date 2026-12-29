@tool
extends Marker3D
## A height that a part of one platform goes up or down to. Put it under a map_land.gd node, at the
## place it is for; how high it stands is the height of the land there. Within Full all of it is that
## high, and from there it fades softly back over Fade metres.

## Metres round it that are all at its height.
@export_range(0.0, 200.0, 1.0) var full := 30.0
## Metres from there until nothing of it is felt.
@export_range(1.0, 300.0, 1.0) var fade := 60.0
