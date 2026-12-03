output "instance_id" {
  description = "Application EC2 instance ID."
  value       = module.app_compute.instance_id
}

output "alb_dns_name" {
  description = "Application Load Balancer DNS name."
  value       = module.app_compute.alb_dns_name
}
