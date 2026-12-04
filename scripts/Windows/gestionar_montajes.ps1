<#
.SYNOPSIS
    Gestor interactivo y CLI de montajes SSHFS para Windows 11 - Red Sísmica del Austro (RSA).
.DESCRIPTION
    Lee dispositivos, rutas y llaves SSH desde montajes.json en la misma carpeta scripts/.
#>

param(
    [Parameter(Position = 0)]
    [string]$Comando = 'menu',

    [Parameter(Position = 1)]
    [string]$Dispositivo = 'todos'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

try {
    [Console]::InputEncoding = [System.Text.Encoding]::UTF8
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
} catch {
    # Algunos hosts no interactivos no permiten cambiar OutputEncoding
}

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ConfigPath = Join-Path $ScriptDir 'montajes.json'

# ------------------------------------------------------------------------------
# Utilidades de rutas y validación
# ------------------------------------------------------------------------------
function Convert-ToCygwinPath {
    param([Parameter(Mandatory = $true)][string]$WindowsPath)

    $full = [System.IO.Path]::GetFullPath($WindowsPath)
    if ($full -match '^([A-Za-z]):\\(.*)$') {
        $drive = $Matches[1].ToLowerInvariant()
        $rest = ($Matches[2] -replace '\\', '/').TrimEnd('/')
        if ([string]::IsNullOrEmpty($rest)) {
            return "/cygdrive/$drive"
        }
        return "/cygdrive/$drive/$rest"
    }
    return ($WindowsPath -replace '\\', '/')
}

function Expand-UserPath {
    param([string]$PathValue)

    if ([string]::IsNullOrWhiteSpace($PathValue)) {
        return ''
    }
    $trimmed = $PathValue.Trim()
    if ($trimmed -eq '~') {
        return $env:USERPROFILE
    }
    if ($trimmed -match '^~[\\/](.+)$') {
        return (Join-Path $env:USERPROFILE $Matches[1])
    }
    return $trimmed
}

function Resolve-RelativePath {
    param(
        [Parameter(Mandatory = $true)][string]$BaseDir,
        [Parameter(Mandatory = $true)][string]$TargetPath
    )

    $expanded = Expand-UserPath $TargetPath
    if ([System.IO.Path]::IsPathRooted($expanded)) {
        return [System.IO.Path]::GetFullPath($expanded)
    }
    return [System.IO.Path]::GetFullPath((Join-Path $BaseDir $expanded))
}

function Format-ProcessArg {
    param([Parameter(Mandatory = $true)][string]$Value)

    if ($Value -match '[\s"]') {
        return '"' + ($Value -replace '"', '\"') + '"'
    }
    return $Value
}

function Read-LogShared {
    param([string]$Path)

    if (-not (Test-Path -LiteralPath $Path)) {
        return ''
    }
    try {
        $fs = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        try {
            $sr = New-Object System.IO.StreamReader($fs, [System.Text.Encoding]::UTF8)
            try {
                return $sr.ReadToEnd().Trim()
            } finally {
                $sr.Dispose()
            }
        } finally {
            $fs.Dispose()
        }
    } catch {
        return ''
    }
}

function Test-PendingValue {
    param([object]$Value)

    if ($null -eq $Value) { return $true }
    $str = ([string]$Value).Trim()
    return ([string]::IsNullOrWhiteSpace($str) -or $str -ieq 'PENDIENTE')
}

# ------------------------------------------------------------------------------
# Carga de configuración JSON y estado en tiempo real
# ------------------------------------------------------------------------------
function Load-MountConfig {
    if (-not (Test-Path -LiteralPath $ConfigPath)) {
        throw "No se encontró el archivo de configuración: $ConfigPath"
    }

    try {
        $rawJson = Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8
        $json = $rawJson | ConvertFrom-Json
    } catch {
        throw "Error al leer '$ConfigPath'. Verifica la sintaxis JSON (comas, comillas, llaves): $($_.Exception.Message)"
    }

    if ($null -eq $json -or $null -eq $json.dispositivos) {
        throw "El archivo '$ConfigPath' debe contener el arreglo 'dispositivos'."
    }

    $montajesRel = if (Test-PendingValue $json.montajes_dir) { '../montajes' } else { [string]$json.montajes_dir }
    $montajesDir = Resolve-RelativePath -BaseDir $ScriptDir -TargetPath $montajesRel

    $sshfsBinDir = if (Test-PendingValue $json.sshfs_bin_dir) { 'C:\Program Files\SSHFS-Win\bin' } else { Expand-UserPath ([string]$json.sshfs_bin_dir) }
    $sshfsExe = Join-Path $sshfsBinDir 'sshfs.exe'

    # Antepone SSHFS-Win\bin al PATH para evitar colisión con System32\OpenSSH\ssh.exe
    if (Test-Path -LiteralPath $sshfsBinDir) {
        $pathParts = $env:PATH -split ';'
        if ($pathParts -notcontains $sshfsBinDir) {
            $env:PATH = "$sshfsBinDir;$env:PATH"
        }
    }

    $opciones = @()
    if ($null -ne $json.opciones_sshfs) {
        foreach ($opt in $json.opciones_sshfs) {
            if (-not [string]::IsNullOrWhiteSpace([string]$opt)) {
                $opciones += ([string]$opt).Trim()
            }
        }
    }
    if ($opciones.Count -eq 0) {
        $opciones = @('idmap=user', 'reconnect')
    }

    return [PSCustomObject]@{
        MontajesDir  = $montajesDir
        SshfsBinDir  = $sshfsBinDir
        SshfsExe     = $sshfsExe
        Opciones     = $opciones
        RawDevices   = @($json.dispositivos)
    }
}

function Get-ActiveSshfsProcesses {
    $procs = Get-CimInstance -ClassName Win32_Process -Filter "Name = 'sshfs.exe'" -ErrorAction SilentlyContinue
    if ($null -eq $procs) {
        return @()
    }
    return @($procs)
}

function Find-DeviceProcesses {
    param(
        [Parameter(Mandatory = $true)][string]$MountPathCygwin,
        [Parameter(Mandatory = $true)][string]$MountPathWin,
        [array]$AllProcesses
    )

    if ($null -eq $AllProcesses -or $AllProcesses.Count -eq 0) {
        return @()
    }

    $escapedCyg = [regex]::Escape($MountPathCygwin)
    $escapedWin = [regex]::Escape($MountPathWin)
    $pattern = "(^|[\s`"'])($escapedCyg|$escapedWin)([\s`"']|$)"

    $matched = @()
    foreach ($p in $AllProcesses) {
        if (-not [string]::IsNullOrEmpty($p.CommandLine) -and ($p.CommandLine -imatch $pattern)) {
            $matched += $p
        }
    }
    return $matched
}

