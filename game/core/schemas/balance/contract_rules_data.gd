class_name ContractRulesData
extends Resource
## Pure-data schema for contract payout, quality and client-esteem rules (ADR-0002, ECO-018,
## BAL-D8, BUG-D3). Contains exported configuration properties only; no gameplay logic.

## Canonical stable identifier for this rules table.
@export var id: StringName = &""

@export_group("Quality")
## Quality a new contract starts at (BAL-D8: start quality 100).
@export_range(0.0, 100.0, 1.0) var starting_quality: float = 100.0
## Quality a client expects when its offer carries no figure.
@export_range(0.0, 100.0, 1.0) var default_quality_expected: float = 80.0
## Points below the expected quality at which the graded payout reaches its floor share.
@export_range(0.0, 100.0, 1.0) var quality_tolerance: float = 25.0

@export_group("Payout")
## Share of the agreed price paid for a late delivery.
@export_range(0.0, 1.0, 0.05) var late_payout_ratio: float = 0.6
## Share paid when the quality is below the tolerance.
@export_range(0.0, 1.0, 0.05) var poor_quality_payout_ratio: float = 0.5
## Share paid at exactly the tolerance; the share falls linearly from 1.0 down to this.
@export_range(0.0, 1.0, 0.05) var graded_payout_floor_ratio: float = 0.7

@export_group("Client esteem")
## Esteem a client starts with.
@export_range(0.0, 100.0, 1.0) var default_client_esteem: float = 50.0
@export_range(0.0, 100.0, 0.5) var esteem_reward: float = 8.0
@export_range(-100.0, 0.0, 0.5) var esteem_minor_penalty: float = -3.0
@export_range(-100.0, 0.0, 0.5) var esteem_major_penalty: float = -10.0
@export_range(-100.0, 0.0, 0.5) var esteem_late_penalty: float = -8.0
@export_range(-100.0, 0.0, 0.5) var esteem_cancel_penalty: float = -12.0
## A failed recovery meeting loses the contract and the client's trust.
@export_range(-100.0, 0.0, 0.5) var esteem_recovery_fail_penalty: float = -15.0
## Declining an offer is free (BUG-D3).
@export_range(-100.0, 0.0, 0.5) var esteem_decline_delta: float = 0.0

## Design notes explaining the tuning assumptions for R5 review.
@export_multiline var notes: String = ""
## Marks whether balance values are still provisional pending R5 sign-off (ADR-0002).
@export var is_provisional: bool = true
