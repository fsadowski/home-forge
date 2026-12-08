variable "state_passphrase" {
  description = "Encrypts the state and saved plans. Set it as TF_VAR_state_passphrase, never in a .tfvars file."
  type        = string
  sensitive   = true
}

variable "service_user_name" {
  description = "The Service User's name."
  type        = string
}

variable "service_user_public_key" {
  description = "The Service User's SSH public key."
  type        = string

  validation {
    condition     = can(regex("^(ssh|ecdsa|sk-ssh|sk-ecdsa)-", var.service_user_public_key))
    error_message = "Use the public key, on one line, as in the .pub file."
  }
}

variable "tofu_test_ipv4_address" {
  description = "The static IPv4 address of tofu-test, with its prefix length. Choose one outside the router's DHCP range."
  type        = string

  validation {
    condition     = can(cidrnetmask(var.tofu_test_ipv4_address))
    error_message = "Use an IPv4 address with a prefix length, such as 192.0.2.20/24."
  }
}

variable "ipv4_gateway" {
  description = "The LAN's IPv4 gateway, without a prefix length."
  type        = string

  validation {
    condition     = can(cidrnetmask("${var.ipv4_gateway}/32"))
    error_message = "Use an IPv4 address without a prefix length, such as 192.0.2.1."
  }
}

variable "dns_servers" {
  description = "The DNS servers VMs use."
  type        = list(string)

  validation {
    condition     = length(var.dns_servers) > 0
    error_message = "Set at least one DNS server."
  }
}
