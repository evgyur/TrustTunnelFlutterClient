param([Parameter(Mandatory)][string[]]$Paths)
$ErrorActionPreference = 'Stop'
$thumbprint = 'F48F6612CBABB8CA0B07F0AB061DEAB43FDD9519'
$tool = Get-ChildItem "${env:ProgramFiles(x86)}/Windows Kits/10/bin/*/x64/signtool.exe" |
    Sort-Object { [version]$_.Directory.Parent.Name } -Descending | Select-Object -First 1
if (!$tool) { throw 'Windows SDK signing tool missing' }

$cert = [Security.Cryptography.X509Certificates.X509Certificate2]::new(
    [Convert]::FromBase64String($env:FORK_WINDOWS_PFX), $env:FORK_WINDOWS_PASSWORD,
    [Security.Cryptography.X509Certificates.X509KeyStorageFlags]::PersistKeySet)
if ($cert.Thumbprint -ne $thumbprint) { throw 'Unexpected fork signing certificate' }
$store = [Security.Cryptography.X509Certificates.X509Store]::new('My', 'CurrentUser')
$store.Open('ReadWrite')
try {
    $store.Add($cert)
    foreach ($path in $Paths) {
        & $tool.FullName sign /fd SHA256 /s My /sha1 $thumbprint $path
        if ($LASTEXITCODE -ne 0) { throw "Signing failed: $path" }
        $signature = Get-AuthenticodeSignature -LiteralPath $path
        if ($signature.SignerCertificate.Thumbprint -ne $thumbprint -or $signature.Status -eq 'HashMismatch') {
            throw "Unexpected signature: $path"
        }
    }
} finally {
    $store.Remove($cert)
    $store.Close()
    $cert.Dispose()
}
