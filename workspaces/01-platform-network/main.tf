module "network" {
  source  = "terrakube-registry.localhost/simple-aws-emulator/network/aws"
  version = "1.0.0"

  name_prefix = var.name_prefix

  tags = {
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "terrakube"
  }
}