function Get-DeviceStates {
    param([Parameter(Mandatory = $true)]$Config)

    $procs = Get-ActiveSshfsProcesses
    $states = @()
    $idx = 1

    foreach ($raw in $Config.RawDevices) {
        $id = if ($raw.PSObject.Properties['id']) { ([string]$raw.id).Trim() } else { '' }
        $nombre = if ($raw.PSObject.Properties['nombre']) { ([string]$raw.nombre).Trim() } else { '' }
        if ([string]::IsNullOrWhiteSpace($nombre)) {
            $nombre = if (-not [string]::IsNullOrWhiteSpace($id)) { $id } else { "Dispositivo $idx" }
        }

        $habilitado = $true
        if ($raw.PSObject.Properties['habilitado'] -and $null -ne $raw.habilitado) {
            $habilitado = [bool]$raw.habilitado
        }

        $hostAddr = if ($raw.PSObject.Properties['host']) { ([string]$raw.host).Trim() } else { '' }
        $usuario = if ($raw.PSObject.Properties['usuario']) { ([string]$raw.usuario).Trim() } else { '' }
        $puerto = 22
        if ($raw.PSObject.Properties['puerto'] -and $null -ne $raw.puerto -and [string]$raw.puerto -ne '') {
            $puerto = [int]$raw.puerto
        }
        $llaveRaw = if ($raw.PSObject.Properties['llave_ssh']) { ([string]$raw.llave_ssh).Trim() } else { '' }
        $rutaRemota = if ($raw.PSObject.Properties['ruta_remota']) { ([string]$raw.ruta_remota).Trim() } else { '' }
        $carpetaLocal = if ($raw.PSObject.Properties['carpeta_local']) { ([string]$raw.carpeta_local).Trim() } else { '' }

        $aliases = @()
        if ($raw.PSObject.Properties['alias'] -and $null -ne $raw.alias) {
            foreach ($a in $raw.alias) {
                if (-not [string]::IsNullOrWhiteSpace([string]$a)) {
                    $aliases += ([string]$a).Trim()
                }
            }
        }

        $mountWin = ''
        $mountCyg = ''
        if (-not (Test-PendingValue $carpetaLocal)) {
            $mountWin = Resolve-RelativePath -BaseDir $Config.MontajesDir -TargetPath $carpetaLocal
            $mountCyg = Convert-ToCygwinPath -WindowsPath $mountWin
        }

        $llaveWin = ''
        $llaveCyg = ''
        if (-not (Test-PendingValue $llaveRaw)) {
            $llaveWin = Expand-UserPath $llaveRaw
            $llaveCyg = Convert-ToCygwinPath -WindowsPath $llaveWin
        }

        # Validación de estado de configuración
        $configStatus = 'LISTO'
        $pendingReason = ''
        if (-not $habilitado) {
            $configStatus = 'PENDIENTE'
            $pendingReason = 'Deshabilitado en montajes.json'
        } else {
            $missing = @()
            if (Test-PendingValue $id) { $missing += 'id' }
            if (Test-PendingValue $hostAddr) { $missing += 'host' }
            if (Test-PendingValue $usuario) { $missing += 'usuario' }
            if (Test-PendingValue $rutaRemota) { $missing += 'ruta_remota' }
            if (Test-PendingValue $carpetaLocal) { $missing += 'carpeta_local' }

            if ($missing.Count -gt 0) {
                $configStatus = 'PENDIENTE'
                $pendingReason = "Falta configurar: $($missing -join ', ')"
            } elseif (-not [string]::IsNullOrEmpty($llaveWin) -and -not (Test-Path -LiteralPath $llaveWin)) {
                $configStatus = 'PENDIENTE'
                $pendingReason = "No existe llave SSH: $llaveRaw"
            }
        }

        $matchedProcs = @()
        $isMounted = $false
        if (-not [string]::IsNullOrEmpty($mountWin)) {
            $matchedProcs = @(Find-DeviceProcesses -MountPathCygwin $mountCyg -MountPathWin $mountWin -AllProcesses $procs)
            if ($matchedProcs.Count -gt 0 -and (Test-Path -LiteralPath $mountWin)) {
                $isMounted = $true
            }
        }

        $states += [PSCustomObject]@{
            Index           = $idx
            Id              = $id
            Nombre          = $nombre
            Habilitado      = $habilitado
            Host            = $hostAddr
            Usuario         = $usuario
            Puerto          = $puerto
            LlaveRaw        = $llaveRaw
            LlaveWin        = $llaveWin
            LlaveCyg        = $llaveCyg
            RutaRemota      = $rutaRemota
            CarpetaLocal    = $carpetaLocal
            MountPathWin    = $mountWin
            MountPathCygwin = $mountCyg
            Aliases         = $aliases
            ConfigStatus    = $configStatus
            PendingReason   = $pendingReason
            IsMounted       = $isMounted
            Processes       = $matchedProcs
        }
        $idx++
    }

    return $states
}

