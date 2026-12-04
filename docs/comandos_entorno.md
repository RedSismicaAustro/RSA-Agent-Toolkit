# Comandos de Entorno y Estructura Operativa

Referencia rápida de comandos para clonar repositorios del Exocortex RSA, montar equipos remotos, transferir archivos, actualizar ramas y operar Docker en desarrollo local.

---

## 1. Clonación de Repositorios (Alias SSH por Cuenta)

Al clonar nuevos repositorios, especifica el alias SSH correspondiente a la cuenta configurada en `~/.ssh/config`.

> **Nota:** Verifica los nombres de `Host` definidos en tu `~/.ssh/config` en cada máquina (por ejemplo, en Windows 11 pueden llamarse `github.com-personal`, `github.com-institucional` y `github.com-rsa`, o `github.com-rodrigo` / `github.com-rsa_milton` en otros entornos).

```bash
# Cuenta Personal
cd ~/git/rodrigo
git clone git@github.com-rodrigo:usuario-github/nombre-repo.git

# Cuenta Institucional
cd ~/git/rsa-milton
git clone git@github.com-rsa_milton:usuario-institucional/nombre-repo.git

# Cuenta Oficina (RSA)
cd ~/git/rsa
git clone git@github.com-rsa:Red-Sismica-del-Austro/nombre-repo.git
```

---

## 2. Montajes Remotos (SSHFS)

### Con los gestores del workspace (`scripts/`)

- **Windows 11 (SSHFS-Win):** ejecuta `scripts/gestionar_montajes.bat` (o el alias `gm` en PowerShell) con configuración editable en `scripts/montajes.json`.
- **WSL / Linux:** ejecuta `scripts/gestionar_montaje.sh` (o `gm`).

### Comandos manuales directos (WSL / Linux)

```bash
# Montaje acelerógrafo DEV00
sshfs acelerografo-dev00:/home/rsa/git/RSA-Acelerografo acelerografo-DEV00/ -o reconnect
# Desmontaje forzado
fusermount -uz acelerografo-DEV00/

# Montaje Ubuntu Server
sshfs ubuntu-server:/home/rsa/git/ server-ubuntu/ -o reconnect
# Desmontaje forzado
fusermount -uz server-ubuntu/
```

---

## 3. Transferencia de Archivos (`rsync`)

```bash
# Push (local -> equipo externo por IP)
rsync -avzP /home/rsa/git/tmp-files/prueba_rsync.txt rsa@10.22.147.52:/home/rsa/projects/acelerografo/tmp-files/

# Pull (equipo externo por IP -> local)
rsync -avzP rsa@10.22.147.52:/path_to_remote_file /home/rsa/git/tmp-files/

# Push acelerografo-dev00 (usando alias SSH)
rsync -avzP /path_to_local_file acelerografo-dev00:/path_to_remote_file

# Pull acelerografo-dev00 (usando alias SSH)
rsync -avzP acelerografo-dev00:/path_to_remote_file /path_to_local_file
```

---

## 4. Flujo Git: Actualización de `main`

### Desarrollo (promoción selectiva desde `develop`)

```bash
git checkout main
git checkout develop -- configuration/ main-libraries/ menu.sh models/ README.md requirements.txt scripts/
git commit -m "release: actualización de componentes de operación"
git push origin main
```

### Producción (sincronización exacta contra `origin/main`)

```bash
# 1. Actualizar referencias remotas y limpiar ramas remotas eliminadas
git fetch origin --prune

# 2. Cambiar a main y forzar copia idéntica a GitHub
git checkout main
git reset --hard origin/main

# 3. Eliminar TODAS las ramas locales huérfanas (conservando solo main)
git branch | grep -v "main" | xargs git branch -D 2>/dev/null || true
```

---

## 5. Docker Local (`WSL 2 / Docker Desktop`)

Instrucciones para iniciar, verificar y cerrar el stack unificado (`RSA-Monitor-Sismico`) en desarrollo local.

### 5.1 Iniciar la jornada (arranque)

1. Abrir **Docker Desktop** en Windows y verificar que el motor esté activo (*Engine running*).
2. En la terminal de **WSL 2**:
   ```bash
   cd ~/git/rsa-proyectos/RSA-Monitor-Sismico/services/docker-unified

   # Crear la red externa si no existe
   docker network create rsa_network 2>/dev/null || true

   # Iniciar servicios base (sin correlador en local)
   docker compose up -d
   ```

### 5.2 Verificación de servicios

```bash
docker compose ps
```

- **Grafana:** `http://localhost:3000`
- **Event Analyzer:** `http://localhost:8501`
- **InfluxDB:** `http://localhost:8086`

### 5.3 Finalizar la jornada (apagado y liberación de recursos)

Para liberar memoria RAM en WSL (`vmmem`) y evitar que los contenedores arranquen solos al reiniciar Windows:

```bash
cd ~/git/rsa-proyectos/RSA-Monitor-Sismico/services/docker-unified

# Detener los contenedores (los datos persisten en ~/data_dev)
docker compose down
```

Luego cerrar **Docker Desktop** en Windows (*clic derecho en el icono de la ballena junto al reloj → **Quit Docker Desktop***).
