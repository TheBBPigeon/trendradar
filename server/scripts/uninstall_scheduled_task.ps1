[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$TaskName = "TopicRadar Bilibili Collector"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$task = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
if ($null -eq $task) {
    Write-Output "Scheduled task '$TaskName' does not exist."
    exit 0
}

if ($PSCmdlet.ShouldProcess($TaskName, "Unregister TopicRadar collector task")) {
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
    Write-Output "Removed scheduled task '$TaskName'. Collector data and logs were kept."
}
