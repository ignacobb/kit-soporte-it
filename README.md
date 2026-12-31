# Kit de soporte IT para Windows

Scripts de PowerShell para relevar y diagnosticar PCs de hogares y PyMEs sin instalar nada.
Pensados para trabajo de soporte técnico real: llegar a la máquina, correr dos scripts y tener
el inventario y el diagnóstico en la mano.

Escrito para Windows 10 y Windows 11 con PowerShell 5.1, el que viene con Windows. Usa solo cmdlets que existen en esa versión (CIM, NetTCPIP, Storage).

## Contenido

| Script | Para qué sirve | Salida |
| --- | --- | --- |
| `Inventario-PC.ps1` | Releva sistema, hardware, discos, red y programas instalados. | CSVs + resumen en pantalla |
| `Diagnostico-Red.ps1` | Revisa IP, gateway, DNS, latencia, puertos y señal Wi-Fi. | TXT con el informe |

## Cómo se usa

1. Copiar la carpeta a la PC (un pendrive alcanza).
2. Abrir PowerShell **como administrador** en esa carpeta.
3. Si Windows bloquea la ejecución de scripts:

   ```powershell
   Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
   ```

4. Correr el script que corresponda:

   ```powershell
   .\Inventario-PC.ps1
   .\Diagnostico-Red.ps1
   ```

Los resultados quedan en `%USERPROFILE%\Inventario-PC\` y `%USERPROFILE%\Diagnostico-Red\`
salvo que se indique otra carpeta con `-OutFolder`.

### Ejemplos

```powershell
# Inventario completo en un pendrive
.\Inventario-PC.ps1 -OutFolder E:\cliente-2026-01-15

# Diagnóstico de red de 20 pings al gateway y prueba de los puertos más usados
.\Diagnostico-Red.ps1 -PingCount 20 -TestPorts
```

## Qué no hace

- No instala nada, no cambia configuración y no borra archivos.
- No manda datos a ningún lado: todo queda en el disco local.
- No requiere permisos de dominio ni acceso a internet.

## Licencia

MIT. Ver `LICENSE`.
