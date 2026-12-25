# Create release selects the Test-mode product artifact (…-TestApps-<ver>) as the
# TestApps asset. The Tests app is …-TestTestApps-<ver> on that same workflow run.
# Callers inject the GitHub lookups so the pipeline guard can run with no network.

function Get-BifrostField($Object, [string] $Name) {
    if ($null -eq $Object) { return $null }
    if ($Object -is [System.Collections.IDictionary]) {
        foreach ($key in @($Object.Keys)) {
            if ([string]$key -eq $Name) { return $Object[$key] }
        }
        return $null
    }
    $property = $Object.PSObject.Properties[$Name]
    if ($property) { return $property.Value }
    return $null
}

function ConvertTo-BifrostObjectList($Value) {
    if ($null -eq $Value) { return @() }
    $items = if ($Value -is [System.Array]) { $Value } else { @($Value) }
    return @($items | Where-Object { $null -ne $_ })
}

function Test-BifrostExpired($Value) {
    if ($null -eq $Value) { return $false }
    if ($Value -is [bool]) { return $Value }
    return ([string]$Value).Trim() -eq 'true'
}

function Get-BifrostRunArtifactList($Value) {
    if ($null -eq $Value) { return @() }
    if ($Value -is [System.Array]) { return ConvertTo-BifrostObjectList $Value }
    $hasArtifacts = $false
    $artifacts = $null
    if ($Value -is [System.Collections.IDictionary]) {
        foreach ($key in @($Value.Keys)) {
            if ([string]$key -eq 'artifacts') { $hasArtifacts = $true; $artifacts = $Value[$key] }
        }
    }
    elseif ($null -ne $Value.PSObject.Properties['artifacts']) {
        $hasArtifacts = $true
        $artifacts = $Value.PSObject.Properties['artifacts'].Value
    }
    if ($hasArtifacts) { return ConvertTo-BifrostObjectList $artifacts }
    return @()
}

# Reads the raw parsed values: Get-BifrostField returns through the pipeline, which unwraps
# one-element arrays, and ConvertTo-BifrostObjectList removes nulls.
function Test-BifrostReleaseInclude($Root) {
    if ($null -eq $Root) { return $false }
    $property = $Root.PSObject.Properties['include']
    if ($null -eq $property -or $property.Value -isnot [System.Array]) { return $false }
    foreach ($entry in $property.Value) {
        if ($entry -isnot [System.Management.Automation.PSCustomObject]) { return $false }
        $atype = $entry.PSObject.Properties['atype']
        if ($null -eq $atype) { return $false }
        # ConvertFrom-Json turns a JSON text that looks like a date into a DateTime.
        if ($atype.Value -isnot [string] -and $atype.Value -isnot [datetime]) { return $false }
        if ([string]::IsNullOrWhiteSpace([string]$atype.Value)) { return $false }
    }
    return $true
}

