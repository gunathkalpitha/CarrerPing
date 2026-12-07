param(
    [Parameter(Mandatory = $true)]
    [string]$VmServiceUrl
)

$ErrorActionPreference = 'Stop'
$serviceUri = $null
if (-not [Uri]::TryCreate($VmServiceUrl, [UriKind]::Absolute, [ref]$serviceUri) -or
    $serviceUri.Scheme -ne 'http' -or
    -not $serviceUri.IsLoopback -or
    $serviceUri.UserInfo -or $serviceUri.Query -or $serviceUri.Fragment) {
    throw 'Use the authenticated local HTTP Dart VM service URL printed by flutter run.'
}

# Keep the VM authentication path intact. Never print it or disable VM auth.
$serviceBase = $serviceUri.AbsoluteUri.TrimEnd('/') + '/'
try {
    $response = Invoke-RestMethod -Uri ($serviceBase + 'getVM') -TimeoutSec 10
    $vm = if ($response.result) { $response.result } else { $response }
    $main = @($vm.isolates | Where-Object { $_.name -eq 'main' })
    if ($main.Count -ne 1) { throw 'main-isolate-unavailable' }
    $isolateId = [Uri]::EscapeDataString($main[0].id)
    $response = Invoke-RestMethod -Uri ($serviceBase +
        'ext.careerping.appUpdateRefresh?isolateId=' + $isolateId) -TimeoutSec 30
    if ($response.error) { throw 'extension-unavailable' }
    $result = if ($null -ne $response.accepted) { $response } else { $response.result }
    if ($null -eq $result.accepted) { throw 'unexpected-response' }
    [pscustomobject]@{
        Accepted = $result.accepted
        Result = $result.result
        Mandatory = $result.mandatory
        Failure = $result.failure
        Reason = $result.reason
    }
} catch {
    # Do not echo a URI/auth code from transport exception messages.
    throw 'Refresh failed. Keep the debug app running with APP_UPDATE_SMOKE_TEST=true and copy its current local Dart VM service URL (not the DevTools URL).'
}
