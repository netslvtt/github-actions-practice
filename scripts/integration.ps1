$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$compose = @('compose','-f','docker-compose.yml','-f','compose.ci.yml')
$endpoint = docker @compose port app 8080
$base = "http://$endpoint"
$rows = docker @compose exec -T db psql -v ON_ERROR_STOP=1 -U app -d appdb -Atc 'SELECT json_agg(items ORDER BY id) FROM items;'
$expected = @(($rows -join [Environment]::NewLine) | ConvertFrom-Json)
if ($expected.Count -ne 2) { throw 'Expected two seeded database rows' }

$items = $null
for ($attempt = 0; $attempt -lt 20; $attempt++) {
    try {
        $items = Invoke-RestMethod "$base/api/items" -NoProxy -TimeoutSec 3
        break
    } catch {
        if ($attempt -eq 19) { throw }
        Start-Sleep -Milliseconds 500
    }
}
if ((ConvertTo-Json -InputObject $expected -Compress) -cne (ConvertTo-Json -InputObject @($items) -Compress)) {
    throw 'API records differ from PostgreSQL'
}

$browser = Join-Path ${env:ProgramFiles(x86)} 'Microsoft/Edge/Application/msedge.exe'
$profile = Join-Path $env:RUNNER_TEMP "practice-edge-$env:GITHUB_RUN_ID-$env:GITHUB_RUN_ATTEMPT"
$domFile = Join-Path $env:RUNNER_TEMP "practice-dom-$env:GITHUB_RUN_ID-$env:GITHUB_RUN_ATTEMPT.txt"
$browserArgs = @('--headless', '--disable-gpu', '--no-proxy-server', '--virtual-time-budget=6000', "--user-data-dir=`"$profile`"")
$proc = Start-Process $browser -ArgumentList ($browserArgs + @('--dump-dom',"$base/")) -WindowStyle Hidden -Wait -PassThru -RedirectStandardOutput $domFile
if ($proc.ExitCode) { throw 'Browser failed to render frontend' }
$dom = Get-Content -LiteralPath $domFile -Raw
$list = [regex]::Match($dom, '(?s)<ul id="items">(.*?)</ul>').Groups[1].Value
$visible = @([regex]::Matches($list, '<li>(.*?)</li>') | ForEach-Object { [Net.WebUtility]::HtmlDecode($_.Groups[1].Value) })
if ((ConvertTo-Json -InputObject $visible -Compress) -cne (ConvertTo-Json -InputObject @($expected.name) -Compress)) {
    throw 'Rendered list differs from PostgreSQL'
}
$screenshot = Join-Path (Get-Location) 'evidence/frontend.png'
$proc = Start-Process $browser -ArgumentList ($browserArgs + @('--window-size=1050,440',"--screenshot=`"$screenshot`"","$base/")) -WindowStyle Hidden -Wait -PassThru
if ($proc.ExitCode -or !(Test-Path -LiteralPath $screenshot)) { throw 'Could not capture frontend' }
$report = @('# Test report','','PostgreSQL rows, API JSON and the browser-rendered list match.', '', "Rows: $($expected.Count)", '', ($expected | ConvertTo-Json -Compress))
$report | Set-Content evidence/test-report.md
$report | Add-Content $env:GITHUB_STEP_SUMMARY
