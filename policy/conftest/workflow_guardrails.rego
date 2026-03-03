package main

deny[msg] {
  input.name == "Deploy"
  not input.jobs["terraform-apply"].permissions["id-token"] == "write"
  msg := "Deploy workflow must include OIDC permission id-token: write."
}

deny[msg] {
  input.name == "Deploy"
  not input.jobs["terraform-apply"].permissions.contents == "read"
  msg := "Deploy workflow must restrict repository content permission to read."
}
