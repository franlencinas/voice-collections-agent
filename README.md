# Agente de voz de cobranzas

> **EN:** Prototype of an outbound debt-collection voice agent in Spanish, built with Pipecat. Each client is configured with a YAML file. Voice conversation is implemented; CRM tools, logging/failover and a dashboard are on the roadmap.

## Qué es

**Valeria** es una agente de voz que hace llamadas de cobranza para **Crédito Andino**, una financiera ficticia de LatAm (todos los datos son inventados). El prototipo recorre el trabajo de un Forward Deployed Engineer: configurar un agente para un cliente, integrarlo con sus sistemas, escalar a una persona con contexto y medir resultados.

**Estado:** hoy está la conversación de voz desde el navegador (Fases 1 y 2). Todavía no consulta un CRM ni registra nada de la llamada; las reglas de verificación y negociación solo están descritas en el prompt.

## Demo

Video: _próximamente_.

## Cómo correrlo

Necesitas Python 3.11+, [`uv`](https://docs.astral.sh/uv/), una base Postgres en [Neon](https://neon.tech) y keys de Deepgram y Gemini.

```bash
uv sync
cp .env.example .env                               # completar DATABASE_URL, DEEPGRAM_API_KEY y GOOGLE_API_KEY
uv run db/apply.py db/schema.sql db/seed.sql       # usar una base vacía
uv run bot/bot.py                                  # abrir http://localhost:7860 y tocar Connect
```

## Arquitectura

Las líneas continuas ya funcionan en el código; las punteadas son parte del roadmap.

```mermaid
flowchart LR
    U[Navegador] <-->|SmallWebRTC| T[Transporte Pipecat]
    T --> STT[Deepgram STT] --> LLM[Gemini] --> TTS[Deepgram TTS] --> T
    YAML[YAML del cliente] --> LLM
    DB[(Postgres en Neon)] -->|nombre del deudor| LLM
    LLM -.->|tools| CRM[CRM simulado - FastAPI]
    CRM -.-> DB
    LLM -.->|failover| GROQ[Groq]
    DB -.-> DASH[Dashboard Next.js]
```

## Decisiones de diseño

- **Un cliente es un YAML.** Prompt, voz, reglas de negocio y criterios de escalamiento están en [`clients/credito_andino.yaml`](clients/credito_andino.yaml). El objetivo es desplegar otro cliente sin tocar código; hoy `bot.py` todavía carga solo este.
- **Pipeline en cascada (STT → LLM → TTS).** Permite cambiar cada pieza por separado.
- **Latencia antes que tamaño del modelo.** Se usa `gemini-3.5-flash-lite`: en pruebas puntuales respondió en menos de 1 s, mientras `gemini-3.6-flash` tardó entre 2 y 16 s en dar el primer token. Falta evaluarlo con tools.
- **SmallWebRTC.** Se habla desde el navegador, sin Daily ni Twilio.
- **Las reglas las validará el CRM, no el LLM** (Fase 3). Un prompt no garantiza que se respeten plazos, cuotas o descuentos.

## Roadmap

- **Fase 3 — CRM y tools:** verificación de identidad, registro de promesas y planes, escalamiento a una persona con resumen del caso, opt-out y cierre con CSAT.
- **Fase 4 — Logging y failover:** guardar cada llamada con su transcript y pasar a Groq en la llamada siguiente si Gemini agota su cuota.
- **Fase 5 — Dashboard:** Next.js en Vercel con contención, tasa de éxito, CSAT, duración y tickets abiertos.

---

Desarrollado con asistencia de Claude Code
