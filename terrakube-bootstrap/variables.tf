variable "terrakube_endpoint" {
  description = "Terrakube API base URL."
  type        = string
  default     = "https://terrakube-api.localhost"
}

variable "terrakube_token" {
  description = "Terrakube API personal access token."
  type        = string
  sensitive   = true
}

variable "insecure_http_client" {
  description = "Disable TLS verification when connecting to Terrakube API."
  type        = bool
  default     = false
}

variable "organization_name" {
  description = "Name of the Terrakube demo organization."
  type        = string
  default     = "simple-aws-emulator"
}

variable "demo_repository_url" {
  description = "Git repository hosting modules, workspaces, and OPA policies."
  type        = string
  default     = "https://github.com/terrakube-io/terrakube-aws-emulator-demo.git"
}

variable "demo_repository_branch" {
  description = "Git branch in the demo repository used by Terrakube workspaces."
  type        = string
  default     = "main"
}

variable "aws_emulator_endpoint" {
  description = "AWS Emulator endpoint URL reachable by Terrakube Executor."
  type        = string
  default     = "https://aws-emulator.localhost"
}

variable "terraform_version" {
  description = "Terraform CLI version assigned to the demo workspaces."
  type        = string
  default     = "1.11.4"
}

variable "fleet_workspaces_per_project" {
  description = "Number of generated fleet workspaces per project (7 -> ~53 total workspaces; 165 -> ~1,000; 332 -> ~2,000)."
  type        = number
  default     = 7
}

variable "infracost_api_key" {
  description = "Infracost API key stored in col-finops-workloads. Replace the dummy default with a real key to run live Infracost pricing breakdowns."
  type        = string
  sensitive   = true
  default     = "ico-dummy-replace-me"
}
