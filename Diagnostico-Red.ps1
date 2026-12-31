#Requires -Version 5.1
<#
.SYNOPSIS
    Diagnostico de red para soporte tecnico en Windows.

.DESCRIPTION
    Revisa configuracion IP, gateway, DNS, latencia, resolucion de nombres,
    puertos y senal Wi-Fi. Escribe un informe en texto y opcionalmente en JSON.
    No cambia ninguna configuracion del equipo.

    Cada seccion va en su propio bloque: si una falla (sin adaptador, sin
    permisos, sin Wi-Fi) el informe sigue y el error queda anotado.

    El archivo se guarda en ASCII a proposito: PowerShell 5.1 lee los .ps1
    sin BOM como ANSI y los acentos se rompen.

.PARAMETER OutFolder
    Carpeta donde se guarda el informe.
    Por defecto: %USERPROFILE%\Diagnostico-Red

.PARAMETER PingCount
    Cantidad de pings por destino. Por defecto 10.

.PARAMETER TestPorts
    Prueba los puertos 53, 80 y 443 contra los destinos publicos.

.PARAMETER Destinos
    Destinos para medir latencia. Por defecto 1.1.1.1, 8.8.8.8 y www.google.com.

.PARAMETER Formato
    TXT, JSON o Ambos. Por defecto: Ambos.

.EXAMPLE
    .\Diagnostico-Red.ps1

.EXAMPLE
    .\Diagnostico-Red.ps1 -PingCount 20 -TestPorts -OutFolder E:\cliente-2026-01-15

.EXAMPLE
    .\Diagnostico-Red.ps1 -Destinos 192.168.0.1, 8.8.8.8 -Formato JSON

.NOTES
    Probado en PowerShell 7.4 con los cmdlets de Windows simulados.
    Probalo en una maquina Windows antes de usarlo en un cliente.
#>
[CmdletBinding()]
param(
    [string]$OutFolder = (Join-Path $env:USERPROFILE 'Diagnostico-Red'),
    [ValidateRange(1, 200)]
    [int]$PingCount = 10,
    [switch]$TestPorts,
    [string[]]$Destinos = @('1.1.1.1', '8.8.8.8', 'www.google.com'),
    [ValidateSet('TXT', 'JSON', 'Ambos')]
    [string]$Formato = 'Ambos'
)

$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
$lineas = New-Object System.Collections.Generic.List[string]
$datos = [ordered]@{
    Generado      = (Get-Date).ToString('o')
    VersionScript = '1.0.0'
    Equipo        = $env:COMPUTERNAME
    Usuario       = $env:USERNAME
    Interfaces    = @()
    Latencia      = @()
    Dns           = @()
    Puertos       = @()
    Wifi          = @()
    Red           = @()
    Firewall      = @()
    Errores       = @()
}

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

function Add-Error {
    param([string]$Seccion, [string]$Mensaje)
    $datos.Errores += ("{0}: {1}" -f $Seccion, $Mensaje)
    Add-Linea ("  aviso: {0}" -f $Mensaje)
    Write-Host ("    aviso: {0}" -f $Mensaje) -ForegroundColor Yellow
}

function Test-Destino {
    param([string]$Destino, [int]$Cantidad)
    $respuestas = @()
    try {
        if ($PSVersionTable.PSVersion.Major -ge 7) {
            $respuestas = @(Test-Connection -TargetName $Destino -Count $Cantidad -ErrorAction SilentlyContinue)
        }
        else {
            $respuestas = @(Test-Connection -ComputerName $Destino -Count $Cantidad -ErrorAction SilentlyContinue)
        }
    }
    catch {
        Add-Error -Seccion ("ping {0}" -f $Destino) -Mensaje $_.Exception.Message
    }

    $tiempos = @()
    foreach ($r in $respuestas) {
        if ($null -ne $r.ResponseTime) { $tiempos += [double]$r.ResponseTime }
        elseif ($null -ne $r.Latency) { $tiempos += [double]$r.Latency }
    }

    $resultado = [pscustomobject]@{
        Destino    = $Destino
        Enviados   = $Cantidad
        Recibidos  = $tiempos.Count
        Perdidos   = $Cantidad - $tiempos.Count
        PerdidaPct = [math]::Round((($Cantidad - $tiempos.Count) / $Cantidad) * 100, 1)
        PromedioMs = $null
        MinimoMs   = $null
        MaximoMs   = $null
    }
    if ($tiempos.Count -gt 0) {
        $resultado.PromedioMs = [math]::Round(($tiempos | Measure-Object -Average).Average, 1)
        $resultado.MinimoMs = ($tiempos | Measure-Object -Minimum).Minimum
        $resultado.MaximoMs = ($tiempos | Measure-Object -Maximum).Maximum
    }
    return $resultado
}

