#Requires -Version 5.1
<#
.SYNOPSIS
    Inventario de una PC con Windows para trabajo de soporte tecnico.

.DESCRIPTION
    Junta datos de sistema, hardware, discos, red, programas instalados y
    actualizaciones. Exporta todo a CSV y/o JSON en la carpeta indicada,
    deja un resumen en texto y no modifica nada en el equipo.

    Si una seccion falla (permisos, WMI roto, disco desconectado) el script
    sigue con las demas y anota el error en errores.txt y en el JSON.

    El archivo se guarda en ASCII a proposito: PowerShell 5.1 lee los .ps1
    sin BOM como ANSI y los acentos se rompen.

.PARAMETER OutFolder
    Carpeta donde se guardan los resultados.
    Por defecto: %USERPROFILE%\Inventario-PC

.PARAMETER Formato
    CSV, JSON o Ambos. Por defecto: Ambos.

.PARAMETER SinProgramas
    Omite el relevamiento de programas instalados (es la parte mas lenta).

.PARAMETER SinActualizaciones
    Omite el relevamiento de actualizaciones instaladas (Get-HotFix).

.EXAMPLE
    .\Inventario-PC.ps1

.EXAMPLE
    .\Inventario-PC.ps1 -OutFolder E:\cliente-2026-01-15 -Formato JSON

.EXAMPLE
    .\Inventario-PC.ps1 -SinProgramas -SinActualizaciones

.NOTES
    Probado en PowerShell 7.4 con los cmdlets de Windows simulados.
    Probalo en una maquina Windows antes de usarlo en un cliente.
#>
[CmdletBinding()]
param(
    [string]$OutFolder = (Join-Path $env:USERPROFILE 'Inventario-PC'),
    [ValidateSet('CSV', 'JSON', 'Ambos')]
    [string]$Formato = 'Ambos',
    [switch]$SinProgramas,
    [switch]$SinActualizaciones
)

$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
$errores = New-Object System.Collections.Generic.List[string]

function Write-Paso {
    param([string]$Texto)
    Write-Host "==> $Texto" -ForegroundColor Cyan
}

function Add-Error {
    param([string]$Seccion, [string]$Mensaje)
    $linea = "{0}: {1}" -f $Seccion, $Mensaje
    $errores.Add($linea)
    Write-Host ("    aviso: {0}" -f $linea) -ForegroundColor Yellow
}

function Get-Dato {
    param([string]$Seccion, [scriptblock]$Bloque)
    try {
        & $Bloque
    }
    catch {
        Add-Error -Seccion $Seccion -Mensaje $_.Exception.Message
        $null
    }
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

$esAdmin = $false
try {
    $esAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)
}
catch {
    # Contextos sin identidad de Windows (o PowerShell en otro sistema): se sigue sin ese dato.
}
if (-not $esAdmin) {
    Write-Host 'Aviso: sin permisos de administrador. Algunos datos pueden faltar.' -ForegroundColor Yellow
}

$inicio = Get-Date

Write-Paso 'Sistema y hardware'
$sistema = Get-Dato 'sistema' {
    $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
    $bios = Get-CimInstance -ClassName Win32_BIOS -ErrorAction Stop
    $cpu = Get-CimInstance -ClassName Win32_Processor -ErrorAction Stop | Select-Object -First 1
    [pscustomobject]@{
        Equipo           = $env:COMPUTERNAME
        Usuario          = "$env:USERDOMAIN\$env:USERNAME"
        Fabricante       = $cs.Manufacturer
        Modelo           = $cs.Model
        NumeroDeSerie    = $bios.SerialNumber
        SistemaOperativo = $os.Caption
        Version          = $os.Version
        Build            = $os.BuildNumber
        Arquitectura     = $os.OSArchitecture
        Instalado        = $os.InstallDate
        UltimoArranque   = $os.LastBootUpTime
        CPU              = $cpu.Name
        Nucleos          = $cpu.NumberOfCores
        Hilos            = $cpu.NumberOfLogicalProcessors
        RAM_GB           = [math]::Round($cs.TotalPhysicalMemory / 1GB, 2)
        Dominio          = $cs.Domain
        Administrador    = $esAdmin
    }
}

Write-Paso 'Discos logicos'
$discos = Get-Dato 'discos' {
    Get-CimInstance -ClassName Win32_LogicalDisk -Filter 'DriveType = 3' -ErrorAction Stop | ForEach-Object {
        $usadoPct = $null
        if ($_.Size -gt 0) {
            $usadoPct = [math]::Round((($_.Size - $_.FreeSpace) / $_.Size) * 100, 1)
        }
        [pscustomobject]@{
            Unidad          = $_.DeviceID
            Etiqueta        = $_.VolumeName
            SistemaArchivos = $_.FileSystem
            Total_GB        = [math]::Round($_.Size / 1GB, 2)
            Libre_GB        = [math]::Round($_.FreeSpace / 1GB, 2)
            UsadoPct        = $usadoPct
        }
    }
}

Write-Paso 'Discos fisicos'
$fisicos = Get-Dato 'discos-fisicos' {
    Get-PhysicalDisk -ErrorAction Stop | ForEach-Object {
        [pscustomobject]@{
            Disco     = $_.FriendlyName
            Medio     = $_.MediaType
            Salud     = $_.HealthStatus
            Estado    = $_.OperationalStatus
            Tamano_GB = [math]::Round($_.Size / 1GB, 2)
        }
    }
}

