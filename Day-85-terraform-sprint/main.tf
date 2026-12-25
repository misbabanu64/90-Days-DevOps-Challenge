terraform {
  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}

resource "local_file" "service_config" {
  filename = "${path.module}/prod-config.txt"
  content  = "env=prod;version=1.0"
}

moved {
  from = local_file.app_config
  to   = local_file.service_config
}
