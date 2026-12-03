$script:ParanauesLoadingLocalProfile = $false

function Invoke-LocalProfile {
  $localProfile = Join-Path (Get-Location) '.profile.ps1'
  if ($script:ParanauesLoadingLocalProfile -or -not (Test-Path -LiteralPath $localProfile -PathType Leaf)) {
    return
  }
  $script:ParanauesLoadingLocalProfile = $true
  try {
    . $localProfile
  } finally {
    $script:ParanauesLoadingLocalProfile = $false
  }
}

# O alias nativo cd tem precedencia sobre funcoes com o mesmo nome.
if (Test-Path Alias:\cd) {
  Remove-Item Alias:\cd -Force
}
function cd {
  [CmdletBinding()]
  param(
    [Parameter(Position = 0)][string]$Path,
    [string]$LiteralPath,
    [string]$StackName,
    [switch]$PassThru
  )
  $PSBoundParameters['ErrorAction'] = 'Stop'
  Set-Location @PSBoundParameters
  Invoke-LocalProfile
}

function np {
  $installRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
  $checkoutFile = Join-Path $installRoot 'checkout.txt'
  $checkout = if ([IO.File]::Exists($checkoutFile)) {
    [IO.File]::ReadAllText($checkoutFile) 
  } else {
    Split-Path -Parent $installRoot 
  }
  $profilePath = Join-Path $checkout 'windows\PowerShell\profile.ps1'
  if (-not [IO.File]::Exists($profilePath)) {
    throw 'Checkout do Paranaues movido. Execute install_windows.ps1 -ProfileOnly no novo local.'
  }
  Push-Location -LiteralPath (Split-Path -Parent $profilePath) -ErrorAction Stop
  try {
    nvim $profilePath
    if (-not $?) {
      throw 'O Neovim encerrou com erro.' 
    }
    & pwsh -NoProfile -File (Join-Path $checkout 'install_windows.ps1') -ProfileOnly
    if (-not $?) {
      throw 'Falha ao atualizar a copia local do perfil.' 
    }
  } finally {
    Pop-Location
  }
  . $PROFILE.CurrentUserAllHosts
}

function npm {
  & "$env:ProgramFiles\nodejs\npm.cmd" @args
}

function npx {
  & "$env:ProgramFiles\nodejs\npx.cmd" @args
}

function git-cp {
  & git commit -m @args
  if ($LASTEXITCODE -eq 0) {
    & git push
  }
}

Set-Alias v nvim
Set-Alias lg lazygit

function cdf {
  [CmdletBinding()]
  param(
    [Parameter(Position = 0)]
    [string]$Path = $HOME
  )

  if ($Path -eq '-') {
    Set-Location -
    return
  }

  try {
    $base = (Resolve-Path -LiteralPath $Path -ErrorAction Stop).Path
  } catch {
    Write-Error "cdf: diretório inválido: $Path"
    return
  }

  $items = @($base)

  if (Get-Command fd -ErrorAction SilentlyContinue) {
    $subs = & fd . $base --type directory --max-depth 4 --hidden --follow --exclude .git 2>$null
    if ($subs) {
      $items += $subs
    }
  } else {
    $subs = Get-ChildItem -LiteralPath $base -Directory -Recurse -Depth 3 -Force -ErrorAction SilentlyContinue |
      Select-Object -ExpandProperty FullName
    if ($subs) {
      $items += $subs
    }
  }

  # O fzf roda o preview via cmd.exe e envolve {} em aspas duplas; por isso
  # o preview vive em um script .ps1 e recebe o caminho como argumento.
  $previewScript = Join-Path ([System.IO.Path]::GetTempPath()) 'cdf-preview.ps1'
  Set-Content -LiteralPath $previewScript -Encoding UTF8 -Value @'
param([string]$Dir)
Get-ChildItem -LiteralPath $Dir -Force -ErrorAction SilentlyContinue |
  Select-Object Mode, LastWriteTime, Name |
  Format-Table -AutoSize |
  Out-String -Width 200
'@
  $shell = (Get-Process -Id $PID).Path
  $preview = "`"$shell`" -NoLogo -NoProfile -File `"$previewScript`" {}"

  # Remove a barra final (exceto em raízes como D:\) para não escapar as aspas no preview
  $items = $items |
    Where-Object { $_ -and $_.Trim() } |
    ForEach-Object {
      $p = $_.Trim()
      if ($p.Length -gt 3) { $p.TrimEnd('\', '/') } else { $p }
    } |
    Select-Object -Unique

  $target = $items |
    fzf --prompt "Diretórios [$base]> " --height 80% --reverse --preview $preview |
    Select-Object -First 1

  if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($target)) {
    return
  }

  $target = $target.Trim()

  # Garante que o drive exista na sessão (PSDrive pode não conhecer drives montados depois)
  if ($target -match '^([A-Za-z]):' -and -not (Get-PSDrive -Name $Matches[1] -ErrorAction SilentlyContinue)) {
    New-PSDrive -Name $Matches[1] -PSProvider FileSystem -Root "$($Matches[1]):\" -Scope Global | Out-Null
  }

  Set-Location -LiteralPath $target
}

function nc {
  Set-Location -LiteralPath (Join-Path $env:LOCALAPPDATA 'nvim') -ErrorAction Stop
  nvim .
  Set-Location -
}

function open_splits {
  param([string]$ProfileName = "PowerShell")

  & wt -w 0 `
    new-tab     -p $ProfileName --title "PANE 1" ';' `
    split-pane  -V -p $ProfileName --title "PANE 2" ';' `
    split-pane  -H -p $ProfileName --title "PANE 3" ';' `
    focus-pane  -t 0 ';' `
    split-pane  -H -p $ProfileName --title "PANE 4"
}

function unzip {
  param (
    [Parameter(Mandatory = $true)]
    [string]$InputZip,

    [Parameter(Mandatory = $true)]
    [string]$OutputDir
  )

  Expand-Archive -Path $InputZip -DestinationPath $OutputDir -Force
}

function rmdirf {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path
  )

  if (-Not (Test-Path -LiteralPath $Path)) {
    Write-Host "❌ Caminho não encontrado: $Path" -ForegroundColor Red
    return
  }

  try {
    Remove-Item -LiteralPath $Path -Recurse -Force -ErrorAction Stop
    Write-Host "✅ Pasta removida: $Path" -ForegroundColor Green
  } catch {
    Write-Host "⚠️ Erro ao remover: $_" -ForegroundColor Yellow
  }
}

function tf {
  if (Test-Path "./terraform" -PathType Container) {
    terraform -chdir=terraform @args
  } else {
    terraform @args
  }
}
