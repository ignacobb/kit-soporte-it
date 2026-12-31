# Plan de mantenimiento

Qué se va a hacer en el proyecto y en qué orden. Cada punto es una tarea concreta, con su issue
cuando está abierto. La regla es simple: si una semana no deja al menos un cambio real en el repo,
no cuenta.

## Estado al 2026-12-31

- v1.0.0 publicada: dos scripts, documentación, pruebas de humo y CI en verde.
- Los scripts pasan el análisis de sintaxis y las pruebas con cmdlets simulados.
- **Pendiente y es lo primero: la verificación en Windows real.** Todo lo demás depende de eso.

## Semana 1 (2027-01-01 a 2027-01-07): verificación en Windows real

- Correr `Inventario-PC.ps1` y `Diagnostico-Red.ps1` en al menos tres equipos distintos:
  Windows 11 con SSD, Windows 10 con HDD y un equipo sin permisos de administrador.
- Anotar en cada corrida: versión de Windows, build, tiempo total, secciones que fallaron.
- Corregir lo que aparezca. Cada corrección, un commit con el detalle en el mensaje.
- Publicar v1.0.1 con las correcciones y la tabla de equipos probados en el README.

## Semana 2 (2027-01-08 a 2027-01-14): datos SMART y salud de discos

- Leer el estado SMART de cada disco físico (`Get-StorageReliabilityCounter`) y agregarlo a
  `discos-fisicos.csv`: horas de uso, errores de lectura, temperatura, desgaste del SSD.
- Si el equipo no expone esos contadores, anotarlo como error de sección y seguir.
- Sumar la prueba de humo correspondiente.
- Publicar v1.1.0.

## Semana 3 (2027-01-15 a 2027-01-21): salida para el técnico

- Agregar `-Comprimir` para dejar un único ZIP por cliente con todos los archivos.
- Agregar al `resumen.txt` los avisos automáticos: disco por debajo del 10% libre, RAM menor a 8 GB,
  Windows sin actualizaciones en los últimos 60 días, equipo encendido hace más de 15 días.
- Documentar cada aviso en `docs/campos.md`.
- Publicar v1.2.0.

## Semana 4 (2027-01-22 a 2027-01-28): uso real y segunda postulación

- Usar el kit en al menos cinco visitas reales de soporte y anotar qué faltó.
- Publicar una guía corta de uso en terreno (`docs/uso-en-terreno.md`) con el flujo completo:
  qué correr primero, qué mirar, qué dejarle al cliente.
- Revisar los issues abiertos, cerrar lo resuelto y responder lo que quede.
- Con cuatro semanas de commits, una release por semana y uso real, volver a postular al programa
  Codex for Open Source.

## Cómo se mide

| Semana | Se cumple si |
| --- | --- |
| 1 | Hay una tabla de equipos probados en el README y una release v1.0.1. |
| 2 | `discos-fisicos.csv` trae datos SMART en un equipo real y hay release v1.1.0. |
| 3 | Existe `-Comprimir`, los avisos automáticos funcionan y hay release v1.2.0. |
| 4 | Hay cinco visitas documentadas, guía de terreno publicada y postulación enviada. |

## Lo que no se hace

- No se compran estrellas, seguidores ni forks.
- No se crean cuentas para inflar el proyecto.
- No se declara probado nada que no se haya corrido en una máquina real.
