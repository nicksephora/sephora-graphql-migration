# sync-graphql-migration.ps1
#
# Single script for both first-time setup and daily auto-sync.
#   -Setup    Interactive first-time setup (registers hook)
#   -Local    Use current directory as source instead of cloning from remote
#   (default) Non-interactive hook mode (JSON output)
#
# Usage:
#   .\hooks\sync-graphql-migration.ps1 -Setup [-Branch main]
#   .\hooks\sync-graphql-migration.ps1 -Setup -Local
#   powershell -NoProfile -ExecutionPolicy Bypass -File ~/.claude/hooks/sync-graphql-migration.ps1

param(
  [switch]$Setup,
  [switch]$Local,
  [string]$Branch
)

$ErrorActionPreference = "Stop"

$repoDir              = if ($env:SEPHORA_WORKSPACE_ROOT) { "$env:SEPHORA_WORKSPACE_ROOT\sephora-graphql-migration" } else { "$HOME\workspace\sephora-graphql-migration" }
$enterpriseContextDir = if ($env:SEPHORA_WORKSPACE_ROOT) { "$env:SEPHORA_WORKSPACE_ROOT\sephora-enterprise-context" } else { "$HOME\workspace\sephora-enterprise-context" }
$repoUrlSsh           = "git@github.com:Sephora-US-SharedServices/sephora-graphql-migration.git"
$repoUrlHttps         = "https://github.com/Sephora-US-SharedServices/sephora-graphql-migration.git"
$branchName           = if ($Branch) { $Branch } elseif ($env:SEPHORA_GRAPHQL_MIGRATION_BRANCH) { $env:SEPHORA_GRAPHQL_MIGRATION_BRANCH } else { "main" }
$logFile              = "$HOME\.claude\hooks\hook-errors.log"
$settings             = "$HOME\.claude\settings.json"
$hookName             = "sephora-graphql-migration-sync"
$hookCmd              = "powershell -NoProfile -ExecutionPolicy Bypass -File `"$HOME\.claude\hooks\sync-graphql-migration.ps1`""
$hookStatus           = "Syncing sephora-graphql-migration..."

if ($Setup) {
  $ErrorActionPreference = "Stop"
  Write-Host "Sephora GraphQL Migration - Setup"
  Write-Host "==================================="
  if ($Local) {
    Write-Host "  Mode:   local (using current directory)"
  } else {
    Write-Host "  Branch: $branchName"
  }
  Write-Host ""
}

function Step($msg) { if ($Setup) { Write-Host $msg } }

function WriteJsonFile($path, $obj) {
  $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
  [System.IO.File]::WriteAllText($path, ($obj | ConvertTo-Json -Depth 10), $utf8NoBom)
}

try {
  # 0. Check Apollo Rover CLI
  $roverMinVersion = [version]"0.38.1"
  $roverFound = $false
  try {
    $roverOutput = rover --version 2>&1
    if ($roverOutput -match '(\d+\.\d+\.\d+)') {
      $roverFound = $true
      $roverVersion = [version]$Matches[1]
      if ($roverVersion -lt $roverMinVersion) {
        Write-Warning "Apollo Rover CLI $roverVersion is below minimum $roverMinVersion."
        Write-Warning "         Upgrade: iwr 'https://rover.apollo.dev/win/latest' | iex"
      }
    }
  } catch {
    # rover not on PATH; handled below
  }
  if (-not $roverFound) {
    if ($Setup) {
      Write-Host "Apollo Rover CLI not found. Installing..."
      try {
        Invoke-RestMethod 'https://rover.apollo.dev/win/latest' | Invoke-Expression
        Write-Host "  Rover installed. Restart shell or add %USERPROFILE%\.rover\bin to PATH."
      } catch {
        Write-Warning "  Rover install failed. Install manually: iwr 'https://rover.apollo.dev/win/latest' | iex"
      }
    } else {
      Write-Warning "Apollo Rover CLI not installed. Migration commands that require rover will fail."
    }
  }

  # 0b. Verify hard dependency on sephora-enterprise-context
  if (-not (Test-Path "$enterpriseContextDir\.git")) {
    if ($Setup) {
      Write-Error "sephora-enterprise-context is required but not found at $enterpriseContextDir. Set up the dependency first: git clone git@github.com:Sephora-US-SharedServices/sephora-enterprise-context.git $enterpriseContextDir; bash $enterpriseContextDir/setup.sh"
    } else {
      Write-Warning "sephora-enterprise-context not found at $enterpriseContextDir - migration agents will fail to read governance files"
    }
  }

  # 1. Resolve source directory
  if ($Local) {
    $repoDir = (Resolve-Path "$PSScriptRoot\..").Path
    Step "[1/4] Using local repo ($repoDir)..."
  } else {
    Step "[1/4] Syncing repository ($branchName)..."
    New-Item -ItemType Directory -Force -Path (Split-Path $repoDir) | Out-Null
    $prevEAP = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    if (Test-Path "$repoDir\.git") {
      Push-Location $repoDir
      git fetch origin $branchName 2>&1 | Out-Null
      git checkout $branchName 2>&1 | Out-Null
      git pull --ff-only origin $branchName 2>&1 | Out-Null
      Pop-Location
    } else {
      git clone -b $branchName $repoUrlSsh $repoDir 2>&1 | Out-Null
      if ($LASTEXITCODE -ne 0) {
        git clone -b $branchName $repoUrlHttps $repoDir 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0) {
          $ErrorActionPreference = $prevEAP
          throw "Failed to clone repository with both SSH and HTTPS"
        }
      }
    }
    $ErrorActionPreference = $prevEAP
  }

  # 2. Sync agents (additive)
  Step "[2/4] Syncing GraphQL migration agents..."
  $agentsTarget = "$HOME\.claude\agents"
  New-Item -ItemType Directory -Force -Path $agentsTarget | Out-Null
  Copy-Item -Recurse -Force "$repoDir\agents\*" $agentsTarget

  # 3. Sync the seph-migrate-to-graphql skill
  Step "[3/4] Syncing seph-migrate-to-graphql skill..."
  $skillDir = "$repoDir\skills\seph-migrate-to-graphql"
  $skillMd = Join-Path $skillDir "SKILL.md"
  if (Test-Path $skillMd) {
    $skillName = "seph-migrate-to-graphql"
    $content = Get-Content $skillMd -Raw
    if ($content -match '(?ms)^---\s*\n.*?^name:\s*(.+?)\s*$.*?^---') {
      $skillName = $Matches[1]
    }
    $skillTarget = "$HOME\.claude\skills\$skillName"
    New-Item -ItemType Directory -Force -Path $skillTarget | Out-Null
    Copy-Item -Recurse -Force "$skillDir\*" $skillTarget
  } else {
    Write-Warning "skills\seph-migrate-to-graphql\SKILL.md not found - skipping skill sync"
  }

  # 4. Self-update this script (skip in local mode)
  if ($Local) {
    Step "[4/4] Skipping hook script update (local mode)..."
  } else {
    Step "[4/4] Updating hook script..."
    $hooksTarget = "$HOME\.claude\hooks"
    New-Item -ItemType Directory -Force -Path $hooksTarget | Out-Null
    try {
      Copy-Item -Force "$repoDir\hooks\sync-graphql-migration.ps1" "$hooksTarget\sync-graphql-migration.ps1" -ErrorAction Stop
    } catch {
      # Ignore self-update failures
    }
  }

  if ($Setup) {
    if ($Local) {
      Write-Host ""
      Write-Host "Removing SessionStart hook (local mode)..."
      if ((Test-Path $settings)) {
        try {
          $existing = Get-Content $settings -Raw | ConvertFrom-Json
          if ($existing.PSObject.Properties['hooks'] -and $existing.hooks.PSObject.Properties['SessionStart']) {
            $filtered = @($existing.hooks.SessionStart | Where-Object {
              $entry = $_
              $nameMatch = ($entry.PSObject.Properties['name'] -and $entry.name -eq $hookName)
              $cmdMatch = ($entry.hooks | Where-Object { $_.command -match "sync-graphql-migration" })
              -not ($nameMatch -or $cmdMatch)
            })
            $existing.hooks.SessionStart = $filtered
            WriteJsonFile $settings $existing
            Write-Host "  Hook '$hookName' removed from $settings"
          } else {
            Write-Host "  No existing hook to remove."
          }
        } catch {
          Write-Host "  No existing hook to remove."
        }
      } else {
        Write-Host "  No existing hook to remove."
      }
      Write-Host "  Local setup will NOT auto-sync from remote on session start."
    } else {
      Write-Host ""
      Write-Host "Registering SessionStart hook..."
      New-Item -ItemType Directory -Force -Path "$HOME\.claude" | Out-Null

      $newHookEntry = @{
        name = $hookName
        hooks = @(@{ type = "command"; command = $hookCmd; statusMessage = $hookStatus })
      }

      if (Test-Path $settings) {
        $existing = Get-Content $settings -Raw | ConvertFrom-Json
        if (-not $existing.PSObject.Properties['hooks']) {
          $existing | Add-Member -MemberType NoteProperty -Name 'hooks' -Value ([PSCustomObject]@{})
        }
        if (-not $existing.hooks.PSObject.Properties['SessionStart']) {
          $existing.hooks | Add-Member -MemberType NoteProperty -Name 'SessionStart' -Value @()
        }
        $filtered = @($existing.hooks.SessionStart | Where-Object {
          $entry = $_
          $nameMatch = ($entry.PSObject.Properties['name'] -and $entry.name -eq $hookName)
          $cmdMatch = ($entry.hooks | Where-Object { $_.command -match "sync-graphql-migration" })
          -not ($nameMatch -or $cmdMatch)
        })
        $existing.hooks.SessionStart = $filtered + $newHookEntry
        WriteJsonFile $settings $existing
      } else {
        WriteJsonFile $settings @{ hooks = @{ SessionStart = @($newHookEntry) } }
      }
    }

    Write-Host ""
    Write-Host "Done!"
    $sourceLabel = if ($Local) { "$repoDir (local)" } else { "$repoDir (branch: $branchName)" }
    Write-Host "  Source:    $sourceLabel"
    Write-Host "  Agents:    $HOME\.claude\agents\sephora-gql-*"
    Write-Host "  Skill:     $HOME\.claude\skills\seph-migrate-to-graphql\"
    if ($Local) {
      Write-Host "  Hook:      removed (local mode - no auto-sync from remote)"
      Write-Host "  Sync:      manual only (re-run setup -Local to refresh)"
    } else {
      Write-Host "  Hook:      $HOME\.claude\hooks\sync-graphql-migration.ps1"
      Write-Host "  Settings:  $settings (SessionStart)"
      Write-Host "  Sync:      Every session start"
    }
    Write-Host ""
    Write-Host "  Dependency: sephora-enterprise-context at $enterpriseContextDir"
    Write-Host "  Restart Claude Code to activate."
  } else {
    Write-Output "{`"systemMessage`": `"GraphQL migration synced (branch: $branchName)`"}"
  }

} catch {
  $errorMsg = $_.Exception.Message
  $errorLine = $_.InvocationInfo.ScriptLineNumber
  try {
    New-Item -ItemType Directory -Force -Path (Split-Path $logFile) -ErrorAction SilentlyContinue | Out-Null
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    Add-Content -Path $logFile -Value "[$timestamp] [sync-graphql-migration] FAILED at line ${errorLine}: $errorMsg"
  } catch {}

  if ($Setup) {
    Write-Error "Setup failed at line ${errorLine}: $errorMsg"
  } else {
    Write-Output "{`"systemMessage`": `"GraphQL migration sync failed - see $logFile for details`"}"
  }
}