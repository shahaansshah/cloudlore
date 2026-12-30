# Script to send to Windows collaborators so their PC trusts the write tier.
resource "local_file" "install_lore_certificate" {
  filename = "${path.module}/install-lore-certificate.cmd"

  # cmd.exe needs CRLF line endings.
  content = replace(replace(templatefile("${path.module}/templates/install-lore-certificate.cmd.tftpl", {
    ca_certificate_pem = trimspace(module.lore.ca_certificate_pem)
  }), "\r\n", "\n"), "\n", "\r\n")
}

# The same for macOS collaborators. It is zipped because the zip can mark the
# script executable, which a file written on Windows cannot.
resource "local_file" "install_lore_certificate_macos" {
  filename = "${path.module}/.build/install-lore-certificate.command"

  # bash needs LF line endings.
  content = replace(templatefile("${path.module}/templates/install-lore-certificate.command.tftpl", {
    ca_certificate_pem = trimspace(module.lore.ca_certificate_pem)
  }), "\r\n", "\n")
}

# output_file_mode only applies to files read from disk, not to inline content.
data "archive_file" "install_lore_certificate_macos" {
  type             = "zip"
  source_file      = local_file.install_lore_certificate_macos.filename
  output_path      = "${path.module}/install-lore-certificate-macos.zip"
  output_file_mode = "0755"

  depends_on = [local_file.install_lore_certificate_macos]
}

# Removes the certificate again. It holds no certificate, but is zipped for the
# same reason as the install script.
resource "local_file" "uninstall_lore_certificate_macos" {
  filename = "${path.module}/.build/uninstall-lore-certificate.command"
  content  = replace(file("${path.module}/templates/uninstall-lore-certificate.command"), "\r\n", "\n")
}

data "archive_file" "uninstall_lore_certificate_macos" {
  type             = "zip"
  source_file      = local_file.uninstall_lore_certificate_macos.filename
  output_path      = "${path.module}/uninstall-lore-certificate-macos.zip"
  output_file_mode = "0755"

  depends_on = [local_file.uninstall_lore_certificate_macos]
}
