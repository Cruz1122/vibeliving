extends RefCounted
## Shared 3D render layer bits (VisualInstance3D.layers / Camera3D.cull_mask).
##
## Bit 0 is the default layer every node starts on. The viewmodel owns bit 19
## (its held-item layer, see viewmodel.gd).

## The street, exteriors, other buildings and their people. The character
## creator's preview camera omits this layer so it draws only the avatar and
## the player's house (T-214). Every other camera keeps the full mask.
const CITY := 1 << 18
