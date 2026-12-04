# Prompts Recurrentes para Agentes IA

Colección de prompts estándar para iniciar, operar y cerrar sesiones de trabajo en el workspace del Exocortex RSA.

---

## 1. Prompts de Inicio de Sesión

Úsalos al abrir una nueva conversación para acotar el alcance del agente y evitar modificaciones prematuras.

### Plantilla completa (copiar y adaptar)

```text
- Considera las reglas y skills definidos en .agents/rules y .agents/skills.
- Para esta sesión, nuestro directorio de trabajo exclusivo será [DIRECTORIO]. No modifiques ni busques archivos fuera de esta ruta a menos que te lo pida.
- Revisa los archivos del directorio [DIRECTORIO] para que entiendas el contexto actual del proyecto.
- Todavía no modifiques ni crees ningún archivo.
```

### Variantes adicionales de contexto inicial

- **Cuando quieras indicarle archivos específicos:**
  ```text
  Revisa los siguientes archivos para que entiendas el contexto actual del proyecto: [RUTA_1], [RUTA_2]
  ```
- **Cuando haya salida de pruebas externas guardadas en archivo temporal:**
  ```text
  Los resultados de pruebas externas serán presentados en el archivo logs.tmp.
  ```

---

## 2. Prompts de Flujo Durante la Sesión

Comandos de activación directa para las skills del toolkit cuando necesites una tarea puntual:

| Necesidad | Prompt |
|-----------|--------|
| Actualizar `.agents/`, `AGENTS.md` y `scripts/` según SO tras un `git pull` | `sincroniza el toolkit` *(o `actualiza el toolkit en windows` / `en linux`)* |
| Consultar historia o decisiones previas | `consulta histórica sobre [TEMA]` |
| Planificar un cambio complejo antes de editar | `planifica [OBJETIVO]` |
| Ejecutar un blueprint ya aprobado | `ejecuta el blueprint [NOMBRE]` |
| Diagnosticar un fallo o anomalía | `genera un diagnóstico técnico de [PROBLEMA]` |
| Preparar versión SemVer y despliegue | `prepara el release` |

---

## 3. Prompts de Cierre de Sesión

Secuencia recomendada al finalizar cambios técnicos para mantener trazabilidad en el Exocortex RSA.

### Lista completa (copiar paso a paso o en bloque)

```text
1. Genera o actualiza el contexto técnico de los archivos que fueron modificados o creados durante la sesión, según la skill generar_contexto.
2. Extrae o actualiza el ADR de las decisiones tomadas durante la sesión, según la skill extraer_adr.
3. Genera la transición técnica de esta sesión según la skill crear_transicion_tecnica.
4. Ejecuta el volcado de bitácora de esta sesión según la skill volcado_bitacora.
5. Genera el texto de los commits para los repositorios modificados en las últimas instrucciones (incluyendo las modificaciones de la documentación).
```

*(Nota: omite los pasos 1, 2 o 3 si en la sesión no hubo cambios de código, decisiones arquitectónicas o trabajo pendiente de continuar).*
