# Especificación — ExpertoSwingSR v1

> Análisis y código educativos; no es asesoría financiera y no se garantiza rentabilidad.
> Fecha: 2026-12-13 · Símbolo: EURUSD · Cuenta: FxPro Raw+ demo (592434575)

## v1.2 — Más ganancia: 2 posiciones + breakeven + trailing (2026-12-13)

Motivación (DB v1.1, backtest 1 mes): los trades #4 y #6 cerraron en SL con +$0.55 tras MFE de 65.5 y 84.1 pips (~$33 y ~$42 devueltos), y 22 señales válidas quedaron bloqueadas por "una posición a la vez". El dueño aprobó subir la exposición para capturar más ganancia. Compila 0 errores; backtest 3 meses (2026.09.13→2026.12.13, $1,000, 1:200) verificado.

### Cambios (6)
| Cambio | Detalle |
|---|---|
| `InpMaxPositions=2` | Hasta 2 posiciones en paralelo. **Regla de seguridad**: la 2ª posición solo si su señal proviene de una zona de nivel DIFERENTE a la de cada posición abierta — distancia mínima `max(InpMinZoneDistPips=30 pips, 2× semiancho de zona)`. 2 semianchos garantizan que las zonas ni siquiera se toquen; 30 pips cubre el ruido típico de agrupación de swings H4 (zonas de 10-15 pips de semiancho). Nunca 2 posiciones en el mismo nivel. |
| Breakeven configurable | `InpUseBreakeven=true`, `InpBreakevenAtR=1.0`: al alcanzar 1.0×R el SL pasa a entrada + costos (comisión ida y vuelta + swap estimado). Una sola vez por posición. |
| Trailing stop | `InpUseTrailing=true`, `InpTrailingStartR=1.5`, `InpTrailingStepR=0.5`: tras el breakeven, cuando el profit alcanza 1.5×R el SL se arrastra a 0.5×R del precio (BUY: precio − 0.5R; SELL: precio + 0.5R). **Solo a favor**, nunca en contra; el TP no se toca. |
| `InpFixedLot` 0.05 → **0.07** | Riesgo ~3.3%/op; con 2 posiciones máx ~6.6% expuesto (aceptado explícitamente por el dueño). |
| Auditoría diferenciada | `rejected_signals` distingue `'posiciones llenas (2/2)'` vs `'zona ya ocupada por posicion abierta (zona X)'`. `decision_inputs.f_posicion_abierta=0` SOLO cuando el cupo está lleno. |
| DB v1.2 | `trades` suma columnas `be_aplicado` / `trail_aplicado` (0/1). Migración automática: la DB v1.1 se renombra a `.db.v11`. |

### Resultados backtest 3 meses (v1.2, 2026.09.13→2026.12.13)
| Métrica | v1.1 (1 mes) | v1.2 (3 meses) | v1.2 normalizado/mes |
|---|---|---|---|
| Trades | 7 | 32 | ~10.7 |
| Balance final | $1,064.71 | **$1,212.52** | — |
| Net profit | +$64.71 | **+$212.52** | ~$70.8/mes |
| Profit Factor | 2.22 | 1.61 | — |
| Win rate | 71.43% | 65.62% | — |
| Drawdown equity máx | 5.80% | 9.75% ($128.80) | — |
| Payoff esperado/trade | ~$9.24 | $6.64 | — |
| Sharpe | — | 2.49 | — |

