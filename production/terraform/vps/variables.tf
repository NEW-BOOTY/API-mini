# Copyright © Devin B. Royal. All Rights Reserved.

variable "server_name" {
  type        = string
  description = "Production SPOS server name."
}

variable "region" {
  type        = string
  description = "Cloud region for the VPS."
}

variable "ssh_public_key" {
  type        = string
  description = "Operator SSH public key."
}

variable "domain" {
  type        = string
  description = "Production domain pointed at this VPS."
}
