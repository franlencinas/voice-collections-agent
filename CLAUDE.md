# CLAUDE.md — Agente de voz de cobranzas (prototipo)

## Objetivo
Prototipo para postularme como Forward Deployed Engineer en Vozy. Tiene que mostrar el ciclo de un FDE:
configurar un agente de voz para un cliente, integrarlo con sus sistemas, escalar a humano con contexto y medir resultados.
**Prioridad: terminarlo YA.** Simple, funcional y presentable. Nada de sobre-ingeniería.

## Reglas para trabajar (ahorrar tokens)
- Respuestas cortas, en español. No expliques lo obvio ni repitas código ya escrito.
- **Sin tests, sin pytest, sin CI.** La verificación es manual: correrlo y probarlo.
- No leas `.venv/`, `node_modules/`, `.next/` ni lockfiles.
- **Pipecat cambia rápido: no adivines la API.** Antes de escribir código de Pipecat, mirá el código fuente o los ejemplos de la versión instalada (`.venv/lib/python*/site-packages/pipecat/`) y copiá el patrón.
- Cambios chicos y enfocados. Un commit por fase terminada.
- Dependencias mínimas. Preguntame antes de agregar algo fuera de lo listado acá.
- Si algo falla dos veces seguidas, pará y contame en 2 líneas qué pasa.

## Caso de uso
Cliente ficticio: **Crédito Andino**, financiera de LatAm. El agente se llama **Valeria** y hace llamadas de cobranza (outbound).

Flujo:
1. Saluda y pregunta si habla con el titular (nombre del deudor).
2. **Verifica la identidad** con los últimos 4 dígitos del documento y la fecha de nacimiento. **No revela nada de la deuda antes de verificar.** Si atiende otra persona, pide que el titular se comunique y cierra (outcome `wrong_person`).
3. Informa la deuda: monto, producto y días de atraso.
4. Negocia, en este orden: pago total en hasta 10 días → plan de 2 a 6 cuotas → descuento (solo si el atraso es de más de 90 días, máximo 15%). Las reglas vienen del YAML y **las valida la tool, no el LLM**.
5. Registra la promesa de pago o el plan.
6. Escala a humano si el cliente está alterado, lo pide, dice que la deuda no es suya, plantea un caso fuera de alcance, o después de 2 intentos fallidos.
7. Si el cliente pide que no lo llamen más, registra el opt-out y cierra con respeto.
8. Al final pide una nota del 1 al 5 (CSAT) y cierra la llamada.

Tono: respetuoso y empático, frases cortas (es voz), sin markdown, nunca amenazas.

## Stack (todo gratis)
- **Bot**: Python 3.11+, `uv`, `pipecat-ai` con extras `[google,groq,deepgram,webrtc]`.
- **Transporte**: SmallWebRTC de Pipecat (se habla desde el navegador, sin Daily ni Twilio).
- **STT y TTS**: Deepgram (una sola key). STT con `language=es`. TTS con una voz Aura-2 en español: elegirla de la documentación de Deepgram.
- **LLM**: Gemini (principal) y Groq (respaldo). Usar un modelo Flash actual de Gemini y un modelo de Groq con tool calling. Los nombres de modelo van en `.env`.
- **CRM simulado**: FastAPI + `httpx`. El bot lo usa como si fuera una API externa.
- **Base de datos**: Postgres en Neon, con `psycopg` v3. Una sola `DATABASE_URL`.
- **Dashboard**: Next.js (App Router, TypeScript) desplegado en Vercel. Lee Neon con `@neondatabase/serverless`. Gráficos con `recharts`. Sin auth.

## Estructura
```
/bot
  bot.py              # pipeline de Pipecat (STT → LLM+tools → TTS) + runner WebRTC
  llm_factory.py      # elige proveedor de LLM con failover
  tools.py            # definición de tools (ToolsSchema de Pipecat) + handlers
  call_logger.py      # guarda la llamada en la base al terminar
  config.py           # carga el YAML del cliente + .env
/clients/credito_andino.yaml   # prompt, reglas de negocio, voz, proveedores de LLM
/crm_mock
  main.py             # FastAPI: endpoints del CRM y del ticketing
/db
  schema.sql
  seed.sql            # 5 deudores ficticios con casos variados
/dashboard            # Next.js
README.md
.env.example
```

## Config por cliente (`clients/credito_andino.yaml`)
Este es el punto clave del repo: **desplegar un agente nuevo es escribir un YAML, no tocar código.**
Contiene:
- `agent_name`, `company`, `language`, `tts_voice`
- `llm_providers: [gemini, groq]`, en orden de preferencia
- `system_prompt`, con placeholders `{agent_name}`, `{company}` y `{debtor_name}`
- `business_rules`: `max_days_full_payment: 10`, `installments: {min: 2, max: 6}`, `discount: {min_days_overdue: 90, max_pct: 15}`, `max_failed_attempts: 2`
- `escalation_triggers`: lista en texto, se inyecta en el prompt

