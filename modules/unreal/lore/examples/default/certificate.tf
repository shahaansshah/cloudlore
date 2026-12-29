# Script to send to Windows collaborators so their PC trusts the write tier.
resource "local_file" "install_lore_certificate" {
  filename = "${path.module}/install-lore-certificate.cmd"

  # cmd.exe needs CRLF line endings.
  content = replace(replace(templatefile("${path.module}/templates/install-lore-certificate.cmd.tftpl", {
    ca_certificate_pem = trimspace(module.lore.ca_certificate_pem)
  }), "\r\n", "\n"), "\n", "\r\n")
}
