# Copyright © 2026 Devin B. Royal. All Rights Reserved.
terraform {
  required_version = ">= 1.6.0"
  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.36"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.16"
    }
  }
}

variable "namespace" {
  type        = string
  default     = "royal-unified-platform"
  description = "Kubernetes namespace for the platform"
}

variable "image_tag" {
  type        = string
  default     = "1.0.0"
  description = "Container image tag to deploy"
}

variable "replica_count" {
  type        = number
  default     = 2
  description = "Number of API gateway replicas"
}

variable "jwt_secret" {
  type        = string
  sensitive   = true
  description = "JWT signing secret (32+ characters). Inject from secrets manager."
}

variable "export_signing_secret" {
  type        = string
  sensitive   = true
  description = "Export signing secret. Inject from secrets manager."
}

variable "admin_bootstrap_password" {
  type        = string
  sensitive   = true
  description = "Admin bootstrap password. Inject from secrets manager."
}

variable "database_url" {
  type        = string
  sensitive   = true
  description = "PostgreSQL connection string. Inject from secrets manager."
}

resource "kubernetes_namespace" "platform" {
  metadata {
    name = var.namespace
    labels = {
      "app.kubernetes.io/managed-by" = "terraform"
      "app.kubernetes.io/name"       = "royal-unified-platform"
    }
  }
}

resource "kubernetes_secret" "platform_secrets" {
  metadata {
    name      = "royal-unified-platform-secrets"
    namespace = kubernetes_namespace.platform.metadata[0].name
  }

  data = {
    JWT_SECRET               = var.jwt_secret
    EXPORT_SIGNING_SECRET    = var.export_signing_secret
    ADMIN_BOOTSTRAP_PASSWORD = var.admin_bootstrap_password
    DATABASE_URL             = var.database_url
  }

  type = "Opaque"
}

resource "helm_release" "platform" {
  name       = "royal-unified-platform"
  namespace  = kubernetes_namespace.platform.metadata[0].name
  chart      = "${path.module}/../helm/royal-unified-platform"

  set {
    name  = "image.tag"
    value = var.image_tag
  }

  set {
    name  = "replicaCount"
    value = var.replica_count
  }

  set {
    name  = "secrets.existingSecretName"
    value = kubernetes_secret.platform_secrets.metadata[0].name
  }

  depends_on = [kubernetes_secret.platform_secrets]
}

output "namespace" {
  value       = kubernetes_namespace.platform.metadata[0].name
  description = "Kubernetes namespace where the platform is deployed"
}

output "release_name" {
  value       = helm_release.platform.name
  description = "Helm release name"
}

# Copyright © 2026 Devin B. Royal. All Rights Reserved.
