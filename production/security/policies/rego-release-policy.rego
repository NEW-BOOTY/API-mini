# Copyright © Devin B. Royal. All Rights Reserved.
package spos.release

default allow := false

required_evidence := {
  "sbom",
  "attestation",
  "signature",
  "compliance_report",
  "license",
  "zero_trust_report",
  "security_report",
  "endpoint_inventory",
}

missing[evidence] {
  evidence := required_evidence[_]
  not input.evidence[evidence]
}

allow {
  count(missing) == 0
  input.security.high_findings == 0
  input.security.critical_findings == 0
  input.endpoints.shadow_api_count == 0
  input.tenant_isolation == true
  input.legal.accepted_terms_version != ""
}
