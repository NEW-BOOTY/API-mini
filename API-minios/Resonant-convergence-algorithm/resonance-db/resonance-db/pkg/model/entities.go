// © 2025 Devin B. Royal — All Rights Reserved.
package model

type StageNode struct {
    Copyright        string  `json:"copyright"`
    StageID          string  `json:"stage_id"`
    Name             string  `json:"name"`
    LexiconMarker    string  `json:"lexicon_marker"`
    LastRunTimestamp string  `json:"last_run_timestamp"`
    ResonanceScore   float64 `json:"resonance_score"`
}

type ArtifactNode struct {
    Copyright        string  `json:"copyright"`
    ArtifactID       string  `json:"artifact_id"`
    Type             string  `json:"type"`
    Hash             string  `json:"hash"`
    SignatureDensity float64 `json:"signature_density"`
    OriginStage      string  `json:"origin_stage"`
}

type AnomalyNode struct {
    Copyright       string `json:"copyright"`
    AnomalyID       string `json:"anomaly_id"`
    Taxonomy        string `json:"taxonomy"`
    Severity        string `json:"severity"`
    RitualTriggered string `json:"ritual_triggered"`
    RepairNarrative string `json:"repair_narrative"`
}

type TemporalLayer struct {
    Copyright  string `json:"copyright"`
    LayerID    string `json:"layer_id"`
    Timestamp  string `json:"timestamp"`
    VersionTag string `json:"version_tag"`
    BranchID   string `json:"branch_id"`
    Rollback   bool   `json:"rollback_point"`
}

type ResonanceEdge struct {
    Copyright        string  `json:"copyright"`
    FromNode         string  `json:"from_node"`
    ToNode           string  `json:"to_node"`
    Weight           float64 `json:"weight"`
    LexiconSignature string  `json:"lexicon_signature"`
    Timestamp        string  `json:"timestamp"`
}
