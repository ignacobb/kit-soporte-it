# Diccionario de campos

Qué significa cada columna de los CSV y cada clave del JSON. Todos los archivos se escriben en
UTF-8. Los CSV usan coma como separador y no llevan fila de tipos (`-NoTypeInformation`), así que
Excel los abre directo.

## Inventario

### `sistema.csv` / `inventario.json` → `Equipo`

| Campo | Origen | Significado |
| --- | --- | --- |
| `Equipo` | `$env:COMPUTERNAME` | Nombre del equipo en la red. |
| `Usuario` | `$env:USERDOMAIN\$env:USERNAME` | Usuario que corrió el script y su dominio o equipo local. |
| `Fabricante` | `Win32_ComputerSystem.Manufacturer` | Marca del equipo. En equipos armados suele decir "To Be Filled By O.E.M.". |
| `Modelo` | `Win32_ComputerSystem.Model` | Modelo comercial. Sirve para buscar drivers y garantía. |
| `NumeroDeSerie` | `Win32_BIOS.SerialNumber` | Número de serie del equipo (no del disco). |
| `SistemaOperativo` | `Win32_OperatingSystem.Caption` | Edición de Windows. |
| `Version` | `Win32_OperatingSystem.Version` | Versión del kernel (por ejemplo `10.0.22631`). |
| `Build` | `Win32_OperatingSystem.BuildNumber` | Número de compilación. Es el dato que se usa para saber si el equipo está al día. |
| `Arquitectura` | `Win32_OperatingSystem.OSArchitecture` | 64 o 32 bits. |
| `Instalado` | `Win32_OperatingSystem.InstallDate` | Fecha de instalación de Windows. Un equipo reinstalado hace un mes se nota acá. |
| `UltimoArranque` | `Win32_OperatingSystem.LastBootUpTime` | Último encendido. Si dice hace 40 días, no se reinició ni para los parches. |
| `CPU` | `Win32_Processor.Name` | Modelo del procesador. |
| `Nucleos` | `Win32_Processor.NumberOfCores` | Núcleos físicos. |
| `Hilos` | `Win32_Processor.NumberOfLogicalProcessors` | Hilos lógicos. |
| `RAM_GB` | `Win32_ComputerSystem.TotalPhysicalMemory` | Memoria instalada, en GB. |
| `Dominio` | `Win32_ComputerSystem.Domain` | Dominio o grupo de trabajo. |
| `Administrador` | identidad del proceso | `True` si el script corrió elevado. Si dice `False`, faltan datos. |

### `discos.csv` → `Discos`

| Campo | Origen | Significado |
| --- | --- | --- |
| `Unidad` | `Win32_LogicalDisk.DeviceID` | Letra de la unidad. |
| `Etiqueta` | `VolumeName` | Nombre del volumen. |
| `SistemaArchivos` | `FileSystem` | NTFS, exFAT, FAT32. |
| `Total_GB` | `Size` | Tamaño total. |
| `Libre_GB` | `FreeSpace` | Espacio libre. |
| `UsadoPct` | calculado | Porcentaje usado, un decimal. Vacío si la unidad reporta tamaño 0 (unidades ópticas o montajes raros). |

Criterio rápido de soporte: por debajo del 10% libre, Windows empieza a fallar en actualizaciones
y en el archivo de paginación.

### `discos-fisicos.csv` → `DiscosFisicos`

| Campo | Origen | Significado |
| --- | --- | --- |
| `Disco` | `Get-PhysicalDisk.FriendlyName` | Nombre del disco. |
| `Medio` | `MediaType` | `SSD`, `HDD`, `Unspecified`. |
| `Salud` | `HealthStatus` | `Healthy`, `Warning`, `Unhealthy`. Un `Warning` es motivo para revisar SMART. |
| `Estado` | `OperationalStatus` | Estado operativo que reporta Windows. |
| `Tamano_GB` | `Size` | Capacidad del disco físico. |

Esta sección necesita permisos de administrador y Windows 8 o superior. Si el equipo no la soporta,
el script sigue y lo anota en `errores.txt`.

### `red.csv` → `Red`