Write-Paso 'Adaptadores de red'
$red = Get-Dato 'red' {
    Get-NetIPConfiguration -ErrorAction Stop | ForEach-Object {
        $dns = @($_.DNSServer | Where-Object { $_.AddressFamily -eq 2 } | ForEach-Object { $_.ServerAddresses })
        $mac = $null
        $adaptador = Get-NetAdapter -Name $_.InterfaceAlias -ErrorAction SilentlyContinue
        if ($adaptador) { $mac = $adaptador.MacAddress }
        [pscustomobject]@{
            Interfaz = $_.InterfaceAlias
            Estado   = $_.NetAdapter.Status
            IPv4     = (@($_.IPv4Address.IPAddress) -join ', ')
            Gateway  = (@($_.IPv4DefaultGateway.NextHop) -join ', ')
            DNS      = ($dns -join ', ')
            MAC      = $mac
        }
    }
}

$programas = @()
if ($SinProgramas) {
    Write-Paso 'Programas instalados: omitido (-SinProgramas)'
} else {
    Write-Paso 'Programas instalados (puede tardar un minuto)'
    $programas = Get-Dato 'programas' {
        $rutas = @(
            'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
        )
        Get-ItemProperty -Path $rutas -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName } |
            Select-Object DisplayName, DisplayVersion, Publisher, InstallDate |
            Sort-Object DisplayName -Unique
    }
}

$parches = @()
if ($SinActualizaciones) {
    Write-Paso 'Actualizaciones: omitido (-SinActualizaciones)'
} else {
    Write-Paso 'Ultimas actualizaciones instaladas'
    $parches = Get-Dato 'actualizaciones' {
        Get-HotFix -ErrorAction Stop |
            Sort-Object InstalledOn -Descending |
            Select-Object -First 15 HotFixID, Description, InstalledOn
    }
}

$resumen = New-Object System.Collections.Generic.List[string]
$resumen.Add(("Inventario - {0}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')))
if ($sistema) {
    $resumen.Add(("Equipo : {0} ({1} {2})" -f $sistema.Equipo, $sistema.Fabricante, $sistema.Modelo))
    $resumen.Add(("Sistema: {0} build {1}" -f $sistema.SistemaOperativo, $sistema.Build))
    $resumen.Add(("CPU    : {0} ({1} nucleos / {2} hilos)" -f $sistema.CPU, $sistema.Nucleos, $sistema.Hilos))
    $resumen.Add(("RAM    : {0} GB" -f $sistema.RAM_GB))
    $resumen.Add(("Serie  : {0}" -f $sistema.NumeroDeSerie))
}
foreach ($d in @($discos)) {
    if ($d) { $resumen.Add(("Disco  : {0} {1} GB libres de {2} GB ({3}% usado)" -f $d.Unidad, $d.Libre_GB, $d.Total_GB, $d.UsadoPct)) }
}
foreach ($f in @($fisicos)) {
    if ($f) { $resumen.Add(("Fisico : {0} {1} salud {2}" -f $f.Disco, $f.Medio, $f.Salud)) }
}
foreach ($r in @($red)) {
    if ($r) { $resumen.Add(("Red    : {0} {1} gw {2} dns {3}" -f $r.Interfaz, $r.IPv4, $r.Gateway, $r.DNS)) }
}
$resumen.Add(("Programas instalados: {0}" -f @($programas).Count))
$resumen.Add(("Errores: {0}" -f $errores.Count))

Write-Paso ("Guardando resultados en {0}" -f $OutFolder)
$csvs = @{
    'sistema.csv'         = $sistema
    'discos.csv'          = $discos
    'discos-fisicos.csv'  = $fisicos
    'red.csv'             = $red
    'programas.csv'       = $programas
    'actualizaciones.csv' = $parches
}
if ($Formato -in @('CSV', 'Ambos')) {
    foreach ($clave in $csvs.Keys) {
        $datos = @($csvs[$clave]) | Where-Object { $null -ne $_ }
        if ($datos.Count -eq 0) { continue }
        try {
            $datos | Export-Csv -LiteralPath (Join-Path $OutFolder $clave) -NoTypeInformation -Encoding UTF8 -ErrorAction Stop
        }
        catch {
            Add-Error -Seccion $clave -Mensaje $_.Exception.Message
        }
    }
}

if ($Formato -in @('JSON', 'Ambos')) {
    $inventario = [pscustomobject]@{
        Generado      = (Get-Date).ToString('o')
        VersionScript = '1.0.0'
        Equipo        = $sistema
        Discos        = @($discos | Where-Object { $null -ne $_ })
        DiscosFisicos = @($fisicos | Where-Object { $null -ne $_ })
        Red           = @($red | Where-Object { $null -ne $_ })
        Programas     = @($programas | Where-Object { $null -ne $_ })
        Actualizaciones = @($parches | Where-Object { $null -ne $_ })
        Errores       = @($errores)
    }
    try {
        $inventario | ConvertTo-Json -Depth 6 |
            Set-Content -LiteralPath (Join-Path $OutFolder 'inventario.json') -Encoding UTF8 -ErrorAction Stop
    }
    catch {
        Add-Error -Seccion 'inventario.json' -Mensaje $_.Exception.Message
    }
}

if ($errores.Count -gt 0) {
    $errores | Set-Content -LiteralPath (Join-Path $OutFolder 'errores.txt') -Encoding UTF8
}
$resumen | Set-Content -LiteralPath (Join-Path $OutFolder 'resumen.txt') -Encoding UTF8

$resumen | ForEach-Object { Write-Host ("  {0}" -f $_) }
Write-Host ''
$duracion = [math]::Round(((Get-Date) - $inicio).TotalSeconds, 1)
Write-Host ("Listo en {0} s. Archivos en {1}" -f $duracion, $OutFolder) -ForegroundColor Green