# ------------------------------------------------------------------------------
# Acciones de montaje y desmontaje
# ------------------------------------------------------------------------------
function Connect-Device {
    param(
        [Parameter(Mandatory = $true)]$Config,
        [Parameter(Mandatory = $true)]$Device,
        [switch]$SkipPendingWarning
    )

    if ($Device.ConfigStatus -ne 'LISTO') {
        if ($SkipPendingWarning) {
            Write-Host "  [OMITIDO] $($Device.Nombre): $($Device.PendingReason)" -ForegroundColor DarkGray
        } else {
            Write-Host "  [PENDIENTE] No se puede conectar '$($Device.Nombre)': $($Device.PendingReason)" -ForegroundColor Yellow
            Write-Host "              Edita 'montajes.json' para completar los datos y vuelve a intentar." -ForegroundColor DarkGray
        }
        return $false
    }

    if (-not (Test-Path -LiteralPath $Config.SshfsExe)) {
        Write-Host "  [ERROR] No se encontró sshfs.exe en: $($Config.SshfsExe)" -ForegroundColor Red
        Write-Host "          Verifica 'sshfs_bin_dir' en montajes.json o instala WinFsp + SSHFS-Win." -ForegroundColor DarkGray
        return $false
    }

    Write-Host "▶ Conectando $($Device.Nombre) ($($Device.Usuario)@$($Device.Host))..." -ForegroundColor Cyan

    # Asegurar carpeta padre montajes/
    if (-not (Test-Path -LiteralPath $Config.MontajesDir)) {
        New-Item -ItemType Directory -Path $Config.MontajesDir -Force | Out-Null
    }

    # Verificar si ya está montado
    $procs = Get-ActiveSshfsProcesses
    $existing = @(Find-DeviceProcesses -MountPathCygwin $Device.MountPathCygwin -MountPathWin $Device.MountPathWin -AllProcesses $procs)
    if ($existing.Count -gt 0 -and (Test-Path -LiteralPath $Device.MountPathWin)) {
        Write-Host "  [AVISO] Ya se encontraba montado en: $($Device.MountPathWin)" -ForegroundColor Yellow
        return $true
    }

    # Limpieza segura del punto de montaje previo (WinFsp exige que no exista)
    if (Test-Path -LiteralPath $Device.MountPathWin) {
        $item = Get-Item -LiteralPath $Device.MountPathWin -Force
        $isReparse = [bool]($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
        if ($isReparse) {
            try {
                [System.IO.Directory]::Delete($Device.MountPathWin, $false)
            } catch {
                Write-Host "  [ERROR] No se pudo limpiar el punto de montaje previo: $($Device.MountPathWin)" -ForegroundColor Red
                return $false
            }
        } elseif ($item.PSIsContainer) {
            $children = @(Get-ChildItem -LiteralPath $Device.MountPathWin -Force -ErrorAction SilentlyContinue)
            if ($children.Count -eq 0) {
                Remove-Item -LiteralPath $Device.MountPathWin -Force
            } else {
                Write-Host "  [ERROR] La carpeta '$($Device.MountPathWin)' existe y contiene archivos locales." -ForegroundColor Red
                Write-Host "          Por seguridad no se eliminará. Muévelos o vacíala antes de montar." -ForegroundColor DarkGray
                return $false
            }
        } else {
            Write-Host "  [ERROR] Existe un archivo en la ruta de montaje: $($Device.MountPathWin)" -ForegroundColor Red
            return $false
        }
    }

    # Si quedó un proceso sshfs.exe huérfano sin carpeta, limpiarlo antes de reintentar
    foreach ($p in $existing) {
        Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue
    }

    $remoteSource = "$($Device.Usuario)@$($Device.Host):$($Device.RutaRemota)"
    $argTokens = @($remoteSource, $Device.MountPathCygwin)

    foreach ($opt in $Config.Opciones) {
        $argTokens += '-o'
        $argTokens += $opt
    }
    if ($Device.Puerto -and $Device.Puerto -ne 22) {
        $argTokens += '-o'
        $argTokens += "port=$($Device.Puerto)"
    }
    if (-not [string]::IsNullOrEmpty($Device.LlaveCyg)) {
        $argTokens += '-o'
        $argTokens += "IdentityFile=$($Device.LlaveCyg)"
        $argTokens += '-o'
        $argTokens += 'IdentitiesOnly=yes'
    }

    $argLine = ($argTokens | ForEach-Object { Format-ProcessArg $_ }) -join ' '

    $guid = [guid]::NewGuid().ToString('N')
    $outLog = Join-Path $env:TEMP "sshfs_out_$guid.log"
    $errLog = Join-Path $env:TEMP "sshfs_err_$guid.log"

    try {
        $proc = Start-Process -FilePath $Config.SshfsExe `
            -ArgumentList $argLine `
            -WindowStyle Hidden `
            -RedirectStandardOutput $outLog `
            -RedirectStandardError $errLog `
            -PassThru

        # Esperar hasta 12s a que arranque el servicio y aparezca el punto de montaje
        $mounted = $false
        $deadline = (Get-Date).AddSeconds(12)
        while ((Get-Date) -lt $deadline) {
            Start-Sleep -Milliseconds 300
            $liveProcs = @(Find-DeviceProcesses -MountPathCygwin $Device.MountPathCygwin -MountPathWin $Device.MountPathWin -AllProcesses (Get-ActiveSshfsProcesses))
            if ($liveProcs.Count -gt 0 -and (Test-Path -LiteralPath $Device.MountPathWin)) {
                $mounted = $true
                break
            }
            if ($proc.HasExited -and $proc.ExitCode -ne 0) {
                break
            }
        }

        if ($mounted) {
            Write-Host "  [OK] Conectado: $remoteSource -> $($Device.MountPathWin)" -ForegroundColor Green
            return $true
        }

        $errText = Read-LogShared -Path $errLog
        $outText = Read-LogShared -Path $outLog
        Write-Host "  [ERROR] No se pudo montar $($Device.Nombre)." -ForegroundColor Red
        if (-not [string]::IsNullOrWhiteSpace($errText)) {
            $errText -split "`r?`n" | ForEach-Object { Write-Host "    $_" -ForegroundColor DarkRed }
        } elseif (-not [string]::IsNullOrWhiteSpace($outText)) {
            $outText -split "`r?`n" | ForEach-Object { Write-Host "    $_" -ForegroundColor DarkRed }
        } else {
            $keyHint = if ($Device.LlaveWin) { "-i `"$($Device.LlaveWin)`" " } else { '' }
            Write-Host "    Verifica conectividad SSH: ssh $keyHint$($Device.Usuario)@$($Device.Host)" -ForegroundColor DarkGray
        }
        return $false
    } finally {
        Remove-Item -LiteralPath $outLog -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $errLog -Force -ErrorAction SilentlyContinue
    }
}

