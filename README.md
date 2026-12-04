# RSA-Agent-Toolkit

Paquete mínimo y reutilizable de configuración para agentes IA en proyectos de la **Red Sísmica del Austro (RSA)**.

**Parte del exocortex RSA** — [Ver arquitectura completa](https://github.com/RedSismicaAustro/RSA-Metodologias)

---

## 📦 Contenido

```text
RSA-Agent-Toolkit/
├── .agents/
│   ├── rules/
│   │   ├── commits.md           # Regla: formato de commits (minúsculas)
│   │   ├── restriccion_sshfs.md # Regla: no ejecutar en montajes SSHFS
│   │   └── idioma.md            # Regla: idioma español
│   └── skills/
│       ├── volcado_bitacora/SKILL.md    # Guardar sesión en bitácora personal
│       ├── consulta_historica/SKILL.md  # Consultar conocimiento pasado
│       ├── generar_contexto/SKILL.md    # Generar documentación de contexto técnico
│       ├── extraer_adr/SKILL.md         # Extraer Architecture Decision Records
│       ├── sincronizar_toolkit/SKILL.md # Sincronizar .agents/ y AGENTS.md a git/
│       ├── crear_transicion_tecnica/SKILL.md # Generar transición en docs/progress/
│       ├── planning_guide/SKILL.md      # Blueprint de planificación en docs/blueprints/
│       ├── execution_guide/SKILL.md     # Ejecución determinista de blueprints
│       ├── diagnostico_tecnico/SKILL.md # Diagnóstico de fallas en docs/analysis/
│       ├── despliegue_release/SKILL.md  # Asistente interactivo de release y despliegue
│       └── desplegar_repositorio_proyecto/SKILL.md # Inicializar repositorios en RSA-Proyectos
├── docs/
│   ├── prompts_recurrentes.md   # Prompts estándar de inicio, flujo y cierre de sesión
│   ├── comandos_entorno.md      # Comandos de clonación, SSHFS, rsync, Git y Docker
│   └── progress/                # Documentos de transición técnica del toolkit
├── plantillas/
│   ├── AGENTS.md                # Plantilla genérica para proyectos RSA
│   ├── AGENTS_WSL.md            # Variante para WSL
│   ├── contexto_script.md       # Plantilla para contextos técnicos
│   ├── sesion.md                # Plantilla para bitácoras de sesión
│   └── adr.md                   # Plantilla para ADRs
├── scripts/
│   ├── Linux/                   # Scripts SSHFS y autocompletado para Linux/WSL
│   └── Windows/                 # Gestor SSHFS (.bat, .ps1, montajes.json) para W11
├── AGENTS.md                    # Guía del agente (se copia a git/ raíz)
├── INSTALL.md                   # Instrucciones de instalación
└── README.md                    # Este archivo
```

---

## 🚀 Instalación

### Opción A: Clonar y sincronizar con el agente (recomendado)

1. Clona este repo dentro de tu workspace bajo `git/rsa/`:
   ```bash
   cd ~/git/rsa
   git clone git@github.com-rsa:RedSismicaAustro/RSA-Agent-Toolkit.git
   ```

2. En tu próxima sesión con el agente IA, di:
   > *"sincroniza el toolkit"*

   El agente copiará automáticamente `.agents/`, `AGENTS.md` y los `scripts/` del sistema operativo correspondiente a `git/`.

### Opción B: Copia manual (inicial)

```bash
# Desde git/
cp -r rsa/RSA-Agent-Toolkit/.agents/ .agents/
cp rsa/RSA-Agent-Toolkit/AGENTS.md AGENTS.md
```

---

## 🔄 Actualización

Cuando hagas cambios al toolkit:

```bash
cd rsa/RSA-Agent-Toolkit
git add .
git commit -m "feat: descripción del cambio"
git push
```

Luego, en el IDE con el agente activo, di: **"sincroniza el toolkit"**.

---

## 🏗️ Arquitectura del Exocortex RSA

```
git/                              ← Workspace raíz del IDE
├── .agents/                      ← Copiado desde RSA-Agent-Toolkit/
├── scripts/                      ← Copiado desde RSA-Agent-Toolkit/scripts/{OS}
├── AGENTS.md                     ← Copiado desde RSA-Agent-Toolkit/
├── rsa/
│   ├── RSA-Agent-Toolkit/        ← Este repo (fuente canónica)
│   ├── RSA-Metodologias/         ← Índice federado, ADRs, guías
│   ├── RSA-PPP-Toolkit/          ← Gobernanza y memoria técnica de pasantías
│   └── RSA-Otros-Proyectos/
├── institucional/
│   └── RSA-Bitacora-LLM-{Nombre}/  ← Bitácoras personales
├── rsa-proyectos/                ← Repositorios de sistemas institucionales (RSA-Proyectos)
└── rsa-ppp/                      ← Repositorios individuales de pasantías (RSA-PPP)
```

---

## 📋 Repositorios del Exocortex

| Repo | Cuenta / Org | Descripción |
|------|--------------|-------------|
| `RSA-Agent-Toolkit` | Red-Sismica-del-Austro | Este repo — skills y reglas transversales |
| `RSA-Metodologias` | Red-Sismica-del-Austro | Índice federado, ADRs, guías institucionales |
| `RSA-PPP-Toolkit` | Red-Sismica-del-Austro | Gobernanza PPP, plantillas maestras y catálogo histórico |
| `RSA-Bitacora-LLM-Milton` | Institucional | Bitácora personal de sesiones de Milton |
| `RSA-*` | RSA-Proyectos | Repositorios de sistemas institucionales y plataformas |
| `ppp-*` | RSA-PPP | Repositorios individuales de prácticas preprofesionales |
