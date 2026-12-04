---
name: sincronizar_toolkit
description: "Sincroniza .agents/, AGENTS.md y scripts/ (segun SO) desde RSA-Agent-Toolkit hacia la raiz git/ del workspace."
---
# Skill: Sincronizar Toolkit al Workspace Raíz

**Descripción de Activación:** Ejecuta este flujo cuando el usuario indique:
- **"sincroniza el toolkit"** / **"actualiza el toolkit"** (detección automática del sistema operativo)
- **"sincroniza el toolkit en windows"** / **"actualiza el toolkit en windows"** (forzar Windows)
- **"sincroniza el toolkit en linux"** / **"actualiza el toolkit en linux"** / **"... en wsl"** (forzar Linux/WSL)
- **"actualiza las reglas del agente"** o **"actualiza el AGENTS.md"**

**Objetivo:** Mantener actualizados los archivos `.agents/`, `AGENTS.md` y los scripts operativos correspondientes al sistema operativo en `git/` sin necesidad de symlinks, copiando desde `rsa/RSA-Agent-Toolkit/` como fuente canónica.

**Compatibilidad:** Funciona en Windows 11 y Linux/WSL usando rutas relativas y operaciones de archivos o comandos propios del entorno.

---

## Variables del Skill

- **Fuente:** `rsa/RSA-Agent-Toolkit/`
- **Destino raíz:** `git/` (el workspace raíz del IDE)

---

## Pasos de Ejecución

### 1. Verificación de Fuente
- Confirma que `rsa/RSA-Agent-Toolkit/.agents/` existe y tiene contenido.
- Confirma que `rsa/RSA-Agent-Toolkit/AGENTS.md` existe.
- Confirma que `rsa/RSA-Agent-Toolkit/scripts/` existe.
- Si alguno de los esenciales (`.agents/` o `AGENTS.md`) no existe, detente y avisa al usuario.

### 2. Determinación del Sistema Operativo (`Windows` vs `Linux`)
1. **Si el usuario indicó explícitamente el SO** en su mensaje (ej. `"en windows"`, `"en linux"`, `"en wsl"`), respeta esa indicación (`wsl` → `Linux`).
2. **Si no lo indicó**, detéctalo automáticamente por el entorno de ejecución actual:
   - Sistema operativo reportado en el contexto (`windows` → `Windows`; `linux` → `Linux`).
   - En caso de duda, verifica si la shell/workspace usa rutas Windows (`C:\...`, PowerShell) o POSIX (`/home/...`, bash/WSL).
3. Si aun así no es posible determinarlo con certeza, pregunta brevemente al usuario antes de copiar `scripts/`.

### 3. Copia de Reglas
- Lee cada archivo en `rsa/RSA-Agent-Toolkit/.agents/rules/`.
- Sobrescribe el archivo correspondiente en `git/.agents/rules/` (por ejemplo: `commits.md`, `restriccion_sshfs.md`, `idioma.md`).

### 4. Copia de Skills
- Copia recursivamente todos los subdirectorios de skill presentes en `rsa/RSA-Agent-Toolkit/.agents/skills/` hacia `git/.agents/skills/`.
- Cada paquete de skill contiene su archivo `SKILL.md` (con frontmatter YAML) y cualquier recurso adicional (`scripts/`, `templates/`, etc.).

### 5. Copia de `AGENTS.md`
- Lee `rsa/RSA-Agent-Toolkit/AGENTS.md`.
- Sobrescribe `git/AGENTS.md` con ese contenido.

### 6. Copia de `scripts/` según el Sistema Operativo
Asegura que exista `git/scripts/` y copia el contenido **directamente** dentro de `git/scripts/` (sin crear subcarpetas `Windows/` o `Linux/` en destino, para que las rutas relativas `../montajes` funcionen):

- **Si el SO es `Windows`:**
  - Fuente: `rsa/RSA-Agent-Toolkit/scripts/Windows/`
  - Sobrescribe ejecutables y scripts de lógica: `gestionar_montajes.bat`, `gestionar_montajes.ps1` (y cualquier otro `.bat`/`.ps1` nuevo en esa carpeta).
  - **Protección de configuración local (`montajes.json`):**
    - Si `git/scripts/montajes.json` **no existe**, cópialo desde `rsa/RSA-Agent-Toolkit/scripts/Windows/montajes.json`.
    - Si `git/scripts/montajes.json` **ya existe**, **no lo sobrescribas automáticamente** si tiene cambios respecto al del toolkit; informa al usuario si difiere y pregúntale si desea conservar su configuración local o reemplazarla.

- **Si el SO es `Linux` (incluyendo WSL):**
  - Fuente: `rsa/RSA-Agent-Toolkit/scripts/Linux/`
  - Copia todos los archivos hacia `git/scripts/` (por ejemplo: `gestionar_montaje.sh`, `autocompletar_montajes.bash`).
  - Otorga permisos de ejecución a los `.sh` en `git/scripts/` (`chmod +x git/scripts/*.sh`).

### 7. Confirmación Final
Imprime en el chat:
- Sistema operativo aplicado (`Windows` o `Linux/WSL`, indicando si fue detección automática o explícita).
- Lista de archivos actualizados en `git/.agents/rules/`.
- Lista de skills actualizadas en `git/.agents/skills/`.
- Confirmación de actualización de `git/AGENTS.md`.
- Lista de archivos copiados en `git/scripts/` (y estado de `montajes.json` en Windows).
- Mensaje: "El toolkit está sincronizado. Los cambios de reglas y skills tendrán efecto en la próxima conversación."
