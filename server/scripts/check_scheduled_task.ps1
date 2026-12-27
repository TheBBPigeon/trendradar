[CmdletBinding()]
param(
    [string]$TaskName = "TopicRadar Bilibili Collector"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$task = Get-ScheduledTask -TaskName $TaskName -ErrorAction Stop
$info = Get-ScheduledTaskInfo -TaskName $TaskName -ErrorAction Stop
$action = $task.Actions | Select-Object -First 1
$trigger = $task.Triggers | Select-Object -First 1

[pscustomobject]@{
    TaskName = $task.TaskName
    State = $task.State
    Trigger = $trigger.CimClass.CimClassName
    StartBoundary = $trigger.StartBoundary
    DaysInterval = $trigger.DaysInterval
    Execute = $action.Execute
    Arguments = $action.Arguments
    WorkingDirectory = $action.WorkingDirectory
    LastRunTime = $info.LastRunTime
    LastTaskResult = $info.LastTaskResult
    NextRunTime = $info.NextRunTime
    MissedRuns = $info.NumberOfMissedRuns
}