| Campo | Origen | Significado |
| --- | --- | --- |
| `Interfaz` | `Get-NetIPConfiguration.InterfaceAlias` | Nombre del adaptador. |
| `Estado` | `NetAdapter.Status` | `Up`, `Down`, `Disconnected`. |
| `IPv4` | `IPv4Address.IPAddress` | Direcciones IPv4 del adaptador. |
| `Gateway` | `IPv4DefaultGateway.NextHop` | Puerta de enlace. |
| `DNS` | `DNSServer` (familia IPv4) | Servidores DNS configurados. |
| `MAC` | `Get-NetAdapter.MacAddress` | Dirección física del adaptador. |

### `programas.csv` → `Programas`

| Campo | Origen | Significado |
| --- | --- | --- |
| `DisplayName` | registro de desinstalación | Nombre del programa. |
| `DisplayVersion` | registro de desinstalación | Versión. |
| `Publisher` | registro de desinstalación | Editor. |
| `InstallDate` | registro de desinstalación | Fecha de instalación en formato `AAAAMMDD`, tal como la escribe el instalador. Muchos programas no la completan. |

Se leen las tres ramas del registro (64 bits, 32 bits y usuario actual) y se descartan las entradas
sin nombre visible. Un programa instalado solo para otro usuario no aparece.

### `actualizaciones.csv` → `Actualizaciones`

| Campo | Origen | Significado |
| --- | --- | --- |
| `HotFixID` | `Get-HotFix` | Identificador del parche (`KB...`). |
| `Description` | `Get-HotFix` | Tipo de actualización. |
| `InstalledOn` | `Get-HotFix` | Fecha de instalación. |

Se guardan las últimas 15, ordenadas de la más nueva a la más vieja.

### `inventario.json`

Un solo objeto con las claves `Generado` (fecha ISO 8601), `VersionScript`, `Equipo`, `Discos`,
`DiscosFisicos`, `Red`, `Programas`, `Actualizaciones` y `Errores`. Cada clave repite los campos del
CSV correspondiente. `Errores` es una lista de textos `seccion: mensaje`; si está vacía, todo se
relevó sin problemas.

## Diagnóstico de red

### `diagnostico-red-*.txt` y `.json`

| Clave JSON | Sección del TXT | Significado |
| --- | --- | --- |
| `Generado` | encabezado | Fecha y hora del informe (ISO 8601). |
| `Equipo`, `Usuario` | encabezado | Máquina y usuario que corrieron el script. |
| `Interfaces` | Configuración IP | Una entrada por adaptador: `Interfaz`, `Estado`, `IPv4`, `Gateway`, `DNS`, `DHCP`. |
| `Latencia` | Latencia | Una entrada por destino: `Destino`, `Enviados`, `Recibidos`, `Perdidos`, `PerdidaPct`, `PromedioMs`, `MinimoMs`, `MaximoMs`. |
| `Dns` | Resolución DNS | `Nombre`, `Direcciones`, `Error`. Si la resolución falla, `Error` trae el mensaje. |
| `Puertos` | Puertos | `Destino`, `Puerto`, `Abierto`. Solo aparece con `-TestPorts`. |
| `Wifi` | Wi-Fi | Las líneas de `netsh wlan show interfaces` que importan: SSID, señal, estado, canal, velocidad. |
| `Red` | Perfil de red y firewall | `Interfaz`, `Categoria` (`Public`, `Private`, `DomainAuthenticated`). |
| `Firewall` | Perfil de red y firewall | `Perfil`, `Activo`. |
| `Errores` | avisos dentro de cada sección | Lista de `seccion: mensaje` para lo que no se pudo leer. |

### Cómo leer la latencia

| Promedio al gateway | Lectura |
| --- | --- |
| menos de 5 ms y 0% de pérdida | Red local sana. |
| más de 10 ms o pérdida mayor a 0% | Wi-Fi con interferencia, cable o switch con problemas, o el gateway saturado. |
| sin respuesta | El equipo no está en la red, o el gateway bloquea ICMP. |

Latencia a internet por debajo de 150 ms es normal en Argentina; por encima de 250 ms se siente en
videollamadas. La pérdida de paquetes importa más que el promedio: 2% de pérdida rompe una llamada
aunque el promedio sea bueno.
