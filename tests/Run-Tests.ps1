#Requires -Version 5.1
<#
.SYNOPSIS
    Pruebas de humo de los scripts del kit.

.DESCRIPTION
    Reemplaza los cmdlets de Windows por datos de ejemplo y corre los dos
    scripts contra una carpeta temporal. Verifica que los archivos de salida
    existan y que el contenido tenga la forma esperada.

    No prueba Windows de verdad: prueba la logica del script, el manejo de
    errores y el formato de salida. La prueba final es correrlo en una maquina
    Windows real.

.EXAMPLE
    pwsh -File tests/Run-Tests.ps1
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$raiz = Split-Path -Parent $PSScriptRoot
$fallas = New-Object System.Collections.Generic.List[string]

function Ok {
    param([string]$Texto)
    Write-Host ("  OK   {0}" -f $Texto) -ForegroundColor Green
}
function Falla {
    param([string]$Texto)
    Write-Host ("  FALLA {0}" -f $Texto) -ForegroundColor Red
    $fallas.Add($Texto)
}
function Check {
    param([string]$Texto, [bool]$Condicion)
    if ($Condicion) { Ok $Texto } else { Falla $Texto }
}

# --- Datos de ejemplo que devuelven los cmdlets simulados ---
function Get-CimInstance {
    param([string]$ClassName, [string]$Filter, [switch]$ErrorAction)
    switch ($ClassName) {
        'Win32_OperatingSystem' {
            [pscustomobject]@{ Caption = 'Microsoft Windows 11 Pro'; Version = '10.0.22631'; BuildNumber = '22631';
                OSArchitecture = '64-bit'; InstallDate = (Get-Date '2025-03-01'); LastBootUpTime = (Get-Date) }
        }
        'Win32_ComputerSystem' {
            [pscustomobject]@{ Manufacturer = 'Dell Inc.'; Model = 'OptiPlex 7090'; TotalPhysicalMemory = 17179869184; Domain = 'WORKGROUP' }
        }
        'Win32_BIOS' { [pscustomobject]@{ SerialNumber = 'ABC1234' } }
        'Win32_Processor' { [pscustomobject]@{ Name = 'Intel(R) Core(TM) i5-10500'; NumberOfCores = 6; NumberOfLogicalProcessors = 12 } }
        'Win32_LogicalDisk' {
            [pscustomobject]@{ DeviceID = 'C:'; VolumeName = 'Sistema'; FileSystem = 'NTFS'; Size = 500107862016; FreeSpace = 100000000000 }
            [pscustomobject]@{ DeviceID = 'D:'; VolumeName = 'Datos'; FileSystem = 'NTFS'; Size = 1000204886016; FreeSpace = 900000000000 }
        }
        default { throw "Clase CIM no simulada: $ClassName" }
    }
}
function Get-PhysicalDisk {
    [pscustomobject]@{ FriendlyName = 'Samsung SSD 980'; MediaType = 'SSD'; HealthStatus = 'Healthy'; OperationalStatus = 'OK'; Size = 500107862016 }
}
function Get-NetIPConfiguration {
    [pscustomobject]@{
        InterfaceAlias = 'Ethernet'
        NetAdapter = [pscustomobject]@{ Status = 'Up' }
        IPv4Address = [pscustomobject]@{ IPAddress = '192.168.0.24' }
        IPv4DefaultGateway = [pscustomobject]@{ NextHop = '192.168.0.1' }
        DNSServer = @([pscustomobject]@{ AddressFamily = 2; ServerAddresses = @('192.168.0.1', '8.8.8.8') })
    }
}
function Get-NetAdapter { param([string]$Name, $ErrorAction) [pscustomobject]@{ MacAddress = 'AA-BB-CC-DD-EE-FF' } }
function Get-NetIPInterface { param([string]$InterfaceAlias, [string]$AddressFamily, $ErrorAction) [pscustomobject]@{ Dhcp = 'Enabled' } }
function Get-NetConnectionProfile { param($ErrorAction) [pscustomobject]@{ InterfaceAlias = 'Ethernet'; NetworkCategory = 'Private' } }
function Get-NetFirewallProfile {
    param($ErrorAction)
    [pscustomobject]@{ Name = 'Domain'; Enabled = $true }
    [pscustomobject]@{ Name = 'Public'; Enabled = $false }
}
function Get-HotFix { param($ErrorAction) [pscustomobject]@{ HotFixID = 'KB5034441'; Description = 'Update'; InstalledOn = (Get-Date '2026-12-10') } }
function Get-ItemProperty {
    param([string[]]$Path, $ErrorAction)
    [pscustomobject]@{ DisplayName = 'Google Chrome'; DisplayVersion = '131.0'; Publisher = 'Google LLC'; InstallDate = '20260101' }
    [pscustomobject]@{ DisplayName = '7-Zip 24.09'; DisplayVersion = '24.09'; Publisher = 'Igor Pavlov'; InstallDate = '20251201' }
}
function Test-Connection {
    param([string]$ComputerName, [string]$TargetName, [int]$Count, $ErrorAction)
    for ($i = 1; $i -le $Count; $i++) { [pscustomobject]@{ ResponseTime = 10 + $i } }
}
function Test-NetConnection { param([string]$ComputerName, [int]$Port, [string]$InformationLevel, $WarningAction) $true }
function netsh {
    '    Name                   : Wi-Fi',
    '    State                  : connected',
    '    SSID                   : Oficina',
    '    Signal                 : 82%',
    '    Receive rate (Mbps)    : 300'
}

