# Allow read-only access ONLY to the orders-app secret in KV v2
path "secret/data/orders-app" {
  capabilities = ["read"]
}

# Explicitly deny access to admin secrets
path "secret/data/admin/*" {
  capabilities = ["deny"]
}
