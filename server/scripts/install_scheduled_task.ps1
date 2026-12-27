[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$TaskName = "TopicRadar Bilibili Collector",

    [ValidatePattern('^(?:[01]\d|2[0-3]):[0-5]\d$')]
    [string]$At = "03:00",

    [string]$PythonPath = "",

    [string]$RepositoryRoot = "",

    [switch]$RunAsCurrentUser,

    [switch]$PublishDataBranch,

    [ValidateRange(1, 20)]
    [int]$MaxPages = 14,

    [ValidateRange(1, 1000)]
    [int]$MaxItems = 700,

    [ValidateRange(0, 365)]
    [int]$TagCacheDays = 30
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($RepositoryRoot)) {
    $RepositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
} else {
    $RepositoryRoot = (Resolve-Path $RepositoryRoot).Path
}

$entryPoint = Join-Path $RepositoryRoot "server\cli.py"
if (-not (Test-Path -LiteralPath $entryPoint -PathType Leaf)) {
    throw "server\cli.py was not found under $RepositoryRoot"
}

if ([string]::IsNullOrWhiteSpace($PythonPath)) {
    $pythonCommand = Get-Command python.exe -ErrorAction SilentlyContinue
    if ($null -eq $pythonCommand) {
        throw "Python 3.10+ was not found. Pass -PythonPath explicitly."
    }
    $PythonPath = $pythonCommand.Source
} else {
    $PythonPath = (Resolve-Path $PythonPath).Path
}

& $PythonPath -c "import sys; raise SystemExit(0 if sys.version_info >= (3, 10) else 1)"
if ($LASTEXITCODE -ne 0) {
    throw "The selected Python interpreter must be version 3.10 or newer: $PythonPath"
}

$parsedTime = [datetime]::ParseExact(
    $At,
    "HH:mm",
    [Globalization.CultureInfo]::InvariantCulture
)
$atTime = [datetime]::Today.Add($parsedTime.TimeOfDay)

$arguments = @(
    "-m",
    "server.cli",
    "run",
    "--max-pages",
    "$MaxPages",
    "--max-items",
    "$MaxItems",
    "--tag-cache-days",
    "$TagCacheDays"
)
if ($PublishDataBranch) {
    $arguments += "--publish"
}
$argumentLine = $arguments -join " "

$action = New-ScheduledTaskAction `
    -Execute $PythonPath `
    -Argument $argumentLine `
    -WorkingDirectory $RepositoryRoot

# A Daily trigger fires once every 24 hours at the configured local time.
$trigger = New-ScheduledTaskTrigger -Daily -At $atTime
$settings = New-ScheduledTaskSettingsSet `
    -StartWhenAvailable `
    -MultipleInstances IgnoreNew `
    -ExecutionTimeLimit (New-TimeSpan -Hours 6) `
    -RestartCount 3 `
    -RestartInterval (New-TimeSpan -Minutes 15) `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries

if ($RunAsCurrentUser) {
    $principal = New-ScheduledTaskPrincipal `
        -UserId "$env:USERDOMAIN\$env:USERNAME" `
        -LogonType Interactive `
        -RunLevel Highest
} else {
    $principal = New-ScheduledTaskPrincipal `
        -UserId "SYSTEM" `
        -LogonType ServiceAccount `
        -RunLevel Highest
}

$description = (
    "Collect Bilibili popular videos, tags and hotwords every 24 hours, " +
    "persist them to SQLite and rebuild the TopicRadar schema-2 static package."
)
if ($PublishDataBranch) {
    $description += " After a verified export, push the package to the data branch."
}

if ($PSCmdlet.ShouldProcess($TaskName, "Register a daily 24-hour TopicRadar collector task")) {
    Register-ScheduledTask `
        -TaskName $TaskName `
        -Action $action `
        -Trigger $trigger `
        -Settings $settings `
        -Principal $principal `
        -Description $description `
        -Force | Out-Null

    $task = Get-ScheduledTask -TaskName $TaskName
    $info = Get-ScheduledTaskInfo -TaskName $TaskName
    [pscustomobject]@{
        TaskName = $task.TaskName
        State = $task.State
        Interval = "Every 24 hours"
        DailyAt = $At
        Execute = $PythonPath
        Arguments = $argumentLine
        WorkingDirectory = $RepositoryRoot
        Principal = $principal.UserId
        NextRunTime = $info.NextRunTime
        PublishDataBranch = [bool]$PublishDataBranch
    }
}