if (-not (Test-Path -LiteralPath $OutFolder)) {
    try {
        New-Item -ItemType Directory -Path $OutFolder -Force -ErrorAction Stop | Out-Null
    }
    catch {
        Write-Host ("No se pudo crear la carpeta {0}: {1}" -f $OutFolder, $_.Exception.Message) -ForegroundColor Red
        exit 1
    }
}

Add-Linea ("Informe de red - {0}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
Add-Linea ("Equipo: {0}  Usuario: {1}" -f $env:COMPUTERNAME, $env:USERNAME)
Add-Linea ("Script: Diagnostico-Red.ps1 {0}  PowerShell {1}" -f $datos.VersionScript, $PSVersionTable.PSVersion)

Add-Titulo 'Configuracion IP'
$gateway = $null
try {
    $interfaces = @(Get-NetIPConfiguration -ErrorAction Stop)
    if ($interfaces.Count -eq 0) { Add-Linea 'Sin interfaces con configuracion IP.' }
    foreach ($cfg in $interfaces) {
        $dnsServidores = @($cfg.DNSServer | Where-Object { $_.AddressFamily -eq 2 } | ForEach-Object { $_.ServerAddresses })
        $dhcp = $null
        try {
            $dhcp = (Get-NetIPInterface -InterfaceAlias $cfg.InterfaceAlias -AddressFamily IPv4 -ErrorAction Stop).Dhcp
        }
        catch {
            Add-Error -Seccion ("dhcp {0}" -f $cfg.InterfaceAlias) -Mensaje $_.Exception.Message
        }
        $estado = $null
        if ($cfg.NetAdapter) { $estado = $cfg.NetAdapter.Status }
        Add-Linea ("Interfaz : {0} ({1})" -f $cfg.InterfaceAlias, $estado)
        Add-Linea ("  IPv4   : {0}" -f (@($cfg.IPv4Address.IPAddress) -join ', '))
        Add-Linea ("  Gateway: {0}" -f (@($cfg.IPv4DefaultGateway.NextHop) -join ', '))
        Add-Linea ("  DNS    : {0}" -f ($dnsServidores -join ', '))
        Add-Linea ("  DHCP   : {0}" -f $dhcp)
        $datos.Interfaces += [pscustomobject]@{
            Interfaz = $cfg.InterfaceAlias
            Estado   = $estado
            IPv4     = (@($cfg.IPv4Address.IPAddress) -join ', ')
            Gateway  = (@($cfg.IPv4DefaultGateway.NextHop) -join ', ')
            DNS      = ($dnsServidores -join ', ')
            DHCP     = $dhcp
        }
    }
    $gateway = ($interfaces | ForEach-Object { $_.IPv4DefaultGateway.NextHop } | Where-Object { $_ } | Select-Object -First 1)
}
catch {
    Add-Error -Seccion 'configuracion-ip' -Mensaje $_.Exception.Message
}

Add-Titulo 'Latencia'
if ($gateway) {
    $r = Test-Destino -Destino $gateway -Cantidad $PingCount
    $datos.Latencia += $r
    Add-Linea ("{0,-22} promedio {1} ms | min {2} | max {3} | perdidos {4}/{5}" -f $r.Destino, $r.PromedioMs, $r.MinimoMs, $r.MaximoMs, $r.Perdidos, $r.Enviados)
}
else {
    Add-Linea 'No se encontro gateway predeterminado.'
}
foreach ($destino in $Destinos) {
    $r = Test-Destino -Destino $destino -Cantidad $PingCount
    $datos.Latencia += $r
    Add-Linea ("{0,-22} promedio {1} ms | min {2} | max {3} | perdidos {4}/{5}" -f $r.Destino, $r.PromedioMs, $r.MinimoMs, $r.MaximoMs, $r.Perdidos, $r.Enviados)
}

Add-Titulo 'Resolucion DNS'
foreach ($nombre in @('www.google.com', 'www.microsoft.com')) {
    try {
        $ips = @([System.Net.Dns]::GetHostAddresses($nombre) | ForEach-Object { $_.IPAddressToString })
        Add-Linea ("{0,-22} -> {1}" -f $nombre, ($ips -join ', '))
        $datos.Dns += [pscustomobject]@{ Nombre = $nombre; Direcciones = ($ips -join ', '); Error = $null }
    }
    catch {
        Add-Linea ("{0,-22} -> ERROR: {1}" -f $nombre, $_.Exception.Message)
        $datos.Dns += [pscustomobject]@{ Nombre = $nombre; Direcciones = $null; Error = $_.Exception.Message }
    }
}

if ($TestPorts) {
    Add-Titulo 'Puertos'
    $comando = Get-Command -Name Test-NetConnection -ErrorAction SilentlyContinue
    if (-not $comando) {
        Add-Error -Seccion 'puertos' -Mensaje 'Test-NetConnection no esta disponible en esta version de PowerShell.'
    }
    else {
        foreach ($destino in @('1.1.1.1', 'www.google.com')) {
            foreach ($puerto in @(53, 80, 443)) {
                $abierto = $false
                try {
                    $abierto = Test-NetConnection -ComputerName $destino -Port $puerto -InformationLevel Quiet -WarningAction SilentlyContinue
                }
                catch {
                    Add-Error -Seccion ("puerto {0}:{1}" -f $destino, $puerto) -Mensaje $_.Exception.Message
                }
                $estado = 'cerrado o filtrado'
                if ($abierto) { $estado = 'abierto' }
                Add-Linea ("{0,-22} puerto {1,-4} {2}" -f $destino, $puerto, $estado)
                $datos.Puertos += [pscustomobject]@{ Destino = $destino; Puerto = $puerto; Abierto = [bool]$abierto }
            }
        }
    }
}

Add-Titulo 'Wi-Fi'
$salidaWifi = @()
try {
    $salidaWifi = @(netsh wlan show interfaces 2>$null)
}
catch {
    Add-Error -Seccion 'wifi' -Mensaje $_.Exception.Message
}
$conDatos = ($salidaWifi -join '').Trim()
if ($conDatos) {
    $patron = '^\s+(SSID|BSSID|Signal|Se.al|State|Estado|Channel|Canal|Radio type|Tipo de radio|Authentication|Autenticaci.n|Rate|Velocidad|Receive rate|Transmit rate)'
    foreach ($l in $salidaWifi) {
        if ($l -match $patron) {
            Add-Linea ($l.Trim())
            $datos.Wifi += $l.Trim()
        }
    }
}
else {
    Add-Linea 'Sin interfaz Wi-Fi activa (equipo por cable o sin placa inalambrica).'
}

Add-Titulo 'Perfil de red y firewall'
try {
    Get-NetConnectionProfile -ErrorAction Stop | ForEach-Object {
        Add-Linea ("{0}: {1}" -f $_.InterfaceAlias, $_.NetworkCategory)
        $datos.Red += [pscustomobject]@{ Interfaz = $_.InterfaceAlias; Categoria = $_.NetworkCategory }
    }
}
catch {
    Add-Error -Seccion 'perfil-red' -Mensaje $_.Exception.Message
}
try {
    Get-NetFirewallProfile -ErrorAction Stop | ForEach-Object {
        $estado = 'desactivado'
        if ($_.Enabled) { $estado = 'activo' }
        Add-Linea ("Firewall {0}: {1}" -f $_.Name, $estado)
        $datos.Firewall += [pscustomobject]@{ Perfil = $_.Name; Activo = [bool]$_.Enabled }
    }
}
catch {
    Add-Error -Seccion 'firewall' -Mensaje $_.Exception.Message
}

$sello = Get-Date -Format 'yyyyMMdd-HHmmss'
$archivoTxt = Join-Path $OutFolder ("diagnostico-red-{0}.txt" -f $sello)
$archivoJson = Join-Path $OutFolder ("diagnostico-red-{0}.json" -f $sello)

if ($Formato -in @('TXT', 'Ambos')) {
    try {
        $lineas | Set-Content -LiteralPath $archivoTxt -Encoding UTF8 -ErrorAction Stop
        Write-Host ''
        Write-Host ("Informe guardado en {0}" -f $archivoTxt) -ForegroundColor Green
    }
    catch {
        Write-Host ("No se pudo guardar el TXT: {0}" -f $_.Exception.Message) -ForegroundColor Red
    }
}
if ($Formato -in @('JSON', 'Ambos')) {
    try {
        $datos | ConvertTo-Json -Depth 5 |
            Set-Content -LiteralPath $archivoJson -Encoding UTF8 -ErrorAction Stop
        Write-Host ("JSON guardado en {0}" -f $archivoJson) -ForegroundColor Green
    }
    catch {
        Write-Host ("No se pudo guardar el JSON: {0}" -f $_.Exception.Message) -ForegroundColor Red
    }
}
