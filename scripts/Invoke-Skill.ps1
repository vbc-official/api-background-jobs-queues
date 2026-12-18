<#
.SYNOPSIS
PowerShell runner for standalone skill repository api-background-jobs-queues.
#>
[CmdletBinding()]
param(
    [ValidateSet('Info', 'Checklist', 'Template', 'Validate', 'InstallLocal')]
    [string]$Mode = 'Info',
    [string]$Path = '',
    [string]$TargetDir = '.agents/skills/api-background-jobs-queues'
)

$ErrorActionPreference = 'Stop'
$SkillId = '034'
$SkillSlug = 'api-background-jobs-queues'
$RepoUrl = 'https://github.com/vbc-official/api-background-jobs-queues.git'

$RequiredInputs = @(
    @{ Field = 'Queue Backend'; Detail = 'BullMQ (Redis), SQS, RabbitMQ, Celery, Temporal, or PG-Boss.' },
    @{ Field = 'Job Types & SLAs'; Detail = 'Priority tiers, expected execution duration, and concurrency limits per tenant or external API.' },
    @{ Field = 'Retry & DLQ Policy'; Detail = 'Max retry attempts, backoff strategy, and alerting/replay workflow for DLQ items.' },
    @{ Field = 'Idempotency Mechanism'; Detail = 'How duplicate job executions are prevented from repeating side effects.' }
)
$Checklist = @(
    'Typed job payload schemas and enqueue/dequeue validation.',
    'Idempotent worker implementation with transient vs permanent error classification.',
    'Configured retry backoff, DLQ routing, and queue-lag alerts.',
    'Graceful SIGTERM shutdown handler verified in tests.'
)

switch ($Mode) {
    'Info' {
        [PSCustomObject]@{
            Id = $SkillId
            Slug = $SkillSlug
            Title = 'Reliable Background Job Queues, Dead-Letter Queues, and Workers'
            Category = 'Backend & API Architecture'
            RequiredInputs = $RequiredInputs.Count
            ChecklistItems = $Checklist.Count
            CloneCommand = "git clone $RepoUrl $TargetDir"
        } | Format-List
    }
    'Checklist' {
        for ($i = 0; $i -lt $Checklist.Count; $i++) {
            Write-Output ("{0}. [ ] {1}" -f ($i + 1), $Checklist[$i])
        }
    }
    'Template' {
        $outPath = if ($Path) { $Path } else { "$SkillSlug-input.json" }
        $tpl = [ordered]@{}
        foreach ($item in $RequiredInputs) { $tpl[$item.Field] = '' }
        $tpl | ConvertTo-Json -Depth 4 | Set-Content -Path $outPath -Encoding UTF8
        Write-Output "Created template at $outPath"
    }
    'Validate' {
        if (-not $Path -or -not (Test-Path $Path)) { throw "Provide an existing JSON file via -Path." }
        $payload = Get-Content -Path $Path -Raw -Encoding UTF8 | ConvertFrom-Json
        $missing = @()
        $present = @()
        foreach ($item in $RequiredInputs) {
            $f = $item.Field
            $val = $payload.$f
            if ($null -eq $val -or [string]::IsNullOrWhiteSpace([string]$val)) { $missing += $f } else { $present += $f }
        }
        [PSCustomObject]@{ Skill = $SkillSlug; Ready = ($missing.Count -eq 0); Present = $present; Missing = $missing } | ConvertTo-Json -Depth 4
        if ($missing.Count -gt 0) { exit 2 }
    }
    'InstallLocal' {
        git clone $RepoUrl $TargetDir
    }
}
