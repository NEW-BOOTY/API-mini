# Copyright © Devin B. Royal. All Rights Reserved.

output "ipv4_address" {
  value       = hcloud_server.spos.ipv4_address
  description = "Public IPv4 address for DNS A record."
}

output "domain" {
  value       = var.domain
  description = "Configured production domain."
}
