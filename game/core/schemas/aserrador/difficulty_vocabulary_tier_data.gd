class_name DifficultyVocabularyTierData
extends Resource
## Pure-data schema mapping one contract difficulty tier to El Aserrador vocabulary bands (ADR-0002, ASE-014).
##
## Embedded inside `DifficultyVocabularyTableData` `.tres` assets under `game/content/aserrador/`.
## Do not add gameplay formulas, timers, state mutation, or autoload references here.

## Contract difficulty tier (`ContractData.difficulty`) from 1 (easiest) to 5 (hardest).
@export_range(1, 5, 1) var contract_difficulty: int = 1
## Inclusive minimum `AserradorPhraseData.vocabulary_level` drawn for this difficulty tier.
@export_range(1, 5, 1) var min_vocabulary_level: int = 1
## Inclusive maximum `AserradorPhraseData.vocabulary_level` drawn for this difficulty tier.
@export_range(1, 5, 1) var max_vocabulary_level: int = 1
## Inclusive minimum `AserradorPhraseData.word_length` expected for this difficulty tier.
@export_range(1, 40, 1, "or_greater") var min_word_length: int = 1
## Inclusive maximum `AserradorPhraseData.word_length` expected for this difficulty tier.
@export_range(1, 40, 1, "or_greater") var max_word_length: int = 40
## Design notes explaining the provisional difficulty-to-vocabulary band for R5 review.
@export_multiline var notes: String = ""
