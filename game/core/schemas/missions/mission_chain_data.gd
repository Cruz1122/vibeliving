class_name MissionChainData
extends Resource
## Ordered mission chain of one run (R1/R5 data). Read-only configuration; the
## mutable progress lives in MissionState and in the run's `milestones` section.

## Missions in play order. The first one starts with a new run.
@export var missions: Array[MissionData] = []
