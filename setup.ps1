# Thin wrapper - delegates to the unified sync script in setup mode.
#
# Backwards compatibility: a leading non-flag arg is treated as a branch name and
# translated to `-Branch <name>` before being forwarded.

if ($args.Count -ge 1 -and ($args[0] -is [string]) -and ($args[0] -notlike '-*')) {
    $branchArg = $args[0]
    $remainingArgs = @($args | Select-Object -Skip 1)
    & "$PSScriptRoot\hooks\sync-graphql-migration.ps1" -Setup -Branch $branchArg @remainingArgs
} else {
    & "$PSScriptRoot\hooks\sync-graphql-migration.ps1" -Setup @args
}