# --- Inventario ---
Write-Host 'Inventario-PC.ps1'
$temp = Join-Path ([System.IO.Path]::GetTempPath()) ("kit-inv-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
& (Join-Path $raiz 'Inventario-PC.ps1') -OutFolder $temp -Formato Ambos | Out-Null
Check 'crea resumen.txt' (Test-Path (Join-Path $temp 'resumen.txt'))
Check 'crea inventario.json' (Test-Path (Join-Path $temp 'inventario.json'))
Check 'crea sistema.csv' (Test-Path (Join-Path $temp 'sistema.csv'))
Check 'crea discos.csv' (Test-Path (Join-Path $temp 'discos.csv'))
Check 'crea programas.csv' (Test-Path (Join-Path $temp 'programas.csv'))
if (Test-Path (Join-Path $temp 'inventario.json')) {
    $json = Get-Content -Raw (Join-Path $temp 'inventario.json') | ConvertFrom-Json
    Check 'json con equipo' ($json.Equipo.Modelo -eq 'OptiPlex 7090')
    Check 'json con 2 discos' (@($json.Discos).Count -eq 2)
    Check 'json con 2 programas' (@($json.Programas).Count -eq 2)
    Check 'json sin errores' (@($json.Errores).Count -eq 0)
}
Remove-Item -Recurse -Force $temp -ErrorAction SilentlyContinue

Write-Host 'Inventario-PC.ps1 con un cmdlet roto'
$temp = Join-Path ([System.IO.Path]::GetTempPath()) ("kit-inv2-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
function Get-PhysicalDisk { throw 'El servicio WMI no responde' }
& (Join-Path $raiz 'Inventario-PC.ps1') -OutFolder $temp -Formato JSON | Out-Null
Check 'sigue aunque falle un cmdlet' (Test-Path (Join-Path $temp 'inventario.json'))
Check 'anota el error en errores.txt' (Test-Path (Join-Path $temp 'errores.txt'))
if (Test-Path (Join-Path $temp 'inventario.json')) {
    $json = Get-Content -Raw (Join-Path $temp 'inventario.json') | ConvertFrom-Json
    Check 'el error queda en el json' (@($json.Errores).Count -ge 1)
}
Remove-Item -Recurse -Force $temp -ErrorAction SilentlyContinue

# --- Diagnostico de red ---
Write-Host 'Diagnostico-Red.ps1'
$temp = Join-Path ([System.IO.Path]::GetTempPath()) ("kit-red-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
& (Join-Path $raiz 'Diagnostico-Red.ps1') -OutFolder $temp -PingCount 3 -TestPorts -Formato Ambos | Out-Null
$txt = @(Get-ChildItem -Path $temp -Filter 'diagnostico-red-*.txt')
$js = @(Get-ChildItem -Path $temp -Filter 'diagnostico-red-*.json')
Check 'crea el informe txt' ($txt.Count -eq 1)
Check 'crea el informe json' ($js.Count -eq 1)
if ($js.Count -eq 1) {
    $datos = Get-Content -Raw $js[0].FullName | ConvertFrom-Json
    Check 'json con interfaces' (@($datos.Interfaces).Count -eq 1)
    Check 'json con latencia del gateway y 3 destinos' (@($datos.Latencia).Count -eq 4)
    Check 'json con 6 pruebas de puertos' (@($datos.Puertos).Count -eq 6)
    Check 'promedio de latencia calculado' ($datos.Latencia[0].PromedioMs -eq 12)
}
if ($txt.Count -eq 1) {
    $texto = Get-Content -Raw $txt[0].FullName
    Check 'el informe txt tiene el gateway' ($texto -match '192\.168\.0\.1')
    Check 'el informe txt tiene el SSID' ($texto -match 'SSID\s*:\s*Oficina')
    Check 'el json captura el wifi' (@($datos.Wifi).Count -ge 2)
}
Remove-Item -Recurse -Force $temp -ErrorAction SilentlyContinue

Write-Host ''
if ($fallas.Count -eq 0) {
    Write-Host 'Todas las pruebas pasaron.' -ForegroundColor Green
    exit 0
}
Write-Host ("{0} prueba(s) fallaron." -f $fallas.Count) -ForegroundColor Red
$fallas | ForEach-Object { Write-Host ("  - {0}" -f $_) }
exit 1
