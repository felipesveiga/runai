resource "kubernetes_namespace_v1" "runai" {
  for_each = toset(["runai-backend", "runai"])

  metadata {
    name = each.key
  }
}

resource "tls_private_key" "ca" {
  algorithm   = "ECDSA"
  ecdsa_curve = "P256"
}

resource "tls_self_signed_cert" "ca" {
  private_key_pem       = tls_private_key.ca.private_key_pem
  is_ca_certificate     = true
  validity_period_hours = 8760
  allowed_uses          = ["cert_signing", "crl_signing"]

  subject {
    common_name = "Run:ai local proof of concept CA"
  }
}

resource "tls_private_key" "server" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "tls_cert_request" "server" {
  private_key_pem = tls_private_key.server.private_key_pem
  dns_names       = [var.runai.domain]

  subject {
    common_name = var.runai.domain
  }
}

resource "tls_locally_signed_cert" "server" {
  cert_request_pem      = tls_cert_request.server.cert_request_pem
  ca_private_key_pem    = tls_private_key.ca.private_key_pem
  ca_cert_pem           = tls_self_signed_cert.ca.cert_pem
  validity_period_hours = 2160
  early_renewal_hours   = 168
  allowed_uses          = ["digital_signature", "key_encipherment", "server_auth"]
}

resource "kubernetes_secret_v1" "runai_tls" {
  metadata {
    name      = "runai-backend-tls"
    namespace = kubernetes_namespace_v1.runai["runai-backend"].metadata[0].name
  }

  type = "kubernetes.io/tls"
  data = {
    "tls.crt" = tls_locally_signed_cert.server.cert_pem
    "tls.key" = tls_private_key.server.private_key_pem
  }
}

resource "kubernetes_secret_v1" "runai_ca" {
  for_each = kubernetes_namespace_v1.runai

  metadata {
    name      = "runai-ca-cert"
    namespace = each.value.metadata[0].name
    labels = each.key == "runai" ? {
      "run.ai/cluster-wide" = "true"
      "run.ai/name"         = "runai-ca-cert"
    } : {}
  }

  data = {
    "runai-ca.pem" = tls_self_signed_cert.ca.cert_pem
  }
}

