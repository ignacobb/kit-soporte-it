# Kit de soporte IT para Windows

[![Pruebas](https://github.com/ignacobb/kit-soporte-it/actions/workflows/ci.yml/badge.svg)](https://github.com/ignacobb/kit-soporte-it/actions/workflows/ci.yml)

Dos scripts de PowerShell para relevar y diagnosticar una PC con Windows durante una visita técnica.
Sin instalar nada, sin dependencias externas y sin mandar datos a ningún lado: todo queda en el disco
local, en archivos que podés abrir con Excel o con cualquier editor.

Sirve para el trabajo real de soporte: llegar a la máquina, correr dos comandos y salir con el
inventario del equipo y el estado de la red en la mano.

| Script | Para qué sirve | Salida |
| --- | --- | --- |
| `Inventario-PC.ps1` | Sistema, hardware, discos, red, programas instalados y actualizaciones. | CSV + JSON + `resumen.txt` |
| `Diagnostico-Red.ps1` | IP, gateway, DNS, latencia, puertos, Wi-Fi, firewall. | TXT + JSON |

## El problema que resuelve

Relevar una PC a mano lleva entre veinte y cuarenta minutos: abrir propiedades del sistema, mirar
discos uno por uno, copiar el modelo y el número de serie, anotar los programas, probar la red.
Y lo que se anota a mano después se pierde, se transcribe mal o no se puede comparar entre visitas.

Estos dos scripts hacen ese relevamiento en uno o dos minutos, con la misma estructura siempre, y
dejan archivos que se archivan por cliente y se comparan con la visita anterior.

## Requisitos

- Windows 10 u 11 (también funciona en Windows 8.1 y Server 2012 en adelante).
- Windows PowerShell 5.1, el que viene con Windows. No hace falta instalar PowerShell 7.
- PowerShell **como administrador** para el inventario completo. Sin permisos de administrador
  igual corre, pero faltan datos (discos físicos, actualizaciones, firewall).
- No requiere internet, ni módulos de la galería, ni permisos de dominio.

## Uso paso a paso

1. Copiá la carpeta a la PC que vas a revisar. Un pendrive alcanza.
2. Abrí PowerShell como administrador en esa carpeta
   (botón derecho sobre la carpeta → *Abrir en Terminal* / *Abrir ventana de PowerShell aquí*).
3. Si Windows bloquea la ejecución de scripts, habilitá solo para esa sesión:

   ```powershell
   Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
   ```

4. Corré el script que necesites:

   ```powershell
   .\Inventario-PC.ps1
   .\Diagnostico-Red.ps1
   ```

Los resultados quedan en `%USERPROFILE%\Inventario-PC\` y `%USERPROFILE%\Diagnostico-Red\`
salvo que indiques otra carpeta con `-OutFolder`.

### Ejemplos

```powershell
# Inventario completo, guardado en el pendrive con el nombre del cliente
.\Inventario-PC.ps1 -OutFolder E:\clientes\panaderia-la-esquina\2026-01-15

# Inventario rápido: sin programas instalados ni actualizaciones (30 segundos)
.\Inventario-PC.ps1 -SinProgramas -SinActualizaciones

# Solo JSON, para procesarlo después con otro script
.\Inventario-PC.ps1 -Formato JSON

# Diagnóstico de red con 20 pings por destino y prueba de puertos
.\Diagnostico-Red.ps1 -PingCount 20 -TestPorts

# Diagnóstico contra destinos propios (por ejemplo el servidor de la oficina)
.\Diagnostico-Red.ps1 -Destinos 192.168.0.10, 8.8.8.8
```

## Parámetros

### Inventario-PC.ps1

| Parámetro | Tipo | Por defecto | Qué hace |
| --- | --- | --- | --- |
| `-OutFolder` | texto | `%USERPROFILE%\Inventario-PC` | Carpeta donde se guardan los resultados. La crea si no existe. |
| `-Formato` | `CSV`, `JSON`, `Ambos` | `Ambos` | Qué archivos genera. |
| `-SinProgramas` | interruptor | apagado | Omite el relevamiento de programas instalados. |
| `-SinActualizaciones` | interruptor | apagado | Omite el listado de actualizaciones (`Get-HotFix`). |

### Diagnostico-Red.ps1

| Parámetro | Tipo | Por defecto | Qué hace |
| --- | --- | --- | --- |
| `-OutFolder` | texto | `%USERPROFILE%\Diagnostico-Red` | Carpeta donde se guarda el informe. |
| `-PingCount` | 1 a 200 | `10` | Cantidad de pings por destino. |
| `-TestPorts` | interruptor | apagado | Prueba los puertos 53, 80 y 443 contra los destinos públicos. |
| `-Destinos` | lista | `1.1.1.1`, `8.8.8.8`, `www.google.com` | Destinos para medir latencia. |
| `-Formato` | `TXT`, `JSON`, `Ambos` | `Ambos` | Qué archivos genera. |

## Qué genera

### Inventario

| Archivo | Contenido |
| --- | --- |
| `sistema.csv` | Equipo, usuario, fabricante, modelo, número de serie, Windows, build, CPU, RAM, dominio. |
| `discos.csv` | Unidades lógicas: total, libre y porcentaje usado. |
| `discos-fisicos.csv` | Discos físicos: medio (SSD/HDD), salud, estado, tamaño. |
| `red.csv` | Interfaz, estado, IPv4, gateway, DNS y MAC. |
| `programas.csv` | Nombre, versión, editor e instalación de cada programa. |
| `actualizaciones.csv` | Últimas 15 actualizaciones instaladas. |
| `inventario.json` | Todo lo anterior en un solo archivo, más los errores. |
| `resumen.txt` | Resumen de una carilla, el que se lee primero. |
| `errores.txt` | Solo si algo falló: qué sección y por qué. |

### Diagnóstico de red

| Archivo | Contenido |
| --- | --- |
| `diagnostico-red-AAAAMMDD-HHMMSS.txt` | Informe completo en texto, listo para adjuntar. |
| `diagnostico-red-AAAAMMDD-HHMMSS.json` | El mismo informe en JSON, para procesarlo. |

El diccionario completo de campos está en [`docs/campos.md`](docs/campos.md).

## Salida de ejemplo

Así se ve el resumen del inventario (salida real del script con los datos simulados de las pruebas):

```text
Inventario - 2026-12-31 17:04:59
Equipo : SOPORTE-01 (Dell Inc. OptiPlex 7090)
Sistema: Microsoft Windows 11 Pro build 22631
CPU    : Intel(R) Core(TM) i5-10500 (6 nucleos / 12 hilos)
RAM    : 16 GB
Serie  : ABC1234
Disco  : C: 93.13 GB libres de 465.76 GB (80% usado)
Disco  : D: 838.19 GB libres de 931.51 GB (10% usado)
Fisico : Samsung SSD 980 SSD salud Healthy
Red    : Ethernet 192.168.0.24 gw 192.168.0.1 dns 192.168.0.1, 8.8.8.8
Programas instalados: 2
Errores: 0
```

Y así el informe de red:

```text
Interfaz : Ethernet (Up)
  IPv4   : 192.168.0.24
  Gateway: 192.168.0.1
  DNS    : 192.168.0.1, 8.8.8.8
  DHCP   : Enabled
192.168.0.1            promedio 12 ms | min 11 | max 13 | perdidos 0/3
```

## Qué no hace

- No instala nada, no cambia configuración y no borra archivos.
- No manda datos a ningún lado: no hay telemetría, ni subida a la nube, ni llamadas a APIs.
- No requiere permisos de dominio ni acceso a internet.
- No reemplaza una herramienta de monitoreo continuo: es una foto del momento.

## Pruebas

```powershell
pwsh -File tests/Run-Tests.ps1
```

Las pruebas simulan los cmdlets de Windows con datos de ejemplo y verifican que los scripts
generen los archivos, con el contenido esperado, incluso cuando una sección falla.
Corren en PowerShell 7 en cualquier sistema, y también en Windows.

Estado actual: los scripts pasan las pruebas de humo y el análisis de sintaxis. **Falta la
verificación en una máquina Windows real** con hardware variado; si la corrés y algo falla,
abrí un issue con el mensaje de error y la salida de `errores.txt`.

## Contribuir

Ver [`CONTRIBUTING.md`](CONTRIBUTING.md). Los cambios se registran en [`CHANGELOG.md`](CHANGELOG.md).

## Licencia

MIT. Ver [`LICENSE`](LICENSE).

---

English version: [`README.en.md`](README.en.md).
