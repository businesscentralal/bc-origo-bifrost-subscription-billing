param([string] $ProjectPath = (Split-Path -Parent $PSScriptRoot))

$ErrorActionPreference = 'Stop'
$failures = [Collections.Generic.List[string]]::new()

function Require([bool] $Condition, [string] $Message) {
    if (!$Condition) { $failures.Add($Message) }
}

function Read-ProjectFile([string] $RelativePath) {
    Get-Content -LiteralPath (Join-Path $ProjectPath $RelativePath) -Raw
}

# Read the existing indentation-based AL-Go job layout. Unexpected layout fails
# the contract checks instead of accepting a template update without review.
function Get-YamlBlock([string] $Text, [string] $Key, [int] $Indent) {
    $lines = $Text -split '\r?\n'
    $pattern = '^' + (' ' * $Indent) + [regex]::Escape($Key) + ':[ \t]*(?:#.*)?$'
    for ($index = 0; $index -lt $lines.Count; $index++) {
        if ($lines[$index] -notmatch $pattern) { continue }
        $end = $index + 1
        while ($end -lt $lines.Count) {
            $line = $lines[$end]
            if ($line.Trim() -and ($line.Length - $line.TrimStart().Length) -le $Indent) { break }
            $end++
        }
        return ($lines[$index..($end - 1)] -join "`n")
    }
    return ''
}

foreach ($workflowName in @('CICD.yaml', 'PullRequestHandler.yaml')) {
    $workflow = Read-ProjectFile ".github/workflows/$workflowName"
    $build = Get-YamlBlock $workflow 'Build' 2
    $initialization = Get-YamlBlock $workflow 'Initialization' 2
    $create = Get-YamlBlock $workflow 'CustomJob-CreateAlpaca-Container' 2
    $cleanup = Get-YamlBlock $workflow 'CustomJob-RemoveAlpaca-Container' 2
    Require ($build -match 'uses: \./\.github/workflows/_BuildSharedALGoProject\.yaml') "$workflowName must call the sequential Default/Test workflow."
    Require ($build -match 'include:.*sharedBuildOrderJson') "$workflowName must build the filtered per-project plan."
    Require ($initialization -match 'sharedBuildOrderJson:' -and $initialization -match 'id: sharedPlan' -and $initialization -match 'Get-SharedAlpacaBuildOrder\.ps1') "$workflowName must generate and expose the shared creation plan."
    Require ($create -match 'buildOrderJson:.*sharedBuildOrderJson') "$workflowName must create only the shared Default container."
    Require ($cleanup -match 'if: always\(\)' -and $cleanup -match "CustomJob-Alpaca-Initialization.result == 'success'" -and $cleanup -match "CustomJob-CreateAlpaca-Container.result != 'skipped'") "$workflowName must clean up after partial creation, failed builds and cancellation."
    foreach ($variableName in @('ALGoOrgSettings', 'ALGoRepoSettings')) {
        Require ($workflow -match ('(?m)^  ' + $variableName + ':')) "$workflowName must retain $variableName."
    }
    if ($workflowName -eq 'CICD.yaml') { Require ($build -match 'signArtifacts: true') 'CI/CD must request signing of the Default artifacts.' }
}

$wrapper = Read-ProjectFile '.github/workflows/_BuildSharedALGoProject.yaml'
$default = Get-YamlBlock $wrapper 'Default' 2
$test = Get-YamlBlock $wrapper 'Test' 2
Require ($default -match 'buildMode: Default' -and $default -match 'sharedContainer: true') 'Default must retain the shared container.'
Require ($test -match 'needs:\s*\[ Default \]' -and $test -match 'buildMode: Test') 'Test must wait for successful Default.'
Require ($test -match 'expectedContainerId:.*needs.Default.outputs.containerId' -and $test -match 'sharedContainer: true') 'Test must reuse the physical container reported by Default.'

$phase = Read-ProjectFile '.github/workflows/_BuildALGoProject.yaml'
$on = Get-YamlBlock $phase 'on' 0
$call = Get-YamlBlock $on 'workflow_call' 2
$inputs = Get-YamlBlock $call 'inputs' 4
$outputs = Get-YamlBlock $call 'outputs' 4
Require ($inputs -match '(?m)^      sharedContainer:' -and $inputs -match '(?m)^      expectedContainerId:') 'The phase workflow must accept the shared-container inputs.'
Require ($outputs -match '(?m)^      containerId:' -and $phase -match 'containerId=\$\(\$env:BIFROST_CONTAINER_ID\)') 'Default must expose its physical container identity.'
Require ($phase -match 'BIFROST_SHARED_CONTAINER:.*inputs.sharedContainer' -and $phase -match 'BIFROST_EXPECTED_CONTAINER_ID:.*inputs.expectedContainerId') 'The build step must pass the shared identity variables to the pipeline.'
Require ($phase -match 'Test-SharedAlpacaContainer\.ps1') 'The build must execute the functional shared-container checks.'
$phaseCleanup = Get-YamlBlock $phase 'CustomJob-Alpaca-RemoveContainers' 2
Require ($phaseCleanup -match '!inputs.sharedContainer') 'Shared phases must defer cleanup until both phases finish.'