function Disconnect-Device {
    param(
        [Parameter(Mandatory = $true)]$Device,
        [switch]$QuietIfDisconnected
    )

    $procs = Get-ActiveSshfsProcesses
    $matched = @()
    if (-not [string]::IsNullOrEmpty($Device.MountPathWin)) {
        $matched = @(Find-DeviceProcesses -MountPathCygwin $Device.MountPathCygwin -MountPathWin $Device.MountPathWin -AllProcesses $procs)
    }

    $hasReparse = $false
    if (-not [string]::IsNullOrEmpty($Device.MountPathWin) -and (Test-Path -LiteralPath $Device.MountPathWin)) {
        $item = Get-Item -LiteralPath $Device.MountPathWin -Force
        $hasReparse = [bool]($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
    }

    if ($matched.Count -eq 0 -and -not $hasReparse) {
        if (-not $QuietIfDisconnected) {
            Write-Host "  [INFO] $($Device.Nombre) no estaba conectado." -ForegroundColor Yellow
        }
        return $true
    }

    Write-Host "▶ Desconectando $($Device.Nombre)..." -ForegroundColor Cyan
    foreach ($p in $matched) {
        Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue
    }

    # Esperar hasta 3s a que WinFsp libere el punto de montaje
    $deadline = (Get-Date).AddSeconds(3)
    while ((Get-Date) -lt $deadline) {
        if (-not (Test-Path -LiteralPath $Device.MountPathWin)) {
            break
        }
        Start-Sleep -Milliseconds 200
    }

    # Si quedó un reparse point huérfano, retirarlo sin tocar archivos
    if (Test-Path -LiteralPath $Device.MountPathWin) {
        $itemAfter = Get-Item -LiteralPath $Device.MountPathWin -Force -ErrorAction SilentlyContinue
        if ($null -ne $itemAfter -and ($itemAfter.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
            try {
                [System.IO.Directory]::Delete($Device.MountPathWin, $false)
            } catch {
                # Ignorar si Windows aún está cerrando handles abiertos en Explorer/IDE
            }
        }
    }

    $remaining = @(Find-DeviceProcesses -MountPathCygwin $Device.MountPathCygwin -MountPathWin $Device.MountPathWin -AllProcesses (Get-ActiveSshfsProcesses))
    if ($remaining.Count -eq 0) {
        Write-Host "  [OK] Desmontado correctamente: $($Device.MountPathWin)" -ForegroundColor Green
        return $true
    }

    Write-Host "  [ERROR] No se pudo terminar el proceso sshfs (PID: $($remaining[0].ProcessId))." -ForegroundColor Red
    return $false
}

function Connect-AllDevices {
    param([Parameter(Mandatory = $true)]$Config, [Parameter(Mandatory = $true)]$States)

    Write-Host "`n--- Conectando dispositivos configurados ---" -ForegroundColor White
    foreach ($dev in $States) {
        Connect-Device -Config $Config -Device $dev -SkipPendingWarning | Out-Null
    }
}

function Disconnect-AllDevices {
    param([Parameter(Mandatory = $true)]$States)

    Write-Host "`n--- Desconectando dispositivos activos ---" -ForegroundColor White
    $anyActive = $false
    foreach ($dev in $States) {
        if ($dev.IsMounted -or $dev.Processes.Count -gt 0) {
            $anyActive = $true
            Disconnect-Device -Device $dev | Out-Null
        }
    }
    if (-not $anyActive) {
        Write-Host "  [INFO] No hay montajes SSHFS activos." -ForegroundColor Yellow
    }
}

# ------------------------------------------------------------------------------
# Interfaz de menú, estado, ayuda y alias PowerShell
# ------------------------------------------------------------------------------
function Show-StatusTable {
    param([Parameter(Mandatory = $true)]$States)

    Write-Host "`nEstado actual de dispositivos:" -ForegroundColor White
    if ($States.Count -eq 0) {
        Write-Host "  (No hay dispositivos definidos en montajes.json)" -ForegroundColor Yellow
        return
    }

    foreach ($dev in $States) {
        $numLabel = "  [$($dev.Index)]"
        $nameCol = $dev.Nombre.PadRight(28)

        if ($dev.ConfigStatus -ne 'LISTO') {
            Write-Host $numLabel -NoNewline -ForegroundColor DarkGray
            Write-Host " $nameCol " -NoNewline -ForegroundColor Gray
            Write-Host "[ PENDIENTE ]    " -NoNewline -ForegroundColor DarkYellow
            Write-Host $dev.PendingReason -ForegroundColor DarkGray
        } elseif ($dev.IsMounted) {
            Write-Host $numLabel -NoNewline -ForegroundColor Cyan
            Write-Host " $nameCol " -NoNewline -ForegroundColor White
            Write-Host "[ CONECTADO ]    " -NoNewline -ForegroundColor Green
            Write-Host "$($dev.Usuario)@$($dev.Host) -> $($dev.CarpetaLocal)" -ForegroundColor Gray
        } else {
            Write-Host $numLabel -NoNewline -ForegroundColor Cyan
            Write-Host " $nameCol " -NoNewline -ForegroundColor White
            Write-Host "[ DESCONECTADO ] " -NoNewline -ForegroundColor Red
            Write-Host "$($dev.Usuario)@$($dev.Host) -> $($dev.CarpetaLocal)" -ForegroundColor DarkGray
        }
    }
    Write-Host ""
}

function Install-PowerShellAlias {
    Write-Host "`n▶ Configurando alias 'gm' y 'gmontajes' en PowerShell..." -ForegroundColor Cyan
    $batPath = Join-Path $ScriptDir 'gestionar_montajes.bat'
    $profileDir = Split-Path -Parent $PROFILE

    if (-not (Test-Path -LiteralPath $profileDir)) {
        New-Item -ItemType Directory -Path $profileDir -Force | Out-Null
    }
    if (-not (Test-Path -LiteralPath $PROFILE)) {
        New-Item -ItemType File -Path $PROFILE -Force | Out-Null
    }

    $beginMark = '# >>> RSA-MONTAJES-ALIAS >>>'
    $endMark = '# <<< RSA-MONTAJES-ALIAS <<<'
    $block = @"
$beginMark
function gm { & "$batPath" @args }
function gmontajes { & "$batPath" @args }
$endMark
"@

    $current = Get-Content -LiteralPath $PROFILE -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
    if ($null -eq $current) { $current = '' }

    $pattern = "(?s)$([regex]::Escape($beginMark)).*?$([regex]::Escape($endMark))"
    if ($current -match $pattern) {
        $updated = [regex]::Replace($current, $pattern, $block)
    } else {
        $sep = if ($current.Length -gt 0 -and -not $current.EndsWith("`n")) { "`r`n`r`n" } else { "`r`n" }
        $updated = $current + $sep + $block + "`r`n"
    }

    [System.IO.File]::WriteAllText($PROFILE, $updated, (New-Object System.Text.UTF8Encoding($true)))
    Write-Host "  [OK] Alias guardados en: $PROFILE" -ForegroundColor Green
    Write-Host "       Para activarlos en tu sesión actual de PowerShell ejecuta: . `$PROFILE" -ForegroundColor Cyan
}

function Show-Help {
    Write-Host "Uso: gestionar_montajes.bat [COMANDO] [DISPOSITIVO]" -ForegroundColor White
    Write-Host ""
    Write-Host "Comandos:" -ForegroundColor Cyan
    Write-Host "  menu, -i                Abrir menú interactivo (por defecto)"
    Write-Host "  conectar, c, mount      Conectar un dispositivo o 'todos'"
    Write-Host "  desconectar, d, umount  Desconectar un dispositivo o 'todos'"
    Write-Host "  estado, s, status       Mostrar estado actual"
    Write-Host "  instalar-alias          Instalar alias 'gm' y 'gmontajes' en PowerShell"
    Write-Host "  ayuda, -h, --help       Mostrar esta ayuda"
    Write-Host ""
    Write-Host "Configuración editable: $ConfigPath" -ForegroundColor DarkGray
}

function Find-DeviceByTarget {
    param(
        [Parameter(Mandatory = $true)]$States,
        [Parameter(Mandatory = $true)][string]$Target
    )

    $t = $Target.Trim().ToLowerInvariant()
    foreach ($dev in $States) {
        if ($dev.Id.ToLowerInvariant() -eq $t) { return $dev }
        if ($dev.CarpetaLocal.ToLowerInvariant() -eq $t) { return $dev }
        if ([string]$dev.Index -eq $t) { return $dev }
        foreach ($al in $dev.Aliases) {
            if ($al.ToLowerInvariant() -eq $t) { return $dev }
        }
    }
    return $null
}

function Start-InteractiveMenu {
    while ($true) {
        Clear-Host
        Write-Host "================================================================" -ForegroundColor Cyan
        Write-Host "   GESTOR DE MONTAJES SSHFS - RED SÍSMICA DEL AUSTRO (RSA)" -ForegroundColor Cyan
        Write-Host "================================================================" -ForegroundColor Cyan

        try {
            $config = Load-MountConfig
            $states = @(Get-DeviceStates -Config $config)
            Show-StatusTable -States $states
        } catch {
            Write-Host "`n[ERROR DE CONFIGURACIÓN] $($_.Exception.Message)" -ForegroundColor Red
            Write-Host "Corrige 'montajes.json' y presiona [R] para recargar o [0] para salir.`n" -ForegroundColor Yellow
            $states = @()
            $config = $null
        }

        $maxIdx = $states.Count
        $rangeHint = if ($maxIdx -gt 0) { "1-$maxIdx" } else { '-' }
        Write-Host "Acciones:" -ForegroundColor White
        Write-Host "  [$rangeHint] Conectar / Desconectar dispositivo según su estado actual"
        Write-Host "  [A]   Conectar TODOS los configurados"
        Write-Host "  [D]   Desconectar TODOS los activos"
        Write-Host "  [R]   Recargar montajes.json y actualizar estado"
        Write-Host "  [I]   Instalar alias 'gm' en PowerShell"
        Write-Host "  [0]   Salir"
        Write-Host ""

        $opcion = (Read-Host "Selecciona una opción").Trim()
        if ([string]::IsNullOrWhiteSpace($opcion)) {
            continue
        }

        switch -Regex ($opcion) {
            '^0$' {
                Write-Host "`nHasta luego.`n" -ForegroundColor Gray
                return
            }
            '^[rR]$' {
                continue
            }
            '^[iI]$' {
                Install-PowerShellAlias
            }
            '^[aA]$' {
                if ($null -ne $config) { Connect-AllDevices -Config $config -States $states }
            }
            '^[dD]$' {
                if ($null -ne $config) { Disconnect-AllDevices -States $states }
            }
            '^\d+$' {
                $num = [int]$opcion
                $selected = $states | Where-Object { $_.Index -eq $num } | Select-Object -First 1
                if ($null -eq $selected) {
                    Write-Host "  [AVISO] Opción fuera de rango: $opcion" -ForegroundColor Yellow
                } elseif ($selected.IsMounted) {
                    Disconnect-Device -Device $selected | Out-Null
                } else {
                    Connect-Device -Config $config -Device $selected | Out-Null
                }
            }
            default {
                Write-Host "  [AVISO] Opción no válida: '$opcion'" -ForegroundColor Yellow
            }
        }

        Write-Host ""
        [void](Read-Host "Presiona ENTER para continuar")
    }
}

# ------------------------------------------------------------------------------
# Punto de entrada principal
# ------------------------------------------------------------------------------
switch ($Comando.ToLowerInvariant()) {
    { $_ -in @('menu', '-i', '--interactive') } {
        Start-InteractiveMenu
    }
    { $_ -in @('ayuda', '-h', '--help', 'help') } {
        Show-Help
    }
    { $_ -in @('instalar-alias', 'instalar-completado') } {
        Install-PowerShellAlias
    }
    { $_ -in @('estado', 's', 'status') } {
        $config = Load-MountConfig
        $states = @(Get-DeviceStates -Config $config)
        Show-StatusTable -States $states
    }
    { $_ -in @('conectar', 'c', 'mount') } {
        $config = Load-MountConfig
        $states = @(Get-DeviceStates -Config $config)
        if ($Dispositivo -imatch '^(todos|all)$') {
            Connect-AllDevices -Config $config -States $states
        } else {
            $dev = Find-DeviceByTarget -States $states -Target $Dispositivo
            if ($null -eq $dev) {
                Write-Host "[ERROR] Dispositivo desconocido: '$Dispositivo'" -ForegroundColor Red
                exit 1
            }
            if (-not (Connect-Device -Config $config -Device $dev)) {
                exit 1
            }
        }
    }
    { $_ -in @('desconectar', 'd', 'umount') } {
        $config = Load-MountConfig
        $states = @(Get-DeviceStates -Config $config)
        if ($Dispositivo -imatch '^(todos|all)$') {
            Disconnect-AllDevices -States $states
        } else {
            $dev = Find-DeviceByTarget -States $states -Target $Dispositivo
            if ($null -eq $dev) {
                Write-Host "[ERROR] Dispositivo desconocido: '$Dispositivo'" -ForegroundColor Red
                exit 1
            }
            if (-not (Disconnect-Device -Device $dev)) {
                exit 1
            }
        }
    }
    default {
        Write-Host "[ERROR] Comando no reconocido: '$Comando'`n" -ForegroundColor Red
        Show-Help
        exit 1
    }
}
