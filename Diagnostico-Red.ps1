<#
.SYNOPSIS
    Diagnostico de red para soporte tecnico en Windows.

.DESCRIPTION
    Revisa configuracion IP, gateway, DNS, latencia, resolucion de nombres, puertos
    y senal Wi-Fi. Escribe un informe de texto en la carpeta indicada.
    No cambia ninguna configuracion.

.PARAMETER OutFolder
    Carpeta donde se guarda el informe. Por defecto: %USERPROFILE%\Diagnostico-Red

.PARAMETER PingCount
    Cantidad de pings por destino. Por defecto 10.

.PARAMETER TestPorts
    Si se indica, prueba los puertos 80, 443 y 53 contra los destinos publicos.

.EXAMPLE
    .\Diagnostico-Red.ps1

.EXAMPLE
    .\Diagnostico-Red.ps1 -PingCount 20 -TestPorts -OutFolder E:\cliente-2026-01-15
#>
[CmdletBinding()]
param(
    [string]$OutFolder = (Join-Path $env:USERPROFILE 'Diagnostico-Red'),
    [int]$PingCount = 10,
    [switch]$TestPorts
)

$ErrorActionPreference = 'Continue'

if (-not (Test-Path -LiteralPath $OutFolder)) {
    New-Item -ItemType Directory -Path $OutFolder -Force | Out-Null
}
$archivo = Join-Path $OutFolder ("diagnostico-red-{0}.txt" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
$lineas = New-Object System.Collections.Generic.List[string]

function Add-Titulo {
    param([string]$Texto)
    $lineas.Add('')
    $lineas.Add('=' * 70)
    $lineas.Add($Texto.ToUpper())
    $lineas.Add('=' * 70)
    Write-Host "==> $Texto" -ForegroundColor Cyan
}

function Add-Linea {
    param([string]$Texto = '')
    $lineas.Add($Texto)
}

function Invoke-Ping {
    param([string]$Destino, [int]$Cantidad)
    $r = Test-Connection -ComputerName $Destino -Count $Cantidad -ErrorAction SilentlyContinue
    if (-not $r) {
        Add-Linea ("{0,-22} sin respuesta" -f $Destino)
        return
    }
    $tiempos = $r | ForEach-Object { $_.ResponseTime }
    $promedio = [math]::Round(($tiempos | Measure-Object -Average).Average, 1)
    $minimo = ($tiempos | Measure-Object -Minimum).Minimum
    $maximo = ($tiempos | Measure-Object -Maximum).Maximum
    $perdidos = $Cantidad - @($r).Count
    Add-Linea ("{0,-22} promedio {1} ms | min {2} | max {3} | perdidos {4}/{5}" -f $Destino, $promedio, $minimo, $maximo, $perdidos, $Cantidad)
}

Add-Linea ("Informe de red - {0}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
Add-Linea ("Equipo: {0}  Usuario: {1}" -f $env:COMPUTERNAME, $env:USERNAME)

Add-Titulo 'Configuracion IP'
foreach ($cfg in Get-NetIPConfiguration -ErrorAction SilentlyContinue) {
    Add-Linea ("Interfaz : {0} ({1})" -f $cfg.InterfaceAlias, $cfg.NetAdapter.Status)
    Add-Linea ("  IPv4   : {0}" -f (($cfg.IPv4Address.IPAddress) -join ', '))
    Add-Linea ("  Gateway: {0}" -f (($cfg.IPv4DefaultGateway.NextHop) -join ', '))
    $dns = $cfg.DNSServer | Where-Object { $_.AddressFamily -eq 2 } | ForEach-Object { $_.ServerAddresses }
    Add-Linea ("  DNS    : {0}" -f ($dns -join ', '))
    Add-Linea ("  DHCP   : {0}" -f (Get-NetIPInterface -InterfaceAlias $cfg.InterfaceAlias -AddressFamily IPv4 -ErrorAction SilentlyContinue).Dhcp)
}

Add-Titulo "Latencia (gateway y destinos publicos)"
$gateway = (Get-NetIPConfiguration -ErrorAction SilentlyContinue |
    ForEach-Object { $_.IPv4DefaultGateway.NextHop } |
    Where-Object { $_ } | Select-Object -First 1)
if ($gateway) {
    Invoke-Ping -Destino $gateway -Cantidad $PingCount
} else {
    Add-Linea 'No se encontro gateway predeterminado.'
}
foreach ($destino in @('1.1.1.1', '8.8.8.8', 'www.google.com')) {
    Invoke-Ping -Destino $destino -Cantidad $PingCount
}

Add-Titulo 'Resolucion DNS'
foreach ($nombre in @('www.google.com', 'www.microsoft.com')) {
    try {
        $ips = [System.Net.Dns]::GetHostAddresses($nombre) | ForEach-Object { $_.IPAddressToString }
        Add-Linea ("{0,-22} -> {1}" -f $nombre, ($ips -join ', '))
    } catch {
        Add-Linea ("{0,-22} -> ERROR: {1}" -f $nombre, $_.Exception.Message)
    }
}

if ($TestPorts) {
    Add-Titulo 'Puertos'
    foreach ($destino in @('1.1.1.1', 'www.google.com')) {
        foreach ($puerto in @(53, 80, 443)) {
            $ok = Test-NetConnection -ComputerName $destino -Port $puerto -InformationLevel Quiet -WarningAction SilentlyContinue
            Add-Linea ("{0,-22} puerto {1,-4} {2}" -f $destino, $puerto, $(if ($ok) { 'abierto' } else { 'cerrado o filtrado' }))
        }
    }
}

Add-Titulo 'Wi-Fi'
$wifi = netsh wlan show interfaces 2>$null
if ($wifi -and ($wifi -join '').Trim()) {
    foreach ($l in $wifi) {
        if ($l -match '^\s+(SSID|BSSID|Se..al|Signal|Estado|State|Canal|Channel|Velocidad|Receive rate|Transmit rate)') {
            Add-Linea ($l.Trim())
        }
    }
} else {
    Add-Linea 'Sin interfaz Wi-Fi activa (equipo por cable o sin placa inalambrica).'
}

Add-Titulo 'Perfil de red y firewall'
Get-NetConnectionProfile -ErrorAction SilentlyContinue | ForEach-Object {
    Add-Linea ("{0}: {1}" -f $_.InterfaceAlias, $_.NetworkCategory)
}
Get-NetFirewallProfile -ErrorAction SilentlyContinue | ForEach-Object {
    Add-Linea ("Firewall {0}: {1}" -f $_.Name, $(if ($_.Enabled) { 'activo' } else { 'desactivado' }))
}

$lineas | Set-Content -LiteralPath $archivo -Encoding UTF8
Write-Host ''
Write-Host ("Informe guardado en {0}" -f $archivo) -ForegroundColor Green