$parseTokens = $null; $parseErrors = $null
$pipelineAst = [Management.Automation.Language.Parser]::ParseInput((Read-ProjectFile '.AL-Go/PipelineInitialize.ps1'), [ref]$parseTokens, [ref]$parseErrors)
Require ($parseErrors.Count -eq 0) 'PipelineInitialize.ps1 must parse.'
$pipelineCalls = @($pipelineAst.FindAll({ param($node) $node -is [Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() })
Require ('Initialize-BifrostSharedContainer' -in $pipelineCalls) 'Initialization must select and verify the shared container.'
$sharedContainer = Read-ProjectFile 'tools/SharedAlpacaContainer.ps1'
Require ($sharedContainer -match 'Set-BifrostReadyWaitTimeout -ScriptsPath \$ScriptsPath') 'Initialization must bound the Alpaca readiness wait before the container is used.'
Require ($sharedContainer -match 'BifrostReadyWaitTimeoutMinutes = 10') 'The Test readiness wait must fail after 10 minutes.'
Require ($sharedContainer -match 'Invoke-BifrostSkipReplayedReadyLog') 'A reused Test container must be able to skip the replayed ready-log line.'
Require ('Invoke-BifrostSharedPublish' -in $pipelineCalls) 'Publishing must enforce Test production-app republish before the test app.'
$pipelineVariables = @($pipelineAst.FindAll({ param($node) $node -is [Management.Automation.Language.VariableExpressionAst] }, $true) | ForEach-Object { $_.VariablePath.UserPath })
# Feature apps strip before Alpaca initialization; Orchestrator chains PreCompileApp instead.
$initialStrip = (Read-ProjectFile '.AL-Go/PipelineInitialize.ps1') -split 'Write-Host "::group::PipelineInitialize"', 2 | Select-Object -First 1
$stripsBeforeInitialization = $initialStrip -match '(?m)^if \(\$env:BuildMode -ne ''Test''\)' -and $initialStrip -match "Properties\.Remove\('internalsVisibleTo'\)" -and $initialStrip -match 'Set-Content -LiteralPath \$appJsonPath'
$chainsCompileHook = 'AlGoPreCompileApp' -in $pipelineVariables -and 'BifrostAlpacaPreCompileApp' -in $pipelineVariables
Require ($stripsBeforeInitialization -or $chainsCompileHook) 'Default must retain its early internals strip or original compile-hook chain.'

$sync = Read-ProjectFile '.github/workflows/_AlpacaSyncConfigs.yaml'
$readSettings = $sync.IndexOf('/ReadSettings@', [StringComparison]::Ordinal)
$readSecrets = $sync.IndexOf('/ReadSecrets@', [StringComparison]::Ordinal)
Require ($readSettings -ge 0 -and $readSecrets -gt $readSettings) 'Settings sync must load merged settings before reading secrets.'

$settings = Read-ProjectFile '.AL-Go/settings.json' | ConvertFrom-Json
$testSettings = @($settings.conditionalSettings | Where-Object { 'Test' -in $_.buildModes })
$defaultSettings = @($settings.conditionalSettings | Where-Object { 'Default' -in $_.buildModes })
Require ($testSettings.settings.skipUpgrade -contains $true) 'Test must skip deployment of the previous release.'
Require (!$settings.skipUpgrade -and !($defaultSettings.settings.skipUpgrade -contains $true)) 'Default must retain upgrade validation.'

# AC11 (repoVersion stays 1.0.5) is a candidate-only check of this pull request.
# It is intentionally not a persistent guard: the next version bump must still pass.

function Get-PipelineSteps([string] $JobBlock) {
    $parsed = @()
    $current = $null
    foreach ($line in ($JobBlock -split '\r?\n')) {
        if ($line -match '^      - name:\s*[''"]?(.*?)[''"]?\s*$') {
            if ($current) { $parsed += ,$current }
            $current = [pscustomobject]@{ Name = $Matches[1].Trim(); Text = $line }
        }
        elseif ($null -ne $current) {
            $current.Text += "`n$line"
        }
    }
    if ($current) { $parsed += ,$current }
    return $parsed
}

function Get-StepKeyLines([string] $StepText) {
    return @(($StepText -split '\r?\n') | Where-Object { $_ -match '^        [A-Za-z0-9_-]+:' })
}

function Test-CreateReleaseTestAppsContract([string] $CreateReleaseYaml, [string] $PipelineYaml) {
    $permissions = Get-YamlBlock $CreateReleaseYaml 'permissions' 0
    Require ($permissions -match '(?m)^  actions: read\s*$') 'CreateRelease permissions must keep actions: read.'
    Require ($permissions -match '(?m)^  contents: write\s*$') 'CreateRelease permissions must keep contents: write.'
    Require ($permissions -match '(?m)^  id-token: write\s*$') 'CreateRelease permissions must keep id-token: write.'
    Require ($permissions -match '(?m)^  pull-requests: write\s*$') 'CreateRelease permissions must keep pull-requests: write.'
    Require ($permissions -notmatch 'write-all') 'CreateRelease permissions must not grant write-all.'
    Require ($permissions -notmatch '(?m)^  actions: write\s*$') 'CreateRelease permissions must not grant actions: write.'

    $job = Get-YamlBlock $CreateReleaseYaml 'CreateRelease' 2
    Require ($job -match '(?m)^      artifacts:\s*\$\{\{\s*steps\.bifrostTestAppsAsset\.outputs\.artifacts\s*\}\}\s*$') 'The CreateRelease job output artifacts must come from step bifrostTestAppsAsset.'
    $steps = @(Get-PipelineSteps $job)
    $determine = -1; $resolver = -1; $create = -1
    for ($index = 0; $index -lt $steps.Count; $index++) {
        if ($steps[$index].Text -match '(?m)^        id:\s*determineArtifactsForRelease\s*$') { $determine = $index }
        if ($steps[$index].Text -match '(?m)^        id:\s*bifrostTestAppsAsset\s*$') { $resolver = $index }
        if ($steps[$index].Text -match '(?m)^        id:\s*createrelease\s*$') { $create = $index }
    }
    Require ($determine -ge 0 -and $resolver -gt $determine -and $create -gt $resolver) 'CreateRelease must run step bifrostTestAppsAsset after Determine artifacts for release and before Create release.'
    if ($resolver -ge 0) {
        $resolverKeys = Get-StepKeyLines $steps[$resolver].Text
        Require (-not ($resolverKeys -match '^        if:')) 'The TestApps resolver step must not set if:.'
        Require (-not ($resolverKeys -match '^        continue-on-error:')) 'The TestApps resolver step must not set continue-on-error.'
        Require ($steps[$resolver].Text -match 'exit 1' -and $steps[$resolver].Text -match '::error::') 'The TestApps resolver step must emit ::error:: and exit non-zero when resolution fails.'
        Require ($steps[$resolver].Text -match 'Resolve-BifrostReleaseTestApps\.ps1') 'The TestApps resolver step must dot-source tools/Resolve-BifrostReleaseTestApps.ps1.'
    }
    if ($create -ge 0) {
        $createKeys = Get-StepKeyLines $steps[$create].Text
        Require (-not ($createKeys -match '^        if:')) 'The Create release step must have no if: so a resolver failure skips the release write.'
    }

    $on = Get-YamlBlock $PipelineYaml 'on' 0
    $pullRequest = Get-YamlBlock $on 'pull_request' 2
    $push = Get-YamlBlock $on 'push' 2
    Require ($pullRequest -match 'tools/Resolve-BifrostReleaseTestApps\.ps1') 'BifrostPipeline pull_request paths must include the TestApps resolver.'
    Require ($push -match 'tools/Resolve-BifrostReleaseTestApps\.ps1') 'BifrostPipeline push paths must include the TestApps resolver.'
}

Test-CreateReleaseTestAppsContract (Read-ProjectFile '.github/workflows/CreateRelease.yaml') (Read-ProjectFile '.github/workflows/BifrostPipeline.yaml')

. (Join-Path $PSScriptRoot 'Resolve-BifrostReleaseTestApps.ps1')

function New-ReleaseEntry([string] $Name, [string] $Url, [string] $Atype, [string] $Project) {
    [pscustomobject]@{ name = $Name; url = $Url; atype = $Atype; project = $Project }
}

function Get-ReleaseInclude([string] $Json) {
    return @(ConvertTo-BifrostObjectList (($Json | ConvertFrom-Json).include))
}

function Assert-Release([bool] $Condition, [string] $Message) {
    if (-not $Condition) { throw $Message }
}

function Invoke-ReleaseScenario([string] $Name, [scriptblock] $Body) {
    try { & $Body }
    catch { $failures.Add("${Name}: $($_.Exception.Message)") }
}

function New-SameRunLookup([string] $RunId, [string] $ExpectedName, [string] $DownloadUrl, [bool] $Expired = $false) {
    $artifactCalls = [System.Collections.Generic.List[object]]::new()
    $runCalls = [System.Collections.Generic.List[object]]::new()
    $getArtifact = {
        param($ArtifactId)
        $artifactCalls.Add($ArtifactId)
        [pscustomobject]@{ id = $ArtifactId; workflow_run = [pscustomobject]@{ id = $RunId; head_sha = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa' } }
    }.GetNewClosure()
    $getRunArtifacts = {
        param($RequestedRunId, $RequestedName)
        $runCalls.Add([pscustomobject]@{ run = [string]$RequestedRunId; name = [string]$RequestedName })
        if ([string]$RequestedRunId -ne [string]$RunId -or $RequestedName -ne $ExpectedName) {
            return [pscustomobject]@{ artifacts = @() }
        }
        [pscustomobject]@{
            artifacts = @(
                [pscustomobject]@{
                    name = $ExpectedName
                    expired = $Expired
                    archive_download_url = $DownloadUrl
                }
            )
        }
    }.GetNewClosure()
    [pscustomobject]@{ GetArtifact = $getArtifact; GetRunArtifacts = $getRunArtifacts; ArtifactCalls = $artifactCalls; RunCalls = $runCalls }
}

$project = 'bc-origo-bifrost-subscription-billing'
$appsName = "$project-main-Apps-1.0.5.81"
$legacyName = "$project-main-TestApps-1.0.5.81"
$expectedName = "$project-main-TestTestApps-1.0.5.81"
$appsUrl = 'https://api.github.com/repos/businesscentralal/bc-origo-bifrost-subscription-billing/actions/artifacts/101/zip'
$legacyUrl = 'https://api.github.com/repos/businesscentralal/bc-origo-bifrost-subscription-billing/actions/artifacts/202/zip'
$testsUrl = 'https://example.test/artifacts/tests-app.zip'
$dependency = New-ReleaseEntry "$project-main-Dependencies-1.0.5.81" 'https://example.test/dependencies.zip' 'Dependencies' $project

Invoke-ReleaseScenario 'Scenario_AC01_SameRunTestTestApps' {
    $lookup = New-SameRunLookup '4242' $expectedName $testsUrl
    $inputEntries = @(
        (New-ReleaseEntry $appsName $appsUrl 'Apps' $project),
        $dependency,
        (New-ReleaseEntry $legacyName $legacyUrl 'TestApps' $project)
    )
    $json = Resolve-BifrostReleaseTestApps -ArtifactsJson (@{ include = $inputEntries } | ConvertTo-Json -Depth 6 -Compress) -GetArtifact $lookup.GetArtifact -GetRunArtifacts $lookup.GetRunArtifacts
    $result = @(Get-ReleaseInclude $json)
    $testApps = @($result | Where-Object { $_.atype -eq 'TestApps' })
    Assert-Release ($testApps.Count -eq 1) "expected one TestApps entry, got $($testApps.Count)"
    Assert-Release ($testApps[0].url -eq $testsUrl) "AC01 url was '$($testApps[0].url)'"
    Assert-Release ($testApps[0].name -eq $legacyName) "AC02 name was '$($testApps[0].name)'"
    Assert-Release ($testApps[0].project -eq $project) 'TestApps project changed'
    $kept = @($result | Where-Object { $_.atype -eq 'Dependencies' })
    Assert-Release ($kept.Count -eq 1 -and $kept[0].name -eq $dependency.name -and $kept[0].url -eq $dependency.url) 'an unrelated entry changed'
    $apps = @($result | Where-Object { $_.atype -eq 'Apps' })
    Assert-Release ($apps.Count -eq 1 -and $apps[0].url -eq $appsUrl -and $apps[0].name -eq $appsName) 'the Apps entry changed'
    Assert-Release ($lookup.RunCalls.Count -eq 1 -and $lookup.RunCalls[0].run -eq '4242' -and $lookup.RunCalls[0].name -eq $expectedName) 'the lookup did not request the same run and expected TestTestApps name'
}

Invoke-ReleaseScenario 'Scenario_AC03_NoLegacyEntry' {
    $lookup = New-SameRunLookup '7' $expectedName $testsUrl
    $inputEntries = @(
        (New-ReleaseEntry $appsName $appsUrl 'Apps' $project),
        $dependency
    )
    $json = Resolve-BifrostReleaseTestApps -ArtifactsJson (@{ include = $inputEntries } | ConvertTo-Json -Depth 6 -Compress) -GetArtifact $lookup.GetArtifact -GetRunArtifacts $lookup.GetRunArtifacts
    $result = @(Get-ReleaseInclude $json)
    $testApps = @($result | Where-Object { $_.atype -eq 'TestApps' -and $_.project -eq $project })
    Assert-Release ($testApps.Count -eq 1) "expected the missing TestApps entry to be added, got $($testApps.Count)"
    Assert-Release ($testApps[0].url -eq $testsUrl -and $testApps[0].name -eq $legacyName) 'the added TestApps entry is not the Tests app under the TestApps name'
    $kept = @($result | Where-Object { $_.atype -eq 'Dependencies' })
    Assert-Release ($kept.Count -eq 1 -and $kept[0].url -eq $dependency.url) 'an unrelated entry changed'
    Assert-Release ($result.Count -eq 3) "expected Apps, Dependencies and one TestApps, got $($result.Count)"
}

Invoke-ReleaseScenario 'Scenario_AC04_OtherRunSameSha' {
    $artifactCalls = [System.Collections.Generic.List[object]]::new()
    $runCalls = [System.Collections.Generic.List[object]]::new()
    $getArtifact = {
        param($ArtifactId)
        $artifactCalls.Add([string]$ArtifactId)
        [pscustomobject]@{ id = $ArtifactId; workflow_run = [pscustomobject]@{ id = 'A'; head_sha = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb' } }
    }.GetNewClosure()
    $getRunArtifacts = {
        param($RequestedRunId, $RequestedName)
        $runCalls.Add([pscustomobject]@{ run = [string]$RequestedRunId; name = [string]$RequestedName })
        if ([string]$RequestedRunId -eq 'B' -and $RequestedName -eq $expectedName) {
            return [pscustomobject]@{ artifacts = @([pscustomobject]@{ name = $expectedName; expired = $false; archive_download_url = 'https://example.test/other-run.zip' }) }
        }
        return [pscustomobject]@{ artifacts = @() }
    }.GetNewClosure()
    $inputJson = @{ include = @((New-ReleaseEntry $appsName $appsUrl 'Apps' $project)) } | ConvertTo-Json -Depth 6 -Compress
    $threw = $false
    try {
        Resolve-BifrostReleaseTestApps -ArtifactsJson $inputJson -GetArtifact $getArtifact -GetRunArtifacts $getRunArtifacts | Out-Null
    }
    catch {
        $threw = $true
        Assert-Release ($_.Exception.Message -match [regex]::Escape($expectedName)) "AC04 diagnostic did not name the expected artifact: $($_.Exception.Message)"
    }
    Assert-Release $threw 'AC04 returned JSON for an artifact that belongs to another run'
    Assert-Release ($runCalls.Count -eq 1 -and $runCalls[0].run -eq 'A' -and $runCalls[0].name -eq $expectedName) "AC04 requested '$($runCalls | ConvertTo-Json -Compress)' instead of only run A and the expected name"
    Assert-Release ($artifactCalls.Count -eq 1 -and $artifactCalls[0] -eq '101') 'AC04 did not look up only the selected Apps artifact'
}

Invoke-ReleaseScenario 'Scenario_AC05_Missing' {
    $lookup = New-SameRunLookup '11' 'some-other-name' $testsUrl
    $inputJson = @{ include = @((New-ReleaseEntry $appsName $appsUrl 'Apps' $project)) } | ConvertTo-Json -Depth 6 -Compress
    $threw = $false
    try { Resolve-BifrostReleaseTestApps -ArtifactsJson $inputJson -GetArtifact $lookup.GetArtifact -GetRunArtifacts $lookup.GetRunArtifacts | Out-Null }
    catch {
        $threw = $true
        Assert-Release ($_.Exception.Message -match [regex]::Escape($expectedName)) "AC05 diagnostic did not name the expected artifact: $($_.Exception.Message)"
    }
    Assert-Release $threw 'AC05 did not throw when the selected run has no TestTestApps artifact'
}

Invoke-ReleaseScenario 'Scenario_AC06_Expired' {
    $lookup = New-SameRunLookup '12' $expectedName $testsUrl $true
    $inputJson = @{ include = @((New-ReleaseEntry $appsName $appsUrl 'Apps' $project)) } | ConvertTo-Json -Depth 6 -Compress
    $threw = $false
    try { Resolve-BifrostReleaseTestApps -ArtifactsJson $inputJson -GetArtifact $lookup.GetArtifact -GetRunArtifacts $lookup.GetRunArtifacts | Out-Null }
    catch {
        $threw = $true
        Assert-Release ($_.Exception.Message -match [regex]::Escape($expectedName) -and $_.Exception.Message -match 'expired') "AC06 diagnostic was: $($_.Exception.Message)"
    }
    Assert-Release $threw 'AC06 did not throw for an expired TestTestApps artifact'
}

Invoke-ReleaseScenario 'Scenario_AC07_LookupError' {
    $inputJson = @{ include = @((New-ReleaseEntry $appsName $appsUrl 'Apps' $project)) } | ConvertTo-Json -Depth 6 -Compress
    $metadataFailed = $false
    try {
        Resolve-BifrostReleaseTestApps -ArtifactsJson $inputJson -GetArtifact { param($ArtifactId) throw 'metadata down' } -GetRunArtifacts { param($RunId, $Name) throw 'run list should not be called' } | Out-Null
    }
    catch {
        $metadataFailed = $true
        Assert-Release ($_.Exception.Message -match [regex]::Escape($expectedName) -and $_.Exception.Message -match 'metadata down') "AC07 metadata diagnostic was: $($_.Exception.Message)"
    }
    Assert-Release $metadataFailed 'AC07 metadata lookup did not throw'
    $runFailed = $false
    $getArtifact = { param($ArtifactId) [pscustomobject]@{ workflow_run = [pscustomobject]@{ id = 77 } } }
    try {
        Resolve-BifrostReleaseTestApps -ArtifactsJson $inputJson -GetArtifact $getArtifact -GetRunArtifacts { param($RunId, $Name) throw 'run list down' } | Out-Null
    }
    catch {
        $runFailed = $true
        Assert-Release ($_.Exception.Message -match [regex]::Escape($expectedName) -and $_.Exception.Message -match 'run list down') "AC07 run-list diagnostic was: $($_.Exception.Message)"
    }
    Assert-Release $runFailed 'AC07 run-artifact lookup did not throw'
}

Invoke-ReleaseScenario 'Scenario_DuplicateApps_SameProject' {
    $secondUrl = 'https://api.github.com/repos/businesscentralal/bc-origo-bifrost-subscription-billing/actions/artifacts/303/zip'
    $secondName = "$project-main-Apps-1.0.5.82"
    $inputJson = @{ include = @(
            (New-ReleaseEntry $appsName $appsUrl 'Apps' $project),
            (New-ReleaseEntry $secondName $secondUrl 'Apps' $project)
        ) } | ConvertTo-Json -Depth 6 -Compress
    $state = @{ called = $false }
    $mark = { param($First, $Second) $state.called = $true }.GetNewClosure()
    try {
        Resolve-BifrostReleaseTestApps -ArtifactsJson $inputJson -GetArtifact $mark -GetRunArtifacts $mark | Out-Null
        throw 'duplicate Apps entries were accepted'
    }
    catch {
        Assert-Release ($_.Exception.Message -match 'Duplicate Apps entries') $_.Exception.Message
        Assert-Release ($_.Exception.Message -match [regex]::Escape($project)) $_.Exception.Message
        Assert-Release ($_.Exception.Message -match [regex]::Escape($appsName) -and $_.Exception.Message -match [regex]::Escape($secondName)) $_.Exception.Message
        Assert-Release ($_.Exception.Message -match [regex]::Escape($appsUrl) -and $_.Exception.Message -match [regex]::Escape($secondUrl)) $_.Exception.Message
    }
    Assert-Release (-not $state.called) 'duplicate Apps entries were sent to the artifact API'
}

Invoke-ReleaseScenario 'Scenario_TwoProjects_Independent' {
    $other = 'other-project'
    $otherApps = "$other-main-Apps-1.0.5.20"
    $otherExpected = "$other-main-TestTestApps-1.0.5.20"
    $otherRelease = "$other-main-TestApps-1.0.5.20"
    $otherAppsUrl = 'https://api.github.com/repos/example/other/actions/artifacts/808/zip'
    $otherDownload = 'https://example.test/other-tests.zip'
    $otherDependency = New-ReleaseEntry "$other-main-Dependencies-1.0.5.20" 'https://example.test/other-dependencies.zip' 'Dependencies' $other
    $getArtifact = {
        param($ArtifactId)
        $run = if ([string]$ArtifactId -eq '101') { '100' } else { '200' }
        [pscustomobject]@{ workflow_run = [pscustomobject]@{ id = $run } }
    }
    $getRunArtifacts = {
        param($RequestedRunId, $RequestedName)
        $download = if ($RequestedName -eq $expectedName) { $testsUrl } else { $otherDownload }
        [pscustomobject]@{ artifacts = @([pscustomobject]@{ name = $RequestedName; expired = $false; archive_download_url = $download }) }
    }
    $inputJson = @{ include = @(
            (New-ReleaseEntry $appsName $appsUrl 'Apps' $project),
            (New-ReleaseEntry $legacyName $legacyUrl 'TestApps' $project),
            $dependency,
            (New-ReleaseEntry $otherApps $otherAppsUrl 'Apps' $other),
            $otherDependency
        ) } | ConvertTo-Json -Depth 6 -Compress
    $result = @(Get-ReleaseInclude (Resolve-BifrostReleaseTestApps -ArtifactsJson $inputJson -GetArtifact $getArtifact -GetRunArtifacts $getRunArtifacts))
    $first = @($result | Where-Object { $_.atype -eq 'TestApps' -and $_.project -eq $project })
    $second = @($result | Where-Object { $_.atype -eq 'TestApps' -and $_.project -eq $other })
    Assert-Release ($first.Count -eq 1 -and $first[0].url -eq $testsUrl -and $first[0].name -eq $legacyName) 'the first project was not resolved on its own'
    Assert-Release ($second.Count -eq 1 -and $second[0].url -eq $otherDownload -and $second[0].name -eq $otherRelease) 'the second project was not resolved on its own'
    $kept = @($result | Where-Object { $_.atype -eq 'Dependencies' } | ForEach-Object { $_.url })
    Assert-Release ($kept -contains $dependency.url -and $kept -contains $otherDependency.url) 'an unrelated entry changed'
}

Invoke-ReleaseScenario 'Scenario_MalformedAppsName' {
    $inputJson = @{ include = @((New-ReleaseEntry 'not-a-release-artifact' $appsUrl 'Apps' $project)) } | ConvertTo-Json -Depth 6 -Compress
    $state = @{ called = $false }
    $mark = { param($First, $Second) $state.called = $true }.GetNewClosure()
    try {
        Resolve-BifrostReleaseTestApps -ArtifactsJson $inputJson -GetArtifact $mark -GetRunArtifacts $mark | Out-Null
        throw 'a malformed Apps name was accepted'
    }
    catch {
        Assert-Release ($_.Exception.Message -match 'not-a-release-artifact' -and $_.Exception.Message -match 'Required format') $_.Exception.Message
    }
    Assert-Release (-not $state.called) 'a malformed Apps name was sent to the artifact API'
}

Invoke-ReleaseScenario 'Scenario_MalformedAppsUrl' {
    $inputJson = @{ include = @((New-ReleaseEntry $appsName 'https://example.invalid/not-an-artifact' 'Apps' $project)) } | ConvertTo-Json -Depth 6 -Compress
    try {
        Resolve-BifrostReleaseTestApps -ArtifactsJson $inputJson -GetArtifact { param($ArtifactId) throw 'API should not be called' } -GetRunArtifacts { param($RunId, $Name) throw 'API should not be called' } | Out-Null
        throw 'a malformed Apps URL was accepted'
    }
    catch {
        Assert-Release ($_.Exception.Message -match [regex]::Escape($expectedName) -and $_.Exception.Message -match 'cannot be parsed') $_.Exception.Message
    }
}

Invoke-ReleaseScenario 'Scenario_MissingWorkflowRunId' {
    $inputJson = @{ include = @((New-ReleaseEntry $appsName $appsUrl 'Apps' $project)) } | ConvertTo-Json -Depth 6 -Compress
    $state = @{ called = $false }
    $getRunArtifacts = { param($RunId, $Name) $state.called = $true }.GetNewClosure()
    try {
        Resolve-BifrostReleaseTestApps -ArtifactsJson $inputJson -GetArtifact { param($ArtifactId) [pscustomobject]@{ id = $ArtifactId } } -GetRunArtifacts $getRunArtifacts | Out-Null
        throw 'metadata without workflow_run.id was accepted'
    }
    catch {
        Assert-Release ($_.Exception.Message -match 'workflow_run.id' -and $_.Exception.Message -match [regex]::Escape($expectedName)) $_.Exception.Message
    }
    Assert-Release (-not $state.called) 'a missing workflow_run.id continued to the run lookup'
}

Invoke-ReleaseScenario 'Scenario_MissingArchiveDownloadUrl' {
    $inputJson = @{ include = @((New-ReleaseEntry $appsName $appsUrl 'Apps' $project)) } | ConvertTo-Json -Depth 6 -Compress
    $getArtifact = { param($ArtifactId) [pscustomobject]@{ workflow_run = [pscustomobject]@{ id = 5 } } }
    $getRunArtifacts = { param($RunId, $Name) [pscustomobject]@{ artifacts = @([pscustomobject]@{ name = $Name; expired = $false }) } }
    try {
        Resolve-BifrostReleaseTestApps -ArtifactsJson $inputJson -GetArtifact $getArtifact -GetRunArtifacts $getRunArtifacts | Out-Null
        throw 'a TestTestApps artifact without archive_download_url was accepted'
    }
    catch {
        Assert-Release ($_.Exception.Message -match 'archive_download_url' -and $_.Exception.Message -match [regex]::Escape($expectedName)) $_.Exception.Message
    }
}

# #211: malformed include input is refused before any lookup. A valid Apps entry comes first where the
# shape allows it, so a check that runs entry by entry would reach the lookups.
$malformedText = 'Release artifacts JSON is malformed. Required shape: {"include":[{"name","url","atype","project"}]}.'
$appsJson = New-ReleaseEntry $appsName $appsUrl 'Apps' $project | ConvertTo-Json -Compress
$dependencyJson = $dependency | ConvertTo-Json -Compress
$malformedIncludes = [ordered]@{
    'AC01_IncludeNull'         = 'null'
    'AC01_IncludeNumber'       = '42'
    'AC01_IncludeText'         = '"Apps"'
    'AC01_IncludeBoolean'      = 'true'
    'AC01_IncludeObject'       = $appsJson
    'AC02_EntryNull'           = "[$appsJson,null]"
    'AC02_OnlyEntryNull'       = '[null]'
    'AC02_EntryNumber'         = "[$appsJson,42]"
    'AC02_EntryText'           = "[$appsJson,`"Apps`"]"
    'AC02_EntryBoolean'        = "[$appsJson,true]"
    'AC02_EntryArray'          = "[$appsJson,[$dependencyJson]]"
    'AC02_OnlyEntryArray'      = "[[$appsJson]]"
    'AC02_EntryEmptyObject'    = "[$appsJson,{}]"
    'AC02_AtypeMissing'        = "[$appsJson,{`"name`":`"n`",`"url`":`"u`",`"project`":`"p`"}]"
    'AC02_AtypeNull'           = "[$appsJson,{`"name`":`"n`",`"atype`":null}]"
    'AC02_AtypeEmpty'          = "[$appsJson,{`"name`":`"n`",`"atype`":`"`"}]"
    'AC02_AtypeWhitespace'     = "[$appsJson,{`"name`":`"n`",`"atype`":`" \t `"}]"
    'AC02_AtypeNumber'         = "[$appsJson,{`"name`":`"n`",`"atype`":42}]"
    'AC02_AtypeBoolean'        = "[$appsJson,{`"name`":`"n`",`"atype`":true}]"
    'AC02_AtypeArray'          = "[$appsJson,{`"name`":`"n`",`"atype`":[`"Dependencies`"]}]"
    'AC02_AtypeObject'         = "[$appsJson,{`"name`":`"n`",`"atype`":{`"value`":`"Apps`"}}]"
}
foreach ($case in $malformedIncludes.GetEnumerator()) {
    Invoke-ReleaseScenario "Scenario_211$($case.Key)_IsRefused" {
        $lookup = New-SameRunLookup '4242' $expectedName $testsUrl
        $message = $null
        try { Resolve-BifrostReleaseTestApps -ArtifactsJson "{`"include`":$($case.Value)}" -GetArtifact $lookup.GetArtifact -GetRunArtifacts $lookup.GetRunArtifacts | Out-Null }
        catch { $message = $_.Exception.Message }
        Assert-Release ($null -ne $message) 'the malformed include was accepted'
        Assert-Release ($message -ceq $malformedText) "the refusal text was: $message"
        Assert-Release ($lookup.ArtifactCalls.Count -eq 0 -and $lookup.RunCalls.Count -eq 0) 'a lookup was called before the refusal'
    }
}

# #211: the expected texts are the output of the resolver at b2b2b2c, before the include check.
$testAppsJson = New-ReleaseEntry $legacyName $testsUrl 'TestApps' $project | ConvertTo-Json -Compress
$otherTypeJson = '{"name":"n","url":"u","atype":"PowerPlatformSolution","project":"p"}'
$dateTypeJson = '{"name":"n","atype":"2026-12-25T00:00:00Z"}'
$validIncludes = [ordered]@{
    'AC04_EmptyArray'          = @('[]', '[]', 0)
    'AC03_OneApps'             = @("[$appsJson]", "[$appsJson,$testAppsJson]", 1)
    'AC03_AppsAndDependencies' = @("[$appsJson,$dependencyJson]", "[$appsJson,$testAppsJson,$dependencyJson]", 1)
    'AC03_OnlyDependencies'    = @("[$dependencyJson]", "[$dependencyJson]", 0)
    'AC03_UnknownAtype'        = @("[$otherTypeJson]", "[$otherTypeJson]", 0)
    'AC03_DateLikeAtype'       = @("[$dateTypeJson]", "[$dateTypeJson]", 0)
}
foreach ($case in $validIncludes.GetEnumerator()) {
    Invoke-ReleaseScenario "Scenario_211$($case.Key)_IsUnchanged" {
        $inputInclude, $expectedInclude, $expectedCalls = $case.Value
        $lookup = New-SameRunLookup '4242' $expectedName $testsUrl
        $json = Resolve-BifrostReleaseTestApps -ArtifactsJson "{`"include`":$inputInclude}" -GetArtifact $lookup.GetArtifact -GetRunArtifacts $lookup.GetRunArtifacts
        Assert-Release ($json -ceq "{`"include`":$expectedInclude}") "the result was: $json"
        Assert-Release ($lookup.ArtifactCalls.Count -eq $expectedCalls -and $lookup.RunCalls.Count -eq $expectedCalls) 'the number of lookups changed'
    }
}

if ($failures.Count) { throw ("Bifrost pipeline contract failed:`n- " + ($failures -join "`n- ")) }
Write-Host 'Bifrost pipeline contract passed: sequential builds, shared identity, Test republish wiring, production internals stripping, cleanup, signing request, settings sync, upgrade modes and TestApps release asset.'
