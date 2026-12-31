<#
.SYNOPSIS
    Inventario basico de una PC con Windows.

.DESCRIPTION
    Junta datos de sistema, hardware, discos, red y programas instalados.
    Exporta todo a CSV en la carpeta indicada y muestra un resumen por pantalla.
    No modifica nada en el equipo.

.PARAMETER OutFolder
    Carpeta donde se guardan los CSV. Por defecto: %USERPROFILE%\Inventario-PC

.EXAMPLE
    .\Inventario-PC.ps1

.EXAMPLE
    .\Inventario-PC.ps1 -OutFolder E:\cliente-2026-01-15
#>
[CmdletBinding()]
param(
    [string]$OutFolder = (Join-Path $env:USERPROFILE 'Inventario-PC')
)

$ErrorActionPreference = 'Continue'

function Write-Paso {
    param([string]$Texto)
    Write-Host "==> $Texto" -ForegroundColor Cyan
}

if (-not (Test-Path -LiteralPath $OutFolder)) {
    New-Item -ItemType Directory -Path $OutFolder -Force | Out-Null
}

Write-Paso "Recolectando informacion del sistema"
$os = Get-CimInstance -ClassName Win32_OperatingSystem
$cs = Get-CimInstance -ClassName Win32_ComputerSystem
$bios = Get-CimInstance -ClassName Win32_BIOS
$cpu = Get-CimInstance -ClassName Win32_Processor | Select-Object -First 1

$sistema = [pscustomobject]@{
    Equipo          = $env:COMPUTERNAME
    Usuario         = "$env:USERDOMAIN\$env:USERNAME"
    Fabricante      = $cs.Manufacturer
    Modelo          = $cs.Model
    NumeroDeSerie   = $bios.SerialNumber
    SistemaOperativo= $os.Caption
    Version         = $os.Version
    Arquitectura    = $os.OSArchitecture
    Instalado       = $os.InstallDate
    UltimoArranque  = $os.LastBootUpTime
    CPU             = $cpu.Name
    Nucleos         = $cpu.NumberOfCores
    Hilos           = $cpu.NumberOfLogicalProcessors
    RAM_GB          = [math]::Round($cs.TotalPhysicalMemory / 1GB, 2)
    Dominio         = $cs.Domain
}

Write-Paso "Recolectando discos"
$discos = Get-CimInstance -ClassName Win32_LogicalDisk -Filter 'DriveType = 3' | ForEach-Object {
    [pscustomobject]@{
        Unidad        = $_.DeviceID
        Etiqueta      = $_.VolumeName
        SistemaArchivos = $_.FileSystem
        Total_GB      = [math]::Round($_.Size / 1GB, 2)
        Libre_GB      = [math]::Round($_.FreeSpace / 1GB, 2)
        UsadoPct      = if ($_.Size -gt 0) { [math]::Round((($_.Size - $_.FreeSpace) / $_.Size) * 100, 1) } else { $null }
    }
}

Write-Paso "Recolectando discos fisicos"
$fisicos = Get-PhysicalDisk -ErrorAction SilentlyContinue | ForEach-Object {
    [pscustomobject]@{
        Disco         = $_.FriendlyName
        Medio         = $_.MediaType
        Salud         = $_.HealthStatus
        Estado        = $_.OperationalStatus
        Tamano_GB     = [math]::Round($_.Size / 1GB, 2)
    }
}

Write-Paso "Recolectando adaptadores de red"
$red = Get-NetIPConfiguration -ErrorAction SilentlyContinue | ForEach-Object {
    [pscustomobject]@{
        Interfaz   = $_.InterfaceAlias
        Estado     = $_.NetAdapter.Status
        IPv4       = ($_.IPv4Address.IPAddress -join ', ')
        Gateway    = ($_.IPv4DefaultGateway.NextHop -join ', ')
        DNS        = ($_.DNSServer | Where-Object { $_.AddressFamily -eq 2 } | ForEach-Object { $_.ServerAddresses }) -join ', '
        MAC        = (Get-NetAdapter -Name $_.InterfaceAlias -ErrorAction SilentlyContinue).MacAddress
    }
}

Write-Paso "Recolectando programas instalados (puede tardar un minuto)"
$rutas = @(
    'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
    'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
    'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
)
$programas = Get-ItemProperty -Path $rutas -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName } |
    Select-Object DisplayName, DisplayVersion, Publisher, InstallDate |
    Sort-Object DisplayName -Unique

Write-Paso "Recolectando actualizaciones recientes"
$parches = Get-HotFix -ErrorAction SilentlyContinue |
    Sort-Object InstalledOn -Descending |
    Select-Object -First 15 HotFixID, Description, InstalledOn

Write-Paso "Guardando archivos en $OutFolder"
$sistema   | Export-Csv -LiteralPath (Join-Path $OutFolder 'sistema.csv')   -NoTypeInformation -Encoding UTF8
$discos    | Export-Csv -LiteralPath (Join-Path $OutFolder 'discos.csv')    -NoTypeInformation -Encoding UTF8
if ($fisicos) { $fisicos | Export-Csv -LiteralPath (Join-Path $OutFolder 'discos-fisicos.csv') -NoTypeInformation -Encoding UTF8 }
$red       | Export-Csv -LiteralPath (Join-Path $OutFolder 'red.csv')       -NoTypeInformation -Encoding UTF8
$programas | Export-Csv -LiteralPath (Join-Path $OutFolder 'programas.csv') -NoTypeInformation -Encoding UTF8
$parches   | Export-Csv -LiteralPath (Join-Path $OutFolder 'actualizaciones.csv') -NoTypeInformation -Encoding UTF8

Write-Host ''
Write-Host 'Resumen' -ForegroundColor Green
Write-Host ("  Equipo : {0} ({1} {2})" -f $sistema.Equipo, $sistema.Fabricante, $sistema.Modelo)
Write-Host ("  Sistema: {0}" -f $sistema.SistemaOperativo)
Write-Host ("  CPU    : {0} ({1} nucleos / {2} hilos)" -f $sistema.CPU, $sistema.Nucleos, $sistema.Hilos)
Write-Host ("  RAM    : {0} GB" -f $sistema.RAM_GB)
foreach ($d in $discos) {
    Write-Host ("  Disco  : {0} {1} GB libres de {2} GB ({3}% usado)" -f $d.Unidad, $d.Libre_GB, $d.Total_GB, $d.UsadoPct)
}
Write-Host ("  Programas instalados: {0}" -f @($programas).Count)
Write-Host ''
Write-Host ("Listo. Archivos en {0}" -f $OutFolder) -ForegroundColor Green