function Resolve-BifrostReleaseTestApps {
    param(
        [Parameter(Mandatory = $true)][string] $ArtifactsJson,
        [Parameter(Mandatory = $true)][scriptblock] $GetArtifact,
        [Parameter(Mandatory = $true)][scriptblock] $GetRunArtifacts
    )

    $malformed = 'Release artifacts JSON is malformed. Required shape: {"include":[{"name","url","atype","project"}]}.'
    try {
        $root = $ArtifactsJson | ConvertFrom-Json
    }
    catch {
        throw $malformed
    }
    if (-not (Test-BifrostReleaseInclude $root)) { throw $malformed }
    $include = ConvertTo-BifrostObjectList (Get-BifrostField $root 'include')

    $apps = @($include | Where-Object { (Get-BifrostField $_ 'atype') -eq 'Apps' })
    foreach ($entry in $apps) {
        $name = [string](Get-BifrostField $entry 'name')
        $url = [string](Get-BifrostField $entry 'url')
        $project = [string](Get-BifrostField $entry 'project')
        if ([string]::IsNullOrWhiteSpace($name) -or [string]::IsNullOrWhiteSpace($url) -or [string]::IsNullOrWhiteSpace($project)) {
            throw "Apps entry '$name' is missing required fields. Required fields: name, url, atype, project."
        }
    }

    $byProject = @{}
    foreach ($entry in $apps) {
        $project = [string](Get-BifrostField $entry 'project')
        if (-not $byProject.ContainsKey($project)) {
            $byProject[$project] = [System.Collections.Generic.List[object]]::new()
        }
        $byProject[$project].Add($entry)
    }
    foreach ($project in @($byProject.Keys)) {
        $group = $byProject[$project]
        if ($group.Count -le 1) { continue }
        $described = @($group | ForEach-Object { "'$(Get-BifrostField $_ 'name')' ($(Get-BifrostField $_ 'url'))" }) -join '; '
        throw "Duplicate Apps entries for project '$project': $described. Exactly one Apps entry per project is required."
    }

    $versionPattern = '\d+\.\d+\.\d+(?:\.\d+)?'
    $resolved = @{}
    foreach ($entry in $apps) {
        $name = [string](Get-BifrostField $entry 'name')
        $url = [string](Get-BifrostField $entry 'url').Trim()
        $project = [string](Get-BifrostField $entry 'project')
        if ($name -notmatch "-Apps-($versionPattern)$") {
            throw "Apps entry '$name' (project '$project') is malformed. Required format: <project>-<branch>-Apps-<version>."
        }
        $expected = [regex]::Replace($name, "-Apps-($versionPattern)$", '-TestTestApps-$1')
        $releaseName = [regex]::Replace($name, "-Apps-($versionPattern)$", '-TestApps-$1')
        if ($url -notmatch '/actions/artifacts/(\d+)/zip(?:\?.*)?$') {
            throw "Apps entry '$name' (project '$project') has a URL that cannot be parsed. Required format: .../actions/artifacts/<id>/zip. Expected TestTestApps artifact '$expected'."
        }
        $artifactId = $Matches[1]

        try {
            $metadata = & $GetArtifact $artifactId
        }
        catch {
            $inner = ($_.Exception.Message -replace '\s+', ' ').Trim()
            throw "GitHub artifact lookup failed for Apps entry '$name' (project '$project'). Expected TestTestApps artifact '$expected'. $inner"
        }
        $runId = [string](Get-BifrostField (Get-BifrostField $metadata 'workflow_run') 'id')
        if ([string]::IsNullOrWhiteSpace($runId)) {
            throw "GitHub artifact metadata for Apps entry '$name' (project '$project') has no workflow_run.id. Expected TestTestApps artifact '$expected'."
        }

        try {
            $runResult = & $GetRunArtifacts $runId $expected
        }
        catch {
            $inner = ($_.Exception.Message -replace '\s+', ' ').Trim()
            throw "GitHub run artifact lookup failed for Apps entry '$name' (project '$project'). Expected TestTestApps artifact '$expected'. $inner"
        }

        $found = @(Get-BifrostRunArtifactList $runResult | Where-Object { [string](Get-BifrostField $_ 'name') -eq $expected })
        $usable = @($found | Where-Object { -not (Test-BifrostExpired (Get-BifrostField $_ 'expired')) })
        if ($found.Count -eq 0) {
            throw "TestTestApps artifact '$expected' was not found in workflow run $runId for Apps entry '$name' (project '$project')."
        }
        if ($usable.Count -eq 0) {
            throw "TestTestApps artifact '$expected' in workflow run $runId is expired for Apps entry '$name' (project '$project')."
        }
        if ($usable.Count -gt 1) {
            throw "TestTestApps artifact '$expected' in workflow run $runId matched more than once for Apps entry '$name' (project '$project')."
        }
        $download = [string](Get-BifrostField $usable[0] 'archive_download_url')
        if ([string]::IsNullOrWhiteSpace($download)) {
            throw "TestTestApps artifact '$expected' in workflow run $runId has no archive_download_url for Apps entry '$name' (project '$project')."
        }
        $resolved[$project] = [pscustomobject]@{
            name    = $releaseName
            url     = $download
            atype   = 'TestApps'
            project = $project
        }
    }

    $appsProjects = [System.Collections.Generic.HashSet[string]]::new([string[]]@($resolved.Keys))
    foreach ($entry in $include) {
        if ((Get-BifrostField $entry 'atype') -ne 'TestApps') { continue }
        $project = [string](Get-BifrostField $entry 'project')
        if (-not $appsProjects.Contains($project)) {
            $entryName = [string](Get-BifrostField $entry 'name')
            throw "TestApps entry '$entryName' (project '$project') has no Apps entry to resolve. Expected one Apps entry for that project."
        }
    }

    $projectsWithLegacy = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($entry in $include) {
        if ((Get-BifrostField $entry 'atype') -ne 'TestApps') { continue }
        $project = [string](Get-BifrostField $entry 'project')
        if ($resolved.ContainsKey($project)) { [void]$projectsWithLegacy.Add($project) }
    }

    $emitted = [System.Collections.Generic.HashSet[string]]::new()
    $output = [System.Collections.Generic.List[object]]::new()
    foreach ($entry in $include) {
        $atype = [string](Get-BifrostField $entry 'atype')
        $project = [string](Get-BifrostField $entry 'project')
        $isResolved = $resolved.ContainsKey($project)
        if ($atype -eq 'TestApps' -and $isResolved) {
            if (-not $emitted.Contains($project)) {
                $output.Add($resolved[$project])
                [void]$emitted.Add($project)
            }
            continue
        }
        $output.Add($entry)
        if ($atype -eq 'Apps' -and $isResolved -and -not $projectsWithLegacy.Contains($project) -and -not $emitted.Contains($project)) {
            $output.Add($resolved[$project])
            [void]$emitted.Add($project)
        }
    }

    $ordered = [ordered]@{}
    foreach ($property in $root.PSObject.Properties) {
        if ($property.Name -eq 'include') { $ordered['include'] = @($output) }
        else { $ordered[$property.Name] = $property.Value }
    }
    if (-not $ordered.Contains('include')) { $ordered['include'] = @($output) }
    return ($ordered | ConvertTo-Json -Depth 30 -Compress)
}
