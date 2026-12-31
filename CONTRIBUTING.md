# Cómo contribuir

Gracias por tomarte el trabajo. Este kit lo usa gente que está en la casa de un cliente, con la PC
de otro adelante: lo que se agrega tiene que funcionar la primera vez y no puede romper nada.

## Antes de abrir un issue

- Corré el script con `-Verbose` y mirá si el error aparece.
- Revisá `errores.txt` en la carpeta de salida: casi siempre dice qué sección falló y por qué.
- Buscá si ya hay un issue abierto con el mismo mensaje.

## Cómo reportar un problema

Usá la plantilla de issue. Necesitamos, como mínimo:

- Versión de Windows y número de build (`winver`).
- Versión de PowerShell (`$PSVersionTable.PSVersion`).
- Si corriste como administrador.
- El mensaje de error completo y las últimas líneas de `errores.txt`.
- Qué esperabas que pasara y qué pasó.

Sin eso no se puede reproducir, y un issue que no se puede reproducir se cierra.

## Cómo proponer un cambio

1. Abrí un issue antes de escribir código, salvo que sea un error evidente. Así no trabajás al pedo.
2. Hacé un fork y trabajá en una rama con nombre claro (`fix/wifi-sin-acentos`).
3. Corré las pruebas: `pwsh -File tests/Run-Tests.ps1`. Si agregás una sección nueva, agregá su prueba.
4. Mandá el pull request explicando qué problema resuelve y cómo lo probaste.

## Reglas del código

- **Compatible con Windows PowerShell 5.1.** Es el que viene con Windows. Nada de operadores de
  PowerShell 7 (`??`, `?:`, `-Parallel`) ni de cmdlets que no existan en 5.1.
- **Archivos `.ps1` en ASCII.** PowerShell 5.1 lee los `.ps1` sin BOM como ANSI: un acento se rompe y
  puede cambiar el significado de una cadena. Los `.md` sí llevan acentos.
- **Cada sección nueva va en su propio `try/catch`** y anota el error con `Add-Error`. Un equipo con
  WMI roto no puede dejar el inventario a medias.
- **Nada de escrituras fuera de `-OutFolder`.** El script no modifica configuración, no instala y no
  borra. Si un cambio necesita escribir en otro lado, se discute en el issue antes.
- **Nada de red saliente** salvo los pings y las pruebas de puertos que ya existen y que el usuario
  pide explícitamente con parámetros.
- **Sin dependencias externas.** Nada de módulos de la galería, nada de ejecutables que haya que
  bajar. El script tiene que correr en un equipo recién formateado y sin internet.

## Estilo

- Nombres de funciones y parámetros en español, siguiendo el resto del proyecto.
- Verbos aprobados de PowerShell (`Get-`, `Test-`, `Add-`, `Write-`) para las funciones.
- Comentarios que expliquen por qué, no qué. El código ya dice qué hace.
- Mensajes de commit en el formato `tipo: descripción breve` (`feat:`, `fix:`, `docs:`, `test:`,
  `chore:`).

## Licencia

Al mandar un pull request aceptás que tu aporte se publique bajo la licencia MIT del proyecto.