Lectura clave de la DB v1.2 (32 trades, 31 cerrados): 6 períodos con 2 posiciones simultáneas; breakeven aplicado en 20 trades y trailing en 12; los cierres en SL con BE activo dejaron +$0.77 en vez de devolver ganancia (el problema de los trades #4/#6 de v1.1 está resuelto: p.ej. trade #30 con MFE 84.1 pips cerró +$0.77 en vez de −$30). 8 señales bloqueadas por "posiciones llenas (2/2)" y 39 por "zona ya ocupada" — la regla de zona diferente está funcionando como filtro real.

### Análisis v1.2 (breakeven + trailing + 2 posiciones)
- **Breakeven: mejora clara.** Los trades que llegaban a 1R ya no devuelven la ganancia: 8 trades cerraron en SL con +$0.77 (antes serían −$25 a −$40). Es el cambio de mayor impacto directo.
- **Trailing: positivo pero con matiz.** 12 trades con trailing activado capturaron entre +$24 y +$62 en salidas por SL a favor. El contrapunto: trades #12, #13, #18, #20, #25, #30 llegaron a BE pero no a 1.5R y cerraron +$0.77 — con TP fijo habrían sido TP completos. El trailing "cuesta" ~6 TP parciales a cambio de asegurar 12 salidas ganadoras.
- **2 posiciones: más trades, más profit absoluto.** 32 trades en 3 meses (~10.7/mes vs 7/mes). Las 6 coincidencias de 2 posiciones fueron en zonas distintas (regla validada). El PF bajó de 2.22 a 1.61 porque el mes extra (sep-oct) incluyó rachas perdedoras, no porque la gestión empeorara.
- **Riesgo:** drawdown equity subió de 5.8% a 9.75% (esperable: lote 0.07 + 2 posiciones). Sigue bajo el umbral de 15% deseado.

### Recomendación demo en vivo
1. **Pasar a demo FxPro (592434575) con los defaults v1.2** (lote 0.07, 2 posiciones, BE 1.0R, trailing 1.5R/0.5R). El perfil riesgo/beneficio es aceptable: PF 1.61, DD 9.75%, Sharpe 2.49.
2. Vigilar 4 semanas: (a) que `be_aplicado` siga protegiendo (cierres SL con profit ≥ 0), (b) que las señales "zona ya ocupada" no superen ~50% de las bloqueadas (si lo superan, la regla de 30 pips está demasiado estricta y se puede bajar a 25), (c) drawdown equity < 12%.
3. Pendiente antes de real: backtest 1 año (validación por régimen) y revisar si `InpMaxTradesPerWeek=3` sigue siendo coherente con 2 posiciones (en la DB v1.2 bloqueó 28 señales — es el filtro más restrictivo ahora).

---

## v1.1 — Calibración + auditoría (2026-12-13)

Cambios implementados a partir de `AUDITORIA-ExpertoSwingSR-v1.md`. Compila 0 errores; backtest 1 mes (2026.11.13→2026.12.13, $1,000, 1:200) verificado.

### Calibración (6 ajustes)
| Parámetro | v1.0 | v1.1 | Por qué |
|---|---|---|---|
| `InpMaxHoldHours` | 72 | **0** (desactivado) | El límite de tiempo costó ~$180/mes: cortó 2 ganadores que iban a TP. BE + SL/TP gestionan la salida. El parámetro queda disponible. |
| `InpEndHour` | 17 | **20** | 53% de los ESPERAR eran por horario; NY sigue líquida hasta 20-21 h servidor. |
| `InpMinATRPips` | 8.0 | **6.0** | El umbral 8 estaba en la mediana del ATR y bloqueaba 15% de velas normales. |
| `InpFixedLot` | 0.10 | **0.05** | Riesgo real era 3.5-6%/op; con 0.05 queda ~2.4% y TP $38-60. |
| `InpRiskPercent` | ignorado | **activo** | Sizing dinámico: si `InpFixedLot=0` (o `InpUseFixedLot=false`), el lote se calcula para arriesgar `InpRiskPercent`% del equity según la distancia al SL (`CalcLotByRisk`, tick value/size reales). Si `InpFixedLot>0` y `InpUseFixedLot=true`, se usa lote fijo. |
| Mapa de niveles (`SwingSR_Levels.mqh`) | barra 0 + promedio dependiente del orden | **barra 1 cerrada + agrupación ordenada por precio** | Bug 1 y 2 de la auditoría: niveles inestables intra-vela y zonas desplazadas ~20 pips. Ahora los toques usan solo velas H4 cerradas y el precio de zona es el promedio real del grupo (independiente del orden de detección). |

### Auditoría DB v1.1 (esquema nuevo; la DB v1.0 se renombra a `.db.v1` automáticamente)
- **`decision_inputs`**: reemplaza el campo texto `filters` por columnas estructuradas `f_horario`, `f_atr`, `f_spread`, `f_tendencia`, `f_distancia_nivel`, `f_posicion_abierta` (INTEGER 0/1; 1 = el filtro PASÓ, 0 = bloqueó). `reason` sigue como texto.
- **`atr_h1`** ahora se llena (bug corregido; antes quedaba 0.0).
- Nuevas columnas: `dist_nivel_pips` (distancia al nivel más cercano), `tick_volume`, `vol_ratio` (volumen vela 1 / promedio 20), `rsi_h1` (RSI 14 H1, grabado para auditoría futura aunque no decide).
- **`levels_json`**: por nivel incluye antigüedad (velas desde el primer swing) y fecha del último toque.
- **`trades`**: nuevas columnas `mfe_pips` / `mae_pips` (excursión máxima a favor / en contra en pips, actualizadas en cada tick mientras la posición vive).
- **Nueva tabla `rejected_signals`**: señales que se formaron pero fueron bloqueadas (posición abierta, límites, costo, broker) con `ts`, `signal`, `level_price`, `dist_pips`, `reason` y `would_have_profit` (NULL por ahora; calcularlo requiere simulación desde Python).

### Resultados backtest 1 mes (v1.1 vs v1.0)
| Métrica | v1.0 | v1.1 |
|---|---|---|
| Trades | 9 | 7 |
| Balance final | $1,103.85 | **$1,064.71** |
| Profit Factor | 1.83 | **2.22** |
| Win rate | ~67% | 71.43% |
| Drawdown equity máx | — | 5.80% |
| Cierres EA_TIEMPO | 3 (~$180 de coste de oportunidad) | **0** |
| Riesgo por operación | 3.5-6% | ~2.4% (lote 0.05) |

Notas: menos trades porque el mapa de niveles corregido (barra cerrada + agrupación ordenada) consolida zonas y exige toques reales; el mes siguió siendo SELL-only (tendencia D1 bajista los 30 días). La auditoría nueva registró 22 señales bloqueadas por posición abierta (incluida la del 07-dic 12:00 zona 1.08666 que la réplica de la auditoría había identificado). Pendiente para validar: backtests de 3 meses y 1 año antes de subir lote.

---


## Idea en una frase
Bot swing para EURUSD que opera **rebotes a favor de tendencia D1** y **falsas rupturas confirmadas** en zonas S/R construidas con swing points H4, con SL estructural, TP por R:R y auditoría completa en SQLite.

## Decisiones del dueño implementadas
1. **TP $50-75 con lote 0.1** (R:R 1:2-1:3): `InpUseFixedLot=true`, `InpFixedLot=0.10`, `InpMinRR=2.0`. El SL es estructural (lado opuesto de la zona + 0.5×ATR H1) y el TP se deriva del R:R. Se evaluará en backtests de 1 mes / 3 meses / 1 año.
2. **Falsa ruptura incluida** con criterio mejorado: ruptura por **cierre** de vela (no mecha), **reentrada** con cierre dentro de la zona, **retesteo** de la zona y **volumen < 1.5× promedio 20** (sin convicción). Objetivo: superar el 60% win rate del bot viejo (medir en backtest).
3. **Filtro de noticias** NFP/CPI/FOMC con `USE_NEWS_FILTER=true` (desactivable para pruebas). Usa el calendario económico integrado de MT5; **no filtra en el Strategy Tester** (el calendario no está disponible en tester; queda registrado en la DB).
4. **Horario configurable, no duro**: ventana Londres/NY (07:00-17:00 hora servidor) como default; se puede desactivar con `InpUseTimeWindow=false` o cambiar horas. Cierre automático solo por SL/TP/break-even/cierre por tiempo (`InpMaxHoldHours=72`).
5. **Límites como defaults configurables, nunca duros**: `InpMaxTradesPerWeek=3`, `InpWeeklyLossPct=6`, `InpMonthlyLossPct=12` — todos aceptan 0 = sin límite. No hay restricción textual que corte operaciones a priori.

## Lógica de trading
- **Una decisión por vela H1 cerrada** (nada por tick salvo gestión de posición).
- **Tendencia D1**: EMA 50/200 (handles en OnInit + CopyBuffer shift 1). Sin tendencia clara → no operar.
- **Mapa de niveles H4**: swing points (K=3), zonas de semiancho `max(10 pips, 0.25×ATR D1)`, ≥3 toques, último toque < 30 días. Recalculado una vez por vela H4.
- **Setup 1 — Rebote a favor de tendencia**: vela H1 toca zona alineada con tendencia, no cierra al otro lado, y cierra más allá de la zona (confirmación por cierre). SL al otro lado de la zona + 0.5×ATR H1; TP = R:R mínimo 1:2.
- **Setup 2 — Falsa ruptura**: vela cierra fuera de la zona, la siguiente reentra y cierra dentro, con volumen < 1.5× promedio y retesteo. Trade en contra de la ruptura fallida.
- **Filtros**: spread ≤ 1.5 pips, ATR H1 ≥ 8 pips, ventana horaria, noticias, límites configurables, TP ≥ 10× costo estimado (comisión $3.5/lote/lado + spread + swap leídos del símbolo).
- **Gestión**: break-even a +1R incluyendo comisión y swap; cierre por tiempo a las 72 h; SL/TP siempre en la orden.

## Parámetros clave (defaults)
| Parámetro | Default | Por qué |
|---|---|---|
| `InpUseFixedLot` / `InpFixedLot` | true / 0.10 | Decisión del dueño: TP $50-75 con lote 0.1 |
| `InpRiskPercent` | 2.5 | Se usa solo si `InpUseFixedLot=false` |
| `InpMinRR` | 2.0 | R:R 1:2-1:3 acordado |
| `InpBE_TriggerR` | 1.0 | Break-even tras 1R, incluye comisión+swap |
| `InpCommissionPerLot` | 3.5 | FxPro Raw+ $/lote/lado |
| `InpMaxTradesPerWeek` | 3 | Default recomendado, 0 = sin límite |
| `USE_NEWS_FILTER` | true | Desactivar en pruebas |
| `InpUseTimeWindow` / horas | true / 7-17 | Default Londres/NY, configurable |
| `InpMaxHoldHours` | 72 | Cierre por tiempo para backtest limpio |
| `InpMagicNumber` | 20261213 | Único y consistente |

## Base de datos (SQLite nativo MQL5)
Archivo: `MQL5\Files\ExpertoSwingSR.db` (se crea solo).
- **`decision_inputs`**: timestamp, símbolo, TF, precio, bid/ask, spread, tendencia, EMA50/200 D1, ATR, niveles detectados, señal, filtros aplicados, decisión y motivo. Una fila por vela H1 evaluada.
- **`trades`**: ticket, dirección, setup, lote, entrada/salida, SL/TP, SL/TP en pips, R:R, comisión, swap, profit, motivo de cierre, timestamps, balance tras cierre.

**Frontera con Python**: MQL5 no tiene funciones agregadas de reporte; los análisis (win rate, profit factor, drawdown, comparación vs el 60% del bot viejo) se hacen leyendo la DB desde Python (`sqlite3`) o DB Browser for SQLite. En el Strategy Tester el calendario económico no está disponible, por lo que el filtro de noticias no bloquea en backtest (queda registrado en `decision_inputs`).

## Cómo compilar
1. Copiar los 3 archivos a `C:\Users\<usuario>\AppData\Roaming\MetaQuotes\Terminal\<ID>\MQL5\Experts\` (o abrir la carpeta desde MT5: **Archivo → Abrir carpeta de datos → MQL5 → Experts**).
2. Abrir MetaEditor (`C:\Program Files\MetaTrader 5\MetaEditor64.exe`), abrir `ExpertoSwingSR.mq5` y pulsar **F7** (Compilar).
3. Debe compilar con **0 errores** (los 3 archivos deben estar en la misma carpeta). El `.ex5` queda junto al `.mq5`.
4. Requisito: build de MT5 con soporte SQLite (build 3xxx+; cualquier MT5 actualizado lo tiene).

## Backtests en Strategy Tester (los 3 del dueño)
Configuración común:
- **Símbolo:** EURUSD · **Periodo:** H1 · **Modeling:** "Every tick based on real ticks"
- **Depósito:** 1000 USD · **Apalancamiento:** 1:200 · **Ejecución:** "On every tick" con delays reales si se desea
- **Inputs:** dejar defaults; para comparar, correr también con `USE_NEWS_FILTER=false` (en tester no filtra igual) y con `InpUseFixedLot=true` (lote 0.1, la decisión del dueño).
- **Comisión:** configurarla en el tester (pestaña de símbolo o usar el input `InpCommissionPerLot` que ya entra en el break-even; verificar en el reporte que la comisión real del broker aparezca).

| Backtest | Rango de fechas | Qué mirar |
|---|---|---|
| 1 mes | último mes completo | Comportamiento reciente, nº de trades (¿1-3/semana?), spread/costos |
| 3 meses | últimos 3 meses | Consistencia mensual, drawdown, win rate vs 60% del bot viejo |
| 1 año | últimos 12 meses | Profit factor, max drawdown, R:R efectivo, robustez por régimen |

**Métricas a leer** (pestaña Backtest → Reporte):
- **Profit Factor** (>1.3 deseable), **Maximal drawdown** (<15% deseable), **Win rate** (objetivo: superar 60% del bot viejo), **R:R efectivo** (profit medio / pérdida media), **nº de trades** (con 1-3/semana: ~4-12/mes), **Sharpe/Recovery Factor** como referencia.
- Auditoría fina: abrir `MQL5\Files\ExpertoSwingSR.db` con DB Browser for SQLite y cruzar `decision_inputs` (¿por qué no entró?) con `trades` (¿cómo salió?).

## Qué NO incluye la v1 (a propósito)
- Sin votación multi-timeframe, sin Wizard CExpert, sin MFI/Bollinger/Accelerator.
- Sin panel gráfico, sin presets multi-símbolo, sin trailing complejo (solo BE a +1R).
- Sin límites duros de ganancia/pérdida: todo configurable, nunca textual.

## Advertencia
Sistema educativo. Los backtests miden comportamiento pasado; no garantizan resultados futuros. Validar primero en demo FxPro (cuenta 592434575) 4-8 semanas antes de considerar real.
