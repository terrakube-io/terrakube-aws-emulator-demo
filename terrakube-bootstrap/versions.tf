terraform {
  required_version = ">= 1.5.0"

  required_providers {
    terrakube = {
      source = "terrakube-io/terrakube"
    }
  }
}

provider "terrakube" {
  endpoint             = var.terrakube_endpoint
  token                = var.terrakube_token
  insecure_http_client = var.insecure_http_client
}