## Base de datos (`db/schema.sql`)
- `debtors`: id, full_name, doc_last4, birth_date, phone, opt_out (bool)
- `debts`: id, debtor_id, product, amount, days_overdue
- `payment_promises`: id, debtor_id, debt_id, type (`full` | `plan`), amount, installments, discount_pct, due_date, created_at
- `tickets`: id, debtor_id, call_id, reason, summary, status, created_at
- `calls`: id, debtor_id, started_at, ended_at, duration_s, outcome, escalated (bool), escalation_reason, csat (int, nullable), llm_provider, transcript (jsonb), summary, is_demo_seed (bool)

`outcome` puede ser: `promise_registered`, `plan_registered`, `escalated`, `wrong_person`, `opt_out`, `no_agreement`, `abandoned`.

## CRM simulado (`crm_mock/main.py`)
- `POST /identity/verify` {debtor_id, doc_last4, birth_date} → {verified, debts[]}
- `POST /promises`: valida contra `business_rules` y devuelve 422 con un motivo legible si no cumple
- `POST /tickets` {debtor_id, call_id, reason, summary}
- `POST /debtors/{id}/opt-out`

## Tools del agente (`bot/tools.py`)
`verify_identity`, `register_payment_promise`, `escalate_to_human`, `register_opt_out`, `end_call(outcome, csat?)`.
- Definirlas con el `ToolsSchema` / `FunctionSchema` de Pipecat para que anden igual con Gemini y con Groq.
- Cada handler llama al CRM simulado y le devuelve al LLM un resultado corto. Si es un error, el motivo va en texto para que el agente se lo explique al cliente.
- `escalate_to_human` genera un resumen estructurado (quién llamó, qué pidió, qué se intentó, estado emocional) y lo guarda en el ticket. Es el "handoff sin reinicio".
- `end_call` guarda el outcome y el CSAT, y termina el pipeline.

## Failover de LLM (`bot/llm_factory.py`)
- Al iniciar cada llamada usa el primer proveedor de `llm_providers` que tenga key y no esté en cooldown.
- Si durante una llamada aparece un error 429 o de cuota, se marca ese proveedor en cooldown por 1 hora (en un archivo local `.provider_state.json`) y se loguea. La próxima llamada usa el siguiente.
- No cambiar de proveedor en plena llamada.
- El proveedor usado se guarda en `calls.llm_provider`.

## Deudor de la demo
El deudor al que se "llama" se elige con `DEMO_DEBTOR_ID` en `.env`. Los 5 del seed cubren estos casos: deuda chica y reciente, deuda con más de 90 días (aplica descuento), deudor que ya pidió opt-out, deuda alta, y caso para probar wrong_person.

## Dashboard (`/dashboard`)
Una sola página, simple y prolija:
- KPIs: total de llamadas, **contención** (% no escalado), **tasa de éxito** (% con promesa o plan sobre las llamadas verificadas), **CSAT promedio**, duración promedio.
- Gráficos: outcomes (barras), motivos de escalamiento (barras), llamadas por día (línea).
- Tablas: últimas llamadas (expandibles para ver resumen y transcript) y tickets abiertos con su resumen.
- Un toggle para incluir o excluir datos de demo (`is_demo_seed`), con un label visible que diga "datos de demo".
- `db/seed_calls.sql`: unas 60 llamadas de demo marcadas `is_demo_seed=true`, para que el dashboard no quede vacío.

## Fases (en orden, un commit por fase)
1. **Setup**: proyecto con `uv`, `.env.example`, `schema.sql` y `seed.sql` aplicados en Neon. ✅ cuando las tablas existen y tienen datos.
2. **Bot de voz básico**: pipeline Deepgram → Gemini → Deepgram con SmallWebRTC y el prompt del YAML, sin tools. ✅ cuando hablo desde el navegador en español y Valeria responde con baja latencia.
3. **CRM y tools**: `crm_mock` y las 5 tools. ✅ cuando una llamada completa registra una promesa en la base, y un caso alterado crea un ticket con resumen.
4. **Logging y failover**: `call_logger` y `llm_factory`. ✅ cuando cada llamada queda en `calls`, y si fuerzo una key inválida de Gemini la llamada siguiente usa Groq.
5. **Dashboard**: Next.js en Vercel leyendo Neon. ✅ cuando está online y muestra las métricas.
6. **README**: en español, con un resumen corto en inglés al principio. Incluye: qué es, diagrama de arquitectura en mermaid, cómo correrlo en 5 comandos, "cómo desplegar un cliente nuevo" (copiar el YAML), reglas de cobranza responsable, métricas y qué significan, failover, link al dashboard y un placeholder para el video demo. ✅ cuando un reclutador lo entiende en 2 minutos.

## Comandos
- CRM: `uv run uvicorn crm_mock.main:app --port 8000`
- Bot: `uv run bot/bot.py` → abrir la URL del cliente WebRTC que imprime el runner
- Dashboard: `cd dashboard && npm run dev`
