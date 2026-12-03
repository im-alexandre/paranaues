$SSH_ASK_PASS = [Environment]::GetEnvironmentVariable('SSH_ASK_PASS')
$SSH_ASKPASS_REQUIRE = [Environment]::GetEnvironmentVariable('SSH_ASK_PASS_REQUIRE')
if ([string]::IsNullOrWhiteSpace($SSH_ASK_PASS)) {
  $env:SSH_ASKPASS = "$HOME\.ssh\askpass-bordo.cmd"
  $env:SSH_ASKPASS_REQUIRE = 'force'
}

