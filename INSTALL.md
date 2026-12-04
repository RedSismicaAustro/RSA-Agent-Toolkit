# Instalación del RSA-Agent-Toolkit

Esta guía explica cómo integrar el toolkit en tu workspace para que el agente IA tenga las reglas y skills disponibles.

---

## Requisitos Previos

- Workspace raíz del IDE: `git/` (directorio padre de todos los repos)
- Repos clonados bajo `git/`:
  - `git/rsa/RSA-Agent-Toolkit/` (este repo)
  - `git/rsa/RSA-Metodologias/`
  - `git/rsa/RSA-PPP-Toolkit/`
  - `git/institucional/RSA-Bitacora-LLM-{TuNombre}/`
  - `git/rsa-proyectos/` (carpeta para sistemas y proyectos institucionales)
  - `git/rsa-ppp/` (carpeta para repositorios de pasantías)

---

## Instalación Inicial

Copia manualmente a `git/` raíz (solo la primera vez):

**Windows 11 (PowerShell):**
```powershell
# Desde git/
Copy-Item -Recurse -Force rsa\RSA-Agent-Toolkit\.agents .agents
Copy-Item -Force rsa\RSA-Agent-Toolkit\AGENTS.md AGENTS.md
```

**Linux / WSL (Bash):**
```bash
# Desde git/
cp -r rsa/RSA-Agent-Toolkit/.agents .agents
cp rsa/RSA-Agent-Toolkit/AGENTS.md AGENTS.md
```

---

## Actualización (con el agente)

Después de hacer `git pull` en `RSA-Agent-Toolkit`, simplemente di al agente:

> **"sincroniza el toolkit"** *(o explícitamente: **"actualiza el toolkit en windows"** / **"actualiza el toolkit en linux"**)*

El agente copiará automáticamente las reglas, skills, `AGENTS.md` y los scripts de `scripts/` correspondientes al sistema operativo (`Windows` o `Linux/WSL`). En Windows respeta tu `git/scripts/montajes.json` existente para no sobrescribir configuraciones locales.

---

## Estructura Resultante en `git/`

```text
git/
├── .agents/
│   ├── rules/
│   │   ├── commits.md
│   │   ├── restriccion_sshfs.md
│   │   └── idioma.md
│   └── skills/
│       ├── volcado_bitacora/SKILL.md
│       ├── consulta_historica/SKILL.md
│       ├── generar_contexto/SKILL.md
│       ├── extraer_adr/SKILL.md
│       ├── sincronizar_toolkit/SKILL.md
│       ├── crear_transicion_tecnica/SKILL.md
│       ├── planning_guide/SKILL.md
│       ├── execution_guide/SKILL.md
│       ├── diagnostico_tecnico/SKILL.md
│       └── despliegue_release/SKILL.md
├── scripts/                      # Copiado desde RSA-Agent-Toolkit/scripts/{Windows|Linux}
└── AGENTS.md
```

---

## Guías y Prompts Sincronizados

Los prompts recurrentes y comandos operativos del entorno ya viven versionados dentro de este repositorio para evitar copias manuales entre PCs:

- **Prompts recurrentes:** `rsa/RSA-Agent-Toolkit/docs/prompts_recurrentes.md`
- **Comandos de entorno (Git, SSHFS, rsync, Docker):** `rsa/RSA-Agent-Toolkit/docs/comandos_entorno.md`

**Inicio rápido de sesión:**
```text
Para esta sesión, nuestro directorio de trabajo exclusivo será [DIRECTORIO].
No modifiques ni busques archivos fuera de esta ruta a menos que te lo pida.
```

**Sincronizar toolkit tras un `git pull`:**
```text
sincroniza el toolkit
```
