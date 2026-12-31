# Changelog

Todos los cambios importantes de este proyecto se registran en este archivo.

El formato sigue [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/) y el proyecto usa
[Versionado Semántico](https://semver.org/lang/es/).

## [Sin publicar]

### Por venir

- Verificación en equipos Windows reales con hardware variado (SSD, HDD, Wi-Fi, equipos sin admin).
- Lectura de datos SMART de los discos.
- Opción de comprimir la salida en un ZIP por cliente.

## [1.0.0] - 2026-12-31

### Agregado

- `Inventario-PC.ps1`: relevamiento de sistema, hardware, discos lógicos y físicos, red, programas
  instalados y actualizaciones, con salida a CSV y JSON, `resumen.txt` y `errores.txt`.
- `Diagnostico-Red.ps1`: informe de configuración IP, latencia, DNS, puertos, Wi-Fi, perfil de red y
  firewall, con salida a TXT y JSON.
- Parámetros `-Formato`, `-SinProgramas`, `-SinActualizaciones`, `-PingCount`, `-TestPorts` y
  `-Destinos`.
- Manejo de errores por sección: si una parte falla, el resto se completa y el error queda anotado.
- `tests/Run-Tests.ps1` con pruebas de humo sobre cmdlets simulados.
- Documentación de campos en `docs/campos.md`.
- README en español e inglés, guía de contribución y plantillas de issue.
- Integración continua que valida la sintaxis y corre las pruebas en cada push.

### Cambiado

- Los dos scripts se reescribieron sobre la base inicial del mismo día: antes imprimían todo por
  pantalla y escribían un solo formato, ahora separan recolección, salida y errores.
- `Diagnostico-Red.ps1` detecta la versión de PowerShell para usar `Test-Connection` de forma
  compatible con 5.1 y con 7.

### Corregido

- El cálculo de porcentaje de disco usaba una expresión condicional dentro del literal del objeto,
  que no es válida en Windows PowerShell 5.1. Ahora se calcula antes.
- La detección de permisos de administrador ya no corta el script si el contexto no expone la
  identidad de Windows.
- La lectura de Wi-Fi ya no depende de un texto con acentos que se rompía según la configuración
  regional del equipo.

## [0.1.0] - 2026-12-31

### Agregado

- Versión inicial: `Inventario-PC.ps1`, `Diagnostico-Red.ps1`, `README.md` y licencia MIT.
