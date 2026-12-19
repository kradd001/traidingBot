# ExpertoSwingSR — Sistema de rebotes en zonas S/R (EUR/USD)

EA de MetaTrader 5 (MQL5) que opera rebotes en zonas de soporte/resistencia dinámicas en EUR/USD, con base de datos SQLite propia para auditar cada decisión (señales ejecutadas y rechazadas, con todas las variables ex-ante).

**Estado actual: v1.6** (19/dic/2026) — mejor modelo validado hasta ahora.

---

## Cómo funciona (pipeline de decisión)

1. **Mapa de niveles (H4)**: detecta zonas S/R con pivotes (lookback 180 barras), semiancho = max(0.25×ATR D1, 10 pips). Cada zona tiene score por toques y frescura.
2. **Tendencia (D1)**: EMA10/EMA50 y precio vs EMA50 definen dirección permitida (BUY solo en tendencia alcista, SELL en bajista).
3. **Señal de entrada (H1)**: precio toca la zona y cierra vela H1 con rechazo (mecha de rechazo + cierre a favor). `EntryTF` paramétrico.
4. **Filtros validados con data** (cada uno auditado ex-ante sobre trades históricos):
   - **Anti-chasing (v1.5)**: rechaza si la pendiente H1 (regresión lineal 12 velas) > 2.3 pips/vela a favor de la entrada — perseguir el precio pierde. Validado: las señales bloqueadas habrían perdido ~−$677.
   - **Zona ocupada**: no re-entra en una zona que ya tiene posición abierta. Validado: −$591 evitados.
   - **Límite semanal (w4)**: máx 4 operaciones/semana. En v1.6 ya no ata (el SL ancho reduce la frecuencia).
5. **Gestión de salida (v1.6)**: SL = borde de zona + 1.0×ATR D1 (~108 pips), TP = 2R (~215 pips), **sin breakeven ni trailing**, **time-stop 96h** (cierra solo si la operación NO va ganando). Todo paramétrico.

## Historia de versiones

| Versión | Cambio | Resultado (período) | Veredicto |
|---|---|---|---|
| v1.0–v1.2 | Base: zonas S/R + tendencia D1 + rechazo H1, DB de auditoría | — | Base |
| v1.3 | Sizing dinámico + DecreaseFactor | 1y: +$336, PF 1.37 | Base sólida |
| v1.4 | Consenso multi-TF (EMA en 6 TFs) | 1y: −$19.75, PF 0.98 | **Revertido** — las 8 tendencias estaban 88-96% correlacionadas; solo bloqueó señales buenas |
| v1.5 | Filtro anti-chasing (pendiente H1 > 2.3 pips/vela) | 1y: +$494.55, PF 1.50, DD 10.5% | Validado 2 veces (trades y señales rechazadas) |
| v1.5.1 | Telemetría would_have_profit de señales rechazadas | 1y: +$494.55 (w4) | Mejor de la línea v1.5 |
| **v1.6** | SL ancho (1.0×ATR D1), sin BE/trailing, time-stop 96h | **3y: +$145.89, PF 1.30, DD 12.15%** | **Mejor modelo** — gana a v1.5.1 en 2/3 años |

## Resultados v1.6 (backtest 3 años, 2024-2026, riesgo 2%)

- 142 trades, PF 1.30, DD balance 12.15% (equity 15.87%), Sharpe 0.50
- WR 21% — perfil "sequía y cosecha": rachas duras de perdedoras pequeñas (−$3 promedio por time-stop) y ganadoras grandes (+$20.6 promedio, RR efectivo 4.71)
- Por año: 2024 −$55.57, 2025 +$33.45, 2026 +$149.75
- Salidas: TP 22 (+$617), SL 14 (−$213), time-stop 104 (−$277, perdedoras avg −$2.89)
- Duración mediana ~5 días; el time-stop convierte pérdidas de −$14 (SL) en −$3

## Lecciones aprendidas (validadas con data, no intuición)

1. **La gestión de salida comprimía el RR**: BE+trailing convertían RR nominal 2:1 en ~1.01 efectivo (69% de ganadoras salían por trailing con +$8 vs TP +$24). Desactivarlos fue la mejora #1.
2. **La duración predice el resultado**: trades <24h pierden (−$497 agregado), 24-96h ganan. El time-stop 96h condicional explota esto.
3. **Más frecuencia NO ayuda**: M5 (313 trades) fue peor que H1 (208) — más gatillo = más falsas confirmaciones en la misma zona.
4. **Variables descartadas por no separar ganadoras de perdedoras**: volumen, RSI, MFI, horario, consenso multi-TF. Quedan logueadas en la DB para vigilancia.
5. **Anti-sobre-ajuste**: un criterio solo se adopta si es consistente en 2024, 2025 Y 2026. Los patrones horarios voltean entre mitades del año.

## Cómo reproducir los backtests

1. Compilar `ExpertoSwingSR.mq5` en MetaEditor y **copiar el .ex5 al data folder del terminal** (el tester usa el del data folder, no el del proyecto).
2. INI de tester en `.coda/tmp/` (ej: `tester_3y_v16.ini`). **CRÍTICO**: el tester hereda los últimos parámetros del EA no listados en el INI — todo INI debe fijar EXPLÍCITAMENTE todos los inputs nuevos (`InpSLBufferATRMult`, `InpSLATRTF`, `InpTimeStopHours`, `InpTimeStopMinR`, `InpUseBreakeven`, `InpUseTrailing`).
3. Lanzar: `cmd /c start "" "C:\Program Files\MetaTrader 5\terminal64.exe" /config:"<ini>"` (desde Git Bash: `cmd //c start`).
4. La DB de resultados cae en `MetaQuotes\Tester\<hash>\Agent-...\MQL5\Files\` — copiarla antes de la siguiente corrida.

## Archivos

- `ExpertoSwingSR.mq5` — EA principal (v1.6)
- `SwingSR_Levels.mqh` — detección de zonas S/R
- `SwingSR_Database.mqh` — persistencia SQLite (trades, señales rechazadas, telemetría)
- `ESPECIFICACION-ExpertoSwingSR-v1.md` — especificación original del sistema
- `trading_system.py` — sistema Python previo (⚠ contiene credenciales hardcodeadas — no commitear; rotar)

## Pendientes

- Validación out-of-sample (2023 o demo forward) de la regla de omisión (pendiente H1 alineada ∈ (0,+1] O hora servidor 7-9): mejora ambos datasets M5 pero es in-sample.
- Variantes de time-stop (72h/120h) y cruce con riesgo selectivo por segmentos.
- Limpieza: input muerto `InpBE_TriggerR`, log de OnInit dice "v1.5".
- Plan de capital $1,000→$10,000 en pausa: el sizing dinámico 2/4/6% no pasó la validación estructural 3 años (DD 31-65%); ningún % adoptable aún.
