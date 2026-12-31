# Windows IT support kit

[![Tests](https://github.com/ignacobb/kit-soporte-it/actions/workflows/ci.yml/badge.svg)](https://github.com/ignacobb/kit-soporte-it/actions/workflows/ci.yml)

Two PowerShell scripts to inventory and diagnose a Windows PC during an on-site support visit.
No installation, no external dependencies, no data sent anywhere: everything stays on the local
disk in files you can open with Excel or any text editor.

| Script | What it does | Output |
| --- | --- | --- |
| `Inventario-PC.ps1` | System, hardware, disks, network, installed programs, updates. | CSV + JSON + `resumen.txt` |
| `Diagnostico-Red.ps1` | IP config, gateway, DNS, latency, ports, Wi-Fi, firewall. | TXT + JSON |

## The problem it solves

Collecting a PC's details by hand takes twenty to forty minutes: system properties, one disk at a
time, model and serial number, installed programs, a quick network check. Notes taken by hand get
lost, mistyped, or cannot be compared between visits.

These two scripts do that collection in one or two minutes, with the same structure every time, and
leave files you can archive per client and diff against the previous visit.

## Requirements

- Windows 10 or 11 (also works on Windows 8.1 and Server 2012 or later).
- Windows PowerShell 5.1, the one that ships with Windows. PowerShell 7 is not required.
- PowerShell **as administrator** for a complete inventory. Without admin rights it still runs but
  some sections are missing (physical disks, updates, firewall).
- No internet, no gallery modules, no domain permissions.

## Usage

1. Copy the folder to the target PC. A USB stick is enough.
2. Open PowerShell as administrator in that folder.
3. If script execution is blocked, allow it for that session only:

   ```powershell
   Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
   ```

4. Run the script you need:

   ```powershell
   .\Inventario-PC.ps1
   .\Diagnostico-Red.ps1
   ```

Results land in `%USERPROFILE%\Inventario-PC\` and `%USERPROFILE%\Diagnostico-Red\` unless you pass
another folder with `-OutFolder`.

### Examples

```powershell
# Full inventory, saved on a USB stick named after the client
.\Inventario-PC.ps1 -OutFolder E:\clients\corner-bakery\2026-01-15

# Fast inventory: skip programs and updates (about 30 seconds)
.\Inventario-PC.ps1 -SinProgramas -SinActualizaciones

# JSON only, to process with another script
.\Inventario-PC.ps1 -Formato JSON

# Network check with 20 pings per target and port tests
.\Diagnostico-Red.ps1 -PingCount 20 -TestPorts

# Check custom targets, such as the office server
.\Diagnostico-Red.ps1 -Destinos 192.168.0.10, 8.8.8.8
```

Parameter names are in Spanish because the scripts are written for Spanish-speaking technicians;
the values (`CSV`, `JSON`, `Ambos`) follow the same language.

## Parameters

### Inventario-PC.ps1

| Parameter | Type | Default | Purpose |
| --- | --- | --- | --- |
| `-OutFolder` | string | `%USERPROFILE%\Inventario-PC` | Output folder, created if missing. |
| `-Formato` | `CSV`, `JSON`, `Ambos` | `Ambos` | Which files to write. |
| `-SinProgramas` | switch | off | Skip the installed-programs scan. |
| `-SinActualizaciones` | switch | off | Skip the update listing (`Get-HotFix`). |

### Diagnostico-Red.ps1

| Parameter | Type | Default | Purpose |
| --- | --- | --- | --- |
| `-OutFolder` | string | `%USERPROFILE%\Diagnostico-Red` | Output folder. |
| `-PingCount` | 1 to 200 | `10` | Pings per target. |
| `-TestPorts` | switch | off | Test ports 53, 80 and 443 against public targets. |
| `-Destinos` | string[] | `1.1.1.1`, `8.8.8.8`, `www.google.com` | Latency targets. |
| `-Formato` | `TXT`, `JSON`, `Ambos` | `Ambos` | Which files to write. |

## Output files

| File | Content |
| --- | --- |
| `sistema.csv` | Machine, user, vendor, model, serial, Windows edition, build, CPU, RAM, domain. |
| `discos.csv` | Logical drives: total, free, used percentage. |
| `discos-fisicos.csv` | Physical disks: media type, health, status, size. |
| `red.csv` | Interface, status, IPv4, gateway, DNS, MAC. |
| `programas.csv` | Name, version, publisher, install date. |
| `actualizaciones.csv` | Last 15 installed updates. |
| `inventario.json` | Everything above in one file, plus collected errors. |
| `resumen.txt` | One-page summary, the first thing to read. |
| `errores.txt` | Only when something failed: which section and why. |
| `diagnostico-red-*.txt` | Full network report, ready to attach to a ticket. |
| `diagnostico-red-*.json` | The same report as JSON. |

The full field dictionary is in [`docs/campos.md`](docs/campos.md) (Spanish).

## What it does not do

- Installs nothing, changes no settings, deletes no files.
- Sends data nowhere: no telemetry, no cloud upload, no API calls.
- Needs no domain permissions and no internet access.
- Is not continuous monitoring: it is a snapshot of the moment.

## Tests

```powershell
pwsh -File tests/Run-Tests.ps1
```

The tests mock the Windows cmdlets with sample data and check that both scripts produce the expected
files and content, including when a section fails. They run on PowerShell 7 anywhere and on Windows.

Current status: the scripts pass the smoke tests and the syntax check. **Real Windows hardware
verification is still pending**; if you run them and something fails, please open an issue with the
error message and the contents of `errores.txt`.

## Contributing

See [`CONTRIBUTING.md`](CONTRIBUTING.md). Changes are recorded in [`CHANGELOG.md`](CHANGELOG.md).

## License

MIT. See [`LICENSE`](LICENSE).

---

Versión en español: [`README.md`](README.md).
