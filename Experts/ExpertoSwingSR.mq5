//+------------------------------------------------------------------+
//|                                             ExpertoSwingSR.mq5   |
//|        Bot v1 — Swing S/R para EURUSD (rebote + falsa ruptura)   |
//|                                                                  |
//|  CAMBIOS v1.6 (gestion de salidas parametrica, objetivo 48h):    |
//|   - InpSLBufferATRMult (default 0.5 = comportamiento v1.5):       |
//|    multiplicador del buffer del SL sobre el ATR. Hoy el buffer   |
//|    es 0.5 x ATR del TF de entrada (H1). La prueba v1.6 usa 1.0   |
//|    (SL mas lejos, "mas soporte a la derrota"); el TP se aleja    |
//|    solo porque la formula TP = InpMinRR x distancia SL no cambia.|
//|   - InpSLATRTF (default PERIOD_H1 = comportamiento actual): TF    |
//|    del ATR usado para el buffer del SL. La prueba v1.6 usa D1    |
//|    (ATR diario, SL estructural mas amplio) sin recompilar.       |
//|   - InpTimeStopHours (default 0 = desactivado): si la posicion   |
//|    lleva abierta mas de N horas y NO esta en ganancia (el precio |
//|    no supero la entrada; con InpTimeStopMinR>0 se exige haber     |
//|    superado N x R), se cierra a mercado. La prueba v1.6 usa 96.  |
//|   - Breakeven y trailing ya eran parametricos (v1.2): se pueden  |
//|    desactivar por INI con InpUseBreakeven=false /                |
//|    InpUseTrailing=false (o sus triggers R a 0). Sin cambios de   |
//|    logica, solo guardas (<=0 = off) por robustez.                |
//|   - NO cambia: tendencia D1, zonas H4, gatillo H1, anti-chasing  |
//|    2.3, sizing, limites, schema de la DB. Con los defaults       |
//|    (0.5, H1, 0, BE/trailing on) el comportamiento es IDENTICO a  |
//|    v1.5.1 (rollback garantizado por INI).                        |
//|                                                                  |
//|  VALORES DE LA PRUEBA v1.6 (por INI, defaults = v1.5.1):         |
//|    InpSLBufferATRMult=1.0                                        |
//|    InpSLATRTF=PERIOD_D1                                          |
//|    InpTimeStopHours=96                                           |
//|    InpTimeStopMinR=0.0                                           |
//|    InpUseBreakeven=false                                         |
//|    InpUseTrailing=false                                          |
//|    (InpBreakevenAtR/InpTrailingStartR/InpTrailingStepR quedan    |
//|     como estan: los bool false ya desactivan ambas gestiones;    |
//|     la salida es solo por TP, SL o time-stop.)                   |
//|                                                                  |
//|  CAMBIOS v1.5 (filtro pendiente H1 anti-chasing):                |
//|   - REVERTIDO el filtro de consenso multi-TF de v1.4: las        |
//|    senales del motor v1.3 ya NO se bloquean por tendencias       |
//|    M1-M30 (el consenso demostró ser dañino: 58 trades, -$19.75,  |
//|    PF 0.98 vs v1.3 +$336.28, PF 1.37). Eliminados handles,       |
//|    calculo de las 8 tendencias y gating de direccion.            |
//|   - NUEVO filtro de pendiente H1 (hallazgo de auditoria ex-ante  |
//|    sobre los 74 trades de v1.3): regresion lineal por minimos    |
//|    cuadrados sobre las ultimas 12 velas H1 CERRADAS (shifts      |
//|    1..12, sin look-ahead), pendiente en pips/vela (slope*10000). |
//|    Alineada con la direccion del trade (BUY: +slope, SELL:       |
//|    -slope). Se rechaza la senal si slope_alineado >              |
//|    InpMaxSlopePips (default 2.3): el setup es rebote en zona     |
//|    S/R; si el precio llega con impulso a favor (chasing)         |
//|    atraviesa la zona en vez de rebotar (WR 47.4% y P&L negativo  |
//|    vs pullback WR 72.2%). Umbral 2.3 preserva los 11 TP          |
//|    historicos y es estable en el rango 2.3-4.0.                  |
//|   - DB v1.5: decision_inputs.slope_h1_pips (valor alineado cuando|
//|    hubo senal, crudo si no) y razon 'chasing: pendiente H1       |
//|    +X.XX pips/vela > 2.3' en rejected_signals.                   |
//|   - Todo lo demas (zonas, SL/TP, sizing, DecreaseFactor,         |
//|    BE/trailing, limites, filtros) queda EXACTAMENTE igual v1.3.  |
//|                                                                  |
//|  CAMBIOS v1.4 (REVERTIDO en v1.5 - consenso multi-TF):           |
//|   - Consenso de tendencia en 8 TFs (M1..M30) como validador de   |
//|    direccion. Resultado en backtest 1y: PEOR que v1.3 (las 8     |
//|    tendencias estan 88-96% correlacionadas; solo bloqueo         |
//|    senales y elimino los mejores BUYs). Eliminado en v1.5.       |
//|                                                                  |
//|  CAMBIOS v1.3 (volumen + sizing modelo referencia + noticias):   |
//|   - Sizing tipo CMoneySizeOptimized (modelo de referencia        |
//|    ExpertMAPSARSizeOptimized): lote base = % del equity libre    |
//|    segun margen (MaxLotCheck), con DecreaseFactor que reduce el  |
//|    lote tras perdidas consecutivas. Ajustado a nuestros          |
//|    principios: el % se interpreta como RIESGO respecto al SL     |
//|    (InpRiskPercent), no margen; el DecreaseFactor se replica     |
//|    tal cual (InpDecreaseFactor, 0 = desactivado).                |
//|   - DB v1.3: decision_inputs.news_event; trades.tick_volume,     |
//|    vol_ratio, news_event; tabla news_events (calendario MT5).    |
//|   - El volumen y las noticias SOLO se registran: no filtran      |
//|    nada todavia (validacion posterior desde Python).             |
//|   - La logica de senales NO cambia.                              |
//|                                                                  |
//|  ESPECIFICACION (decisiones del dueno ya confirmadas):           |
//|                                                                  |
//|  1. TP inicial $50-75 por operacion con lote 0.1 (R:R 1:2-1:3),  |
//|     SL estructural. Se evalua en backtests de 1 mes, 3 meses y   |
//|     1 ano.                                                       |
//|  2. Falsa ruptura SI entra en la v1, con criterio mejorado:      |
//|     confirmacion por cierre de vela, volumen < 1.5x promedio 20  |
//|     y retesteo. Objetivo: superar el 60% win rate del bot viejo. |
//|  3. Filtro de noticias NFP/CPI/FOMC incluido como base, con      |
//|     USE_NEWS_FILTER=true para desactivarlo en pruebas.           |
//|  4. Sin restricciones duras de horario: ventana Londres/NY como  |
//|     DEFAULT configurable (el dueno puede entrar tipo 6am hora    |
//|     Colombia y dejar que el bot encuentre la mejor ventana).     |
//|     Cierre automatico por SL/TP/trailing para facilitar backtest.|
//|  5. Sin limites duros de ganancia/perdida semanal en el codigo:  |
//|     los valores recomendados (ej. max 3 operaciones/semana) van  |
//|     como defaults configurables, nunca como restriccion textual. |
//|                                                                  |
//|  BASE DE DATOS: SQLite nativo de MQL5 (DatabaseOpen/Prepare).    |
//|  Tabla decision_inputs: todo lo que el bot considera para        |
//|  decidir. Tabla trades: operaciones con toda la informacion      |
//|  auditable. NADA de CSV ni logs de archivo.                      |
//|                                                                  |
//|  Correcciones respecto a los bots viejos (ver                    |
//|  ANALISIS-expertos-referencia.md):                               |
//|   - Indicadores: handles en OnInit + CopyBuffer (nunca el handle |
//|     como valor, nunca handles creados en OnTick).                |
//|   - Compras al ASK, ventas al BID (SL/TP sin desplazamiento).    |
//|   - Niveles por swing points con zonas y toques (no maximos      |
//|     moviles, sin look-ahead).                                    |
//|   - Lote por riesgo con tick value/size reales del simbolo.      |
//|   - Un solo motor de decision: una evaluacion por vela H1        |
//|     cerrada, un magic number consistente.                        |
//|                                                                  |
//|  Analisis y codigo educativos; NO es asesoria financiera y no    |
//|  se garantiza rentabilidad.                                      |
//+------------------------------------------------------------------+
#property copyright "ExpertoSwingSR v1.6 - uso educativo"
#property version   "1.60"

//+------------------------------------------------------------------+
//| CAMBIOS v1.2 (mas ganancia, aprobado por el dueno):              |
//|  - InpMaxPositions=2: hasta 2 posiciones en paralelo. REGLA DE   |
//|    SEGURIDAD: la 2a posicion solo si su senal proviene de una    |
//|    ZONA DE NIVEL DIFERENTE a la de cada posicion abierta         |
//|    (distancia minima entre zonas: max(InpMinZoneDistPips,        |
//|    2 x semiancho de zona). Nunca 2 posiciones en el mismo nivel. |
//|  - Breakeven configurable (InpUseBreakeven/InpBreakevenAtR):     |
//|    al alcanzar 1.0 x R el SL pasa a entrada + costos.            |
//|  - Trailing stop (InpUseTrailing): tras el breakeven, cuando el  |
//|    profit alcanza InpTrailingStartR x R, el SL se arrastra a     |
//|    InpTrailingStepR x R del precio, SOLO a favor.                |
//|  - InpFixedLot 0.05->0.07 (riesgo ~3.3%/op; el dueno acepto      |
//|    hasta ~6.6% expuesto con 2 posiciones).                       |
//|  - Auditoria: rejected_signals distingue 'posiciones llenas      |
//|    (2/2)' de 'zona ya ocupada por posicion abierta'; trades      |
//|    marca be_aplicado / trail_aplicado.                           |
//|  Motivacion (DB v1.1): trades #4 y #6 cerraron en SL con +$0.55  |
//|  tras MFE de 65.5 y 84.1 pips (~$33 y ~$42 devueltos); 22        |
//|  senales validas bloqueadas por 'una posicion a la vez'.         |
//+------------------------------------------------------------------+
//| CAMBIOS v1.1 (calibracion + auditoria, ver AUDITORIA v1):        |
//|  - InpMaxHoldHours 72->0 (el limite de tiempo costo ~$180/mes;   |
//|    0 = desactivado, BE + SL/TP gestionan la salida).             |
//|  - InpEndHour 17->20 (NY sigue liquida hasta las 20-21).         |
//|  - InpMinATRPips 8->6 (el umbral 8 bloqueaba velas normales).    |
//|  - InpFixedLot 0.10->0.05 (riesgo real era 3.5-6%/op).           |
//|  - Sizing dinamico: si InpFixedLot=0, el lote se calcula para    |
//|    arriesgar InpRiskPercent% del equity segun distancia al SL.   |
//|  - SwingSR_Levels: barra 1 cerrada (no la 0 en formacion) y      |
//|    agrupacion de zonas independiente del orden.                  |
//|  - DB v1.1: filtros estructurados (f_*), atr_h1 poblado,         |
//|    dist_nivel_pips, tick_volume, vol_ratio, rsi_h1, levels con   |
//|    antiguedad, mfe/mae en trades y tabla rejected_signals.       |
//+------------------------------------------------------------------+

#include "SwingSR_Levels.mqh"
#include "SwingSR_Database.mqh"
#include <Trade\Trade.mqh>

//+------------------------------------------------------------------+
//| INPUTS                                                           |
//+------------------------------------------------------------------+
input group "=== GENERAL ==="
input long              InpMagicNumber      = 20261213;   // Magic number (unico y consistente)
input string            InpDbFile           = "ExpertoSwingSR.db"; // Base SQLite (en MQL5\Files)
input bool              InpDbEnabled        = true;       // Guardar auditoria en SQLite

input group "=== TIMEFRAMES Y TENDENCIA ==="
input ENUM_TIMEFRAMES   InpTrendTF          = PERIOD_D1;  // TF de tendencia
input ENUM_TIMEFRAMES   InpEntryTF          = PERIOD_H1;  // TF de entrada
input ENUM_TIMEFRAMES   InpLevelsTF         = PERIOD_H4;  // TF del mapa de niveles
input int               InpEmaFast          = 50;         // EMA rapida (tendencia)
input int               InpEmaSlow          = 200;        // EMA lenta (tendencia)

input group "=== NIVELES S/R ==="
input int               InpLookback         = 180;        // Barras H4 a analizar
input int               InpSwingK           = 3;          // Barras a cada lado del swing point
input double            InpZoneATRMult      = 0.25;       // Semiancho de zona (x ATR D1)
input double            InpZoneMinPips      = 10.0;       // Semiancho minimo de zona (pips)
input int               InpMinTouches       = 3;          // Toques minimos (nivel operable)
input int               InpMaxLevelAgeDays  = 30;         // Frescura del nivel (dias)

input group "=== SETUPS ==="
input bool              InpEnableBounce     = true;       // Setup rebote a favor de tendencia
input bool              InpEnableFakeout    = true;       // Setup falsa ruptura (confirmado)
input double            InpVolAvgMult       = 1.5;        // Volumen de ruptura real (x promedio 20)

input group "=== RIESGO ==="
//--- v1.1 sizing: si InpFixedLot > 0 se usa lote fijo (comportamiento
//--- original). Si InpFixedLot = 0, el lote se calcula dinamicamente para
//--- arriesgar InpRiskPercent % del equity segun la distancia al SL
//--- (CalcLotByRisk). InpUseFixedLot queda como override manual:
//--- false fuerza el sizing por porcentaje aunque haya lote fijo.
//--- v1.3: se adopta el DecreaseFactor del modelo de referencia
//--- (CMoneySizeOptimized de ExpertMAPSARSizeOptimized): tras N
//--- perdidas consecutivas el lote se reduce en lot*(perdidas/factor).
//--- InpDecreaseFactor=0 lo desactiva (comportamiento v1.2).
input double            InpRiskPercent      = 2.5;        // Riesgo por operacion (% equity, sizing dinamico)
input double            InpDecreaseFactor   = 3.0;        // v1.3: factor de reduccion tras perdidas consecutivas (0=off, modelo ref: 3.0)
input double            InpFixedLot         = 0.07;       // Lote fijo (0 = usar InpRiskPercent)
input bool              InpUseFixedLot      = true;       // true=lote fijo, false=lote por riesgo %
input double            InpMinRR            = 2.0;        // R:R minimo para entrar
//--- v1.6: buffer del SL sobre el ATR. Antes era fijo 0.5 x ATR del TF
//--- de entrada (H1). Ahora el multiplicador y el TF del ATR son
//--- parametricos: InpSLBufferATRMult=0.5 + InpSLATRTF=PERIOD_H1
//--- reproduce EXACTAMENTE el comportamiento v1.5.1. La prueba v1.6
//--- usa 1.0 con ATR D1 (SL mas lejos, "mas soporte a la derrota");
//--- el TP se aleja solo (TP = InpMinRR x distancia SL, sin cambios).
input double            InpSLBufferATRMult  = 0.5;        // v1.6: buffer SL (x ATR; 0.5 = comportamiento v1.5)
input ENUM_TIMEFRAMES   InpSLATRTF          = PERIOD_H1;  // v1.6: TF del ATR para el buffer SL (H1 = actual)
input double            InpBE_TriggerR      = 1.0;        // Mover SL a break-even tras N x R
input double            InpCommissionPerLot = 3.5;        // Comision $/lote/lado (FxPro Raw+)
input double            InpSwapNights       = 2.0;        // Noches estimadas para swap en BE
input double            InpMaxSpreadPips    = 1.5;        // Spread maximo (pips)
input double            InpMinATRPips       = 6.0;        // ATR H1 minimo (pips)
input double            InpMinCostRatio     = 10.0;       // TP minimo en multiplos del costo estimado

input group "=== LIMITES CONFIGURABLES (no son restricciones duras) ==="
input int               InpMaxTradesPerWeek = 3;          // Max operaciones/semana (0=sin limite)
input double            InpWeeklyLossPct    = 6.0;        // Perdida semanal max % (0=sin limite)
input double            InpMonthlyLossPct   = 12.0;       // Perdida mensual max % (0=sin limite)

input group "=== HORARIO (default Londres/NY, configurable) ==="
input bool              InpUseTimeWindow    = true;       // Activar ventana horaria
input int               InpStartHour        = 7;          // Hora inicio (hora del servidor)
input int               InpEndHour          = 20;         // Hora fin (hora del servidor)

input group "=== NOTICIAS ==="
input bool              USE_NEWS_FILTER     = true;       // Filtro NFP/CPI/FOMC (desactivar en pruebas)
input int               InpNewsBlockMin     = 60;         // Minutos antes/despues del evento
input bool              InpLogNewsEvents    = true;       // v1.3: registrar noticias en tabla news_events (solo auditoria)

input group "=== GESTION DE POSICION ==="
input int               InpMaxHoldHours     = 0;          // Cierre maximo por tiempo (0=sin limite)
//--- v1.6: time-stop condicional. Si la posicion lleva abierta mas de
//--- InpTimeStopHours horas y NO esta en ganancia (el precio no supero
//--- la entrada; con InpTimeStopMinR>0 se exige haber superado N x R),
//--- se cierra a mercado. 0 = desactivado (comportamiento v1.5.1).
//--- La prueba v1.6 usa 96 horas (4 dias) con InpTimeStopMinR=0.
input int               InpTimeStopHours    = 0;          // v1.6: time-stop si no hay ganancia tras N horas (0=off)
input double            InpTimeStopMinR     = 0.0;        // v1.6: ganancia minima (x R) para NO cerrar (0=entrada)

input group "=== POSICIONES PARALELAS Y SALIDAS (v1.2) ==="
input int               InpMaxPositions     = 2;          // Max posiciones en paralelo (1 = comportamiento v1.1)
input double            InpMinZoneDistPips  = 30.0;       // Distancia minima entre zonas de posiciones (pips)
input bool              InpUseBreakeven     = true;       // Mover SL a entrada tras N x R (breakeven)
input double            InpBreakevenAtR     = 1.0;        // Breakeven cuando profit >= N x R
input bool              InpUseTrailing      = true;       // Arrastrar SL tras el breakeven
input double            InpTrailingStartR   = 1.5;        // Trailing cuando profit >= N x R
input double            InpTrailingStepR    = 0.5;        // Distancia del trailing al precio (x R)

input group "=== FILTRO PENDIENTE H1 (v1.5 anti-chasing) ==="
//--- v1.5: pendiente H1 por regresion lineal de 12 velas cerradas,
//--- en pips/vela, alineada con la direccion de la senal. Si es
//--- mayor que el umbral, el precio llega a la zona con impulso a
//--- favor (chasing) y la senal se rechaza. 0 = filtro apagado.
input double            InpMaxSlopePips     = 2.3;        // Pendiente H1 maxima alineada (pips/vela, 0=off)
input int               InpSlopeBars        = 12;         // Velas H1 cerradas para la regresion

//--- Handles de indicadores (creados UNA vez en OnInit)
int      g_hEmaFast = INVALID_HANDLE;
int      g_hEmaSlow = INVALID_HANDLE;
int      g_hAtrH1   = INVALID_HANDLE;
int      g_hAtrD1   = INVALID_HANDLE;
int      g_hAtrSL   = INVALID_HANDLE;   // v1.6: ATR del TF elegido para el buffer del SL
int      g_hRsiH1   = INVALID_HANDLE;   // v1.1: RSI 14 H1 (solo auditoria)

CTrade   g_trade;
int      g_db = INVALID_HANDLE;

//--- v1.2: estado por posicion (hasta InpMaxPositions en paralelo)
struct SPosState
  {
   ulong    ticket;        // ticket de la posicion
   long     rowId;         // fila en tabla trades
   double   slDist;        // distancia SL inicial (1R) en precio
   double   zonePrice;     // precio de la zona que genero la entrada
   double   zoneHalf;      // semiancho de esa zona
   bool     beDone;        // breakeven ya aplicado
   bool     trailDone;     // trailing ya activado (para auditoria)
   double   mfePips;       // excursion maxima a favor (pips)
   double   maePips;       // excursion maxima en contra (pips)
  };
SPosState g_pos[];
int      g_posCount = 0;

datetime g_lastBarTime      = 0;
datetime g_lastH4BarTime    = 0;
SLevel   g_levels[];
int      g_levelCount       = 0;

//--- v1.3: cache del escaneo de noticias (una consulta por vela H1)
bool     g_newsScanDone     = false;
bool     g_newsEventFlag    = false;
datetime g_newsScanBarTime  = 0;

//--- v1.5.1: telemetria de senales rechazadas (SOLO logging, no afecta
//--- ninguna decision de trading). Cada senal detectada pero bloqueada
//--- se guarda con los parametros que habria tenido la operacion
//--- (entry/SL/TP/lotes, misma matematica de TryOpen) y se simula con
//--- precios reales hasta que su SL o TP se tocan; el profit resultante
//--- se escribe en rejected_signals.would_have_profit.
struct SRejectedSim
  {
   long     rowId;         // fila en rejected_signals (para el UPDATE)
   datetime signalTime;    // momento de la senal (inicio de simulacion)
   bool     isBuy;         // direccion hipotetica
   double   entry;         // precio de entrada hipotetico
   double   sl;            // SL hipotetico
   double   tp;            // TP hipotetico
   double   lots;          // lotes hipoteticos
   double   slDist;        // distancia SL en precio (para profit por pips)
  };
SRejectedSim g_rejSim[];
int          g_rejSimCount = 0;
MqlRates     g_rejRates[];          // buffer temporal para la simulacion M1

//+------------------------------------------------------------------+
//| Utilidades                                                       |
//+------------------------------------------------------------------+
double PipSize()
  {
   return (_Digits == 5 || _Digits == 3) ? _Point * 10.0 : _Point;
  }

double ToPips(const double priceDistance)
  {
   return priceDistance / PipSize();
  }

//+------------------------------------------------------------------+
//| Valor monetario de 1 pip para 1 lote (EURUSD: ~$10)              |
//+------------------------------------------------------------------+
double PipValuePerLot()
  {
   double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double tickSize  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tickSize <= 0.0) return 0.0;
   return tickValue * (PipSize() / tickSize);
  }

//+------------------------------------------------------------------+
//| Costo estimado del trade en USD (comision + spread + swap)       |
//+------------------------------------------------------------------+
double EstimateTradeCost(const double lots)
  {
   double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double tickSize  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double commission = InpCommissionPerLot * 2.0 * lots;                 // ida y vuelta
   double spreadCost = (tickSize > 0.0)
                       ? (SymbolInfoDouble(_Symbol, SYMBOL_ASK) -
                          SymbolInfoDouble(_Symbol, SYMBOL_BID)) / tickSize * tickValue * lots
                       : 0.0;
   double swapDaily  = MathMin(MathAbs(SymbolInfoDouble(_Symbol, SYMBOL_SWAP_LONG)),
                               MathAbs(SymbolInfoDouble(_Symbol, SYMBOL_SWAP_SHORT)));
   double swapCost   = swapDaily * InpSwapNights * lots;
   return commission + spreadCost + swapCost;
  }

//+------------------------------------------------------------------+
//| v1.3: numero de perdidas consecutivas (sin ganancia entre medias)|
//| Replica exacta del bucle de CMoneySizeOptimized::Optimize():     |
//| recorre los deals del simbolo del mas reciente al mas antiguo;   |
//| se detiene al primer deal con profit > 0 y cuenta los de perdida.|
//+------------------------------------------------------------------+
int CountConsecutiveLosses()
  {
   int losses = 0;
   if(!HistorySelect(0, TimeCurrent()))
      return 0;
   int orders = HistoryDealsTotal();
   CDealInfo deal;
   for(int i = orders - 1; i >= 0; i--)
     {
      ulong dealTicket = HistoryDealGetTicket(i);
      if(dealTicket == 0)
         break;
      if(HistoryDealGetString(dealTicket, DEAL_SYMBOL) != _Symbol)
         continue;
      double profit = HistoryDealGetDouble(dealTicket, DEAL_PROFIT);
      if(profit > 0.0)
         break;
      if(profit < 0.0)
         losses++;
     }
   return losses;
  }

//+------------------------------------------------------------------+
//| Lote por riesgo % (usa tick value/size reales del simbolo)       |
//| v1.3: aplica el DecreaseFactor del modelo de referencia          |
//| (CMoneySizeOptimized::Optimize): tras perdidas consecutivas el   |
//| lote se reduce en lot * perdidas / factor. Con factor 0 se       |
//| desactiva (comportamiento v1.2).                                 |
//+------------------------------------------------------------------+
double CalcLotByRisk(const double slDistance)
  {
   if(slDistance <= 0.0) return 0.0;
   double riskUSD  = AccountInfoDouble(ACCOUNT_EQUITY) * InpRiskPercent / 100.0;
   double pipValue = PipValuePerLot();
   if(pipValue <= 0.0) return 0.0;
   double lots     = riskUSD / (ToPips(slDistance) * pipValue);

   //--- v1.3: DecreaseFactor del modelo de referencia (CMoneySizeOptimized)
   if(InpDecreaseFactor > 0.0)
     {
      int losses = CountConsecutiveLosses();
      if(losses > 1)
         lots = NormalizeDouble(lots - lots * losses / InpDecreaseFactor, 2);
     }

   double minLot   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double lotStep  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   if(lotStep <= 0.0) lotStep = 0.01;
   lots = MathFloor(lots / lotStep) * lotStep;
   lots = MathMax(minLot, MathMin(maxLot, lots));
   return NormalizeDouble(lots, 2);
  }

//+------------------------------------------------------------------+
//| OnInit: handles una sola vez, DB, config de CTrade               |
//+------------------------------------------------------------------+
int OnInit()
  {
   g_hEmaFast = iMA(_Symbol, InpTrendTF, InpEmaFast, 0, MODE_EMA, PRICE_CLOSE);
   g_hEmaSlow = iMA(_Symbol, InpTrendTF, InpEmaSlow, 0, MODE_EMA, PRICE_CLOSE);
   g_hAtrH1   = iATR(_Symbol, InpEntryTF, 14);
   g_hAtrD1   = iATR(_Symbol, PERIOD_D1, 14);
   g_hAtrSL   = iATR(_Symbol, InpSLATRTF, 14);   // v1.6: TF del buffer SL (H1 por default = v1.5)
   g_hRsiH1   = iRSI(_Symbol, InpEntryTF, 14, PRICE_CLOSE);   // v1.1: solo auditoria

   if(g_hEmaFast == INVALID_HANDLE || g_hEmaSlow == INVALID_HANDLE ||
      g_hAtrH1 == INVALID_HANDLE   || g_hAtrD1 == INVALID_HANDLE ||
      g_hAtrSL == INVALID_HANDLE   || g_hRsiH1 == INVALID_HANDLE)
     {
      Print("ExpertoSwingSR: error creando handles de indicadores");
      return INIT_FAILED;
     }

   g_trade.SetExpertMagicNumber((ulong)InpMagicNumber);
   g_trade.SetDeviationInPoints(20);
   g_trade.SetTypeFillingBySymbol(_Symbol);

   if(InpDbEnabled)
     {
      g_db = DB_Open(InpDbFile);
      if(g_db == INVALID_HANDLE)
         Print("ExpertoSwingSR: no se pudo abrir la base SQLite, se continua sin auditoria");
     }

   Print("ExpertoSwingSR v1.5 iniciado. DB=", InpDbFile,
         " filtro noticias=", USE_NEWS_FILTER ? "ON" : "OFF",
         " filtro pendiente H1=", InpMaxSlopePips > 0.0 ? "ON" : "OFF",
         " (max ", DoubleToString(InpMaxSlopePips, 2), " pips/vela)");
   return INIT_SUCCEEDED;
  }

//+------------------------------------------------------------------+
//| OnDeinit                                                         |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   if(g_hEmaFast != INVALID_HANDLE) IndicatorRelease(g_hEmaFast);
   if(g_hEmaSlow != INVALID_HANDLE) IndicatorRelease(g_hEmaSlow);
   if(g_hAtrH1   != INVALID_HANDLE) IndicatorRelease(g_hAtrH1);
   if(g_hAtrD1   != INVALID_HANDLE) IndicatorRelease(g_hAtrD1);
   if(g_hAtrSL   != INVALID_HANDLE) IndicatorRelease(g_hAtrSL);   // v1.6
   if(g_hRsiH1   != INVALID_HANDLE) IndicatorRelease(g_hRsiH1);
   //--- v1.5.1: resolver senales rechazadas pendientes con el ultimo precio
   FinalizeRejectedSims();
   if(g_db != INVALID_HANDLE) DatabaseClose(g_db);
   Print("ExpertoSwingSR detenido. Razon=", reason);
  }

//+------------------------------------------------------------------+
//| Tendencia D1 con EMA 50/200 (CopyBuffer shift 1 = vela cerrada)  |
//| Devuelve: 1 alcista, -1 bajista, 0 sin tendencia clara           |
//+------------------------------------------------------------------+
int GetTrend()
  {
   double emaFast[], emaSlow[];
   ArraySetAsSeries(emaFast, true);
   ArraySetAsSeries(emaSlow, true);
   if(CopyBuffer(g_hEmaFast, 0, 1, 1, emaFast) != 1) return 0;
   if(CopyBuffer(g_hEmaSlow, 0, 1, 1, emaSlow) != 1) return 0;
   double closeD1 = iClose(_Symbol, InpTrendTF, 1);
   if(closeD1 <= 0.0) return 0;

   if(emaFast[0] > emaSlow[0] && closeD1 > emaFast[0]) return  1;
   if(emaFast[0] < emaSlow[0] && closeD1 < emaFast[0]) return -1;
   return 0;
  }

//+------------------------------------------------------------------+
//| v1.5: pendiente H1 por regresion lineal (minimos cuadrados)      |
//| sobre las ultimas InpSlopeBars velas H1 CERRADAS (shifts 1..N,   |
//| sin look-ahead: NUNCA la vela en formacion).                     |
//| Devuelve la pendiente en PIPS POR VELA (slope_precio * 10000     |
//| para EURUSD 5-digit). Positiva = subiendo, negativa = bajando.   |
//| Devuelve 0.0 si no hay datos suficientes (el filtro no bloquea). |
//+------------------------------------------------------------------+
double GetH1SlopePips()
  {
   int bars = (InpSlopeBars > 2) ? InpSlopeBars : 12;
   double closes[];
   ArraySetAsSeries(closes, true);
   //--- shifts 1..bars: solo velas CERRADAS (la 0 esta en formacion)
   if(CopyClose(_Symbol, PERIOD_H1, 1, bars, closes) != bars)
      return 0.0;

   //--- Minimos cuadrados con x = 0..bars-1 (0 = vela mas antigua).
   //--- Con ArraySetAsSeries(true), closes[bars-1] es la mas antigua.
   double sumX = 0.0, sumY = 0.0, sumXY = 0.0, sumX2 = 0.0;
   for(int i = 0; i < bars; i++)
     {
      double x = (double)i;
      double y = closes[bars - 1 - i];   // antigua -> reciente
      sumX  += x;
      sumY  += y;
      sumX2 += x * x;
      sumXY += x * y;
     }
   double denom = (double)bars * sumX2 - sumX * sumX;
   if(denom == 0.0) return 0.0;
   double slopePrice = ((double)bars * sumXY - sumX * sumY) / denom;
   return slopePrice * 10000.0;   // precio -> pips/vela (EURUSD 5-digit)
  }

//+------------------------------------------------------------------+
//| Valores EMA D1 (para auditoria en decision_inputs)               |
//+------------------------------------------------------------------+
double GetEmaFastValue()
  {
   double v[];
   ArraySetAsSeries(v, true);
   if(CopyBuffer(g_hEmaFast, 0, 1, 1, v) != 1) return 0.0;
   return v[0];
  }

double GetEmaSlowValue()
  {
   double v[];
   ArraySetAsSeries(v, true);
   if(CopyBuffer(g_hEmaSlow, 0, 1, 1, v) != 1) return 0.0;
   return v[0];
  }

//+------------------------------------------------------------------+
//| ATR H1 en pips                                                   |
//+------------------------------------------------------------------+
double GetATRH1Pips()
  {
   double atr[];
   ArraySetAsSeries(atr, true);
   if(CopyBuffer(g_hAtrH1, 0, 1, 1, atr) != 1) return 0.0;
   return ToPips(atr[0]);
  }

//+------------------------------------------------------------------+
//| v1.6: buffer del SL en precio = InpSLBufferATRMult x ATR del TF  |
//| InpSLATRTF (vela 1 cerrada, sin look-ahead). Con los defaults    |
//| (0.5, PERIOD_H1) devuelve exactamente el 0.5 x ATR H1 de v1.5.   |
//| Si el ATR no esta disponible devuelve 0.0 (el llamador decide).  |
//+------------------------------------------------------------------+
double GetSLBufferPrice()
  {
   double atr[];
   ArraySetAsSeries(atr, true);
   if(CopyBuffer(g_hAtrSL, 0, 1, 1, atr) != 1) return 0.0;
   return InpSLBufferATRMult * atr[0];
  }

//+------------------------------------------------------------------+
//| ATR H1 en precio (para poblar atr_h1 en la DB)                   |
//+------------------------------------------------------------------+
double GetATRH1Price()
  {
   double atr[];
   ArraySetAsSeries(atr, true);
   if(CopyBuffer(g_hAtrH1, 0, 1, 1, atr) != 1) return 0.0;
   return atr[0];
  }

//+------------------------------------------------------------------+
//| RSI 14 H1 (v1.1: no decide, se graba para auditoria futura)      |
//+------------------------------------------------------------------+
double GetRSIH1()
  {
   double rsi[];
   ArraySetAsSeries(rsi, true);
   if(CopyBuffer(g_hRsiH1, 0, 1, 1, rsi) != 1) return 0.0;
   return rsi[0];
  }

//+------------------------------------------------------------------+
//| Volumen de la vela 1 vs promedio de las 20 anteriores            |
//+------------------------------------------------------------------+
double GetVolumeRatio()
  {
   long volumes[];
   ArraySetAsSeries(volumes, true);
   if(CopyTickVolume(_Symbol, InpEntryTF, 1, 21, volumes) != 21) return 1.0;
   long sum = 0;
   for(int i = 1; i <= 20; i++) sum += volumes[i];
   double avg = (double)sum / 20.0;
   if(avg <= 0.0) return 1.0;
   return (double)volumes[0] / avg;
  }

//+------------------------------------------------------------------+
//| v1.3: volumen tick de la vela de senal (vela 1 H1 cerrada).      |
//| Se usa para auditar el volumen en la tabla trades (NO filtra).   |
//+------------------------------------------------------------------+
long GetSignalBarVolume()
  {
   long volumes[];
   ArraySetAsSeries(volumes, true);
   if(CopyTickVolume(_Symbol, InpEntryTF, 1, 1, volumes) != 1) return 0;
   return volumes[0];
  }

//+------------------------------------------------------------------+
//| v1.3: escanea el calendario economico de MT5 en una ventana      |
//| [now - 2 dias, now + 2 dias] y devuelve true si hay evento       |
//| relevante (NFP/CPI/FOMC, moneda USD) dentro de la ventana de     |
//| bloqueo (InpNewsBlockMin).                                       |
//|                                                                  |
//| Efectos secundarios (solo auditoria, NO cambian la decision):    |
//|  - Puebla la tabla news_events con los eventos detectados        |
//|    (DB_LogNewsEvent) cuando InpLogNewsEvents=true.               |
//|  - En el Strategy Tester el calendario no esta disponible:       |
//|    devuelve false y la tabla news_events queda vacia (OK).       |
//|  - El resultado se cachea por vela H1 para no consultar el       |
//|    calendario en cada llamada.                                   |
//+------------------------------------------------------------------+
bool HasRelevantNews()
  {
   if(g_newsScanBarTime == g_lastBarTime && g_newsScanDone)
      return g_newsEventFlag;

   g_newsScanDone = true;
   g_newsEventFlag = false;
   g_newsScanBarTime = g_lastBarTime;

   //--- En el Strategy Tester el calendario no esta disponible
   if(MQLInfoInteger(MQL_TESTER))
      return false;

   datetime now = TimeCurrent();
   MqlCalendarValue values[];
   if(CalendarValueHistory(values, now - 2*86400, now + 2*86400, NULL, NULL) <= 0)
      return false;

   for(int i = 0; i < ArraySize(values); i++)
     {
      MqlCalendarEvent event;
      if(!CalendarEventById(values[i].event_id, event)) continue;

      //--- Solo eventos de USD (moneda del par)
      MqlCalendarCountry country;
      if(!CalendarCountryById(event.country_id, country)) continue;
      if(country.currency != "USD") continue;

      string name = event.name;
      StringToUpper(name);
      bool isKeyEvent = (StringFind(name, "NFP") >= 0 ||
                         StringFind(name, "NONFARM") >= 0 ||
                         StringFind(name, "NON-FARM") >= 0 ||
                         StringFind(name, "CPI") >= 0 ||
                         StringFind(name, "FOMC") >= 0 ||
                         StringFind(name, "FEDERAL FUNDS") >= 0);
      if(!isKeyEvent) continue;

      //--- v1.3: registrar el evento en la tabla news_events (auditoria)
      if(InpLogNewsEvents && g_db != INVALID_HANDLE)
         DB_LogNewsEvent(g_db,
                         TimeToString(values[i].time, TIME_DATE|TIME_MINUTES|TIME_SECONDS),
                         country.currency,
                         EnumToString(event.importance),
                         event.name,
                         "");

      if(MathAbs((double)(values[i].time - now)) <= InpNewsBlockMin * 60)
         g_newsEventFlag = true;
     }
   return g_newsEventFlag;
  }

//+------------------------------------------------------------------+
//| Filtro de noticias NFP/CPI/FOMC (calendario integrado de MT5)    |
//| Devuelve true si hay evento bloqueante en la ventana.            |
//| v1.3: delega en HasRelevantNews() (que ademas puebla la tabla    |
//| news_events). El comportamiento de bloqueo NO cambia.            |
//| NOTA: en el Strategy Tester el calendario no esta disponible;    |
//| el filtro no bloquea en backtest (queda registrado en la DB).    |
//+------------------------------------------------------------------+
bool IsNewsBlocked()
  {
   if(!USE_NEWS_FILTER) return false;
   return HasRelevantNews();
  }

//+------------------------------------------------------------------+
//| Ventana horaria (default Londres/NY, configurable)               |
//+------------------------------------------------------------------+
bool InTimeWindow()
  {
   if(!InpUseTimeWindow) return true;
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   if(InpStartHour <= InpEndHour)
      return (dt.hour >= InpStartHour && dt.hour < InpEndHour);
   return (dt.hour >= InpStartHour || dt.hour < InpEndHour);  // ventana que cruza medianoche
  }

//+------------------------------------------------------------------+
//| Limites configurables (defaults recomendados, nunca duros)       |
//+------------------------------------------------------------------+
bool WeeklyLimitReached()
  {
   if(InpMaxTradesPerWeek <= 0 && InpWeeklyLossPct <= 0.0) return false;
   datetime weekStart = TimeCurrent() - (TimeCurrent() % 604800);
   if(InpMaxTradesPerWeek > 0 && g_db != INVALID_HANDLE &&
      DB_CountTradesSince(g_db, weekStart) >= InpMaxTradesPerWeek)
      return true;
   if(InpWeeklyLossPct > 0.0 && g_db != INVALID_HANDLE)
     {
      double loss = DB_SumProfitSince(g_db, weekStart);
      if(loss < 0.0 && MathAbs(loss) > AccountInfoDouble(ACCOUNT_BALANCE) * InpWeeklyLossPct/100.0)
         return true;
     }
   return false;
  }

bool MonthlyLimitReached()
  {
   if(InpMonthlyLossPct <= 0.0 || g_db == INVALID_HANDLE) return false;
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   dt.hour = 0; dt.min = 0; dt.sec = 0; dt.day = 1;
   datetime monthStart = StructToTime(dt);
   double loss = DB_SumProfitSince(g_db, monthStart);
   if(loss < 0.0 && MathAbs(loss) > AccountInfoDouble(ACCOUNT_BALANCE) * InpMonthlyLossPct/100.0)
      return true;
   return false;
  }

//+------------------------------------------------------------------+
//| OnTick: una decision por vela H1 cerrada (nada por tick)         |
//| v1.2: gestiona TODAS las posiciones propias en cada tick         |
//| (BE + trailing + MFE/MAE + cierre por tiempo).                   |
//+------------------------------------------------------------------+
void OnTick()
  {
   //--- Gestion de posiciones abiertas en cada tick
   ManageOpenPositions();

   //--- v1.5.1: telemetria de senales rechazadas (solo logging)
   UpdateRejectedSims();

   //--- Una evaluacion por vela H1 cerrada
   datetime barTime = iTime(_Symbol, InpEntryTF, 0);
   if(barTime == g_lastBarTime) return;
   g_lastBarTime = barTime;

   //--- v1.2: se evalua siempre; el bloqueo por posiciones se decide
   //--- dentro de EvaluateEntry (posiciones llenas vs zona ocupada)
   EvaluateEntry();
  }

//+------------------------------------------------------------------+
//| v1.2: cuantas posiciones propias hay abiertas                    |
//+------------------------------------------------------------------+
int CountOpenPositions()
  {
   int count = 0;
   for(int i = PositionsTotal()-1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
         PositionGetInteger(POSITION_MAGIC) == InpMagicNumber)
         count++;
     }
   return count;
  }

//+------------------------------------------------------------------+
//| v1.2: hay posicion propia cuya zona de entrada esta demasiado    |
//| cerca de la zona candidata (misma zona o zona contigua).         |
//| La distancia minima entre zonas es max(InpMinZoneDistPips,       |
//| 2 x semiancho de zona): 2 semianchos garantizan que las zonas    |
//| ni siquiera se toquen; 30 pips cubre el ruido tipico de          |
//| agrupacion de swings en H4 (zonas de 10-15 pips de semiancho).   |
//+------------------------------------------------------------------+
bool IsZoneOccupied(const double zonePrice)
  {
   for(int i = 0; i < g_posCount; i++)
     {
      double minDist = MathMax(InpMinZoneDistPips * PipSize(),
                               2.0 * g_pos[i].zoneHalf);
      if(MathAbs(zonePrice - g_pos[i].zonePrice) < minDist)
         return true;
     }
   return false;
  }

//+------------------------------------------------------------------+
//| Recalcula el mapa de niveles una vez por vela H4                 |
//+------------------------------------------------------------------+
void UpdateLevels()
  {
   datetime h4Time = iTime(_Symbol, InpLevelsTF, 0);
   if(h4Time == g_lastH4BarTime && g_levelCount > 0) return;
   g_lastH4BarTime = h4Time;

   double atrD1[];
   ArraySetAsSeries(atrD1, true);
   double zoneHalf = InpZoneMinPips * PipSize();
   if(CopyBuffer(g_hAtrD1, 0, 1, 1, atrD1) == 1)
      zoneHalf = MathMax(zoneHalf, InpZoneATRMult * atrD1[0]);

   g_levelCount = BuildLevels(_Symbol, InpLevelsTF, InpLookback, InpSwingK,
                              zoneHalf, InpMinTouches, InpMaxLevelAgeDays, g_levels);
  }

//+------------------------------------------------------------------+
//| Texto simple con los niveles para la DB (auditoria)              |
//| v1.1: por nivel incluye antiguedad (velas desde el primer swing) |
//| y fecha del ultimo toque.                                        |
//+------------------------------------------------------------------+
string LevelsToString()
  {
   string s = "";
   for(int i = 0; i < g_levelCount; i++)
     {
      if(i > 0) s += "; ";
      s += StringFormat("%s %.5f (%d toques, %d velas, ultimo toque %s)",
                        g_levels[i].isHigh ? "R" : "S",
                        g_levels[i].price, g_levels[i].touches, g_levels[i].ageBars,
                        g_levels[i].lastTouch > 0
                          ? TimeToString(g_levels[i].lastTouch, TIME_DATE)
                          : "n/a");
     }
   return s;
  }

//+------------------------------------------------------------------+
//| Evaluacion de entrada (se llama con vela H1 recien cerrada)      |
//| v1.2: se evalua SIEMPRE. El bloqueo por posiciones se resuelve   |
//| aqui: si hay cupo (CountOpenPositions < InpMaxPositions) y la    |
//| zona candidata esta libre (IsZoneOccupied=false) se opera; si    |
//| no, la senal se audita en rejected_signals con razon             |
//| diferenciada: 'posiciones llenas (2/2)' vs 'zona ya ocupada'.    |
//+------------------------------------------------------------------+
void EvaluateEntry()
  {
   UpdateLevels();

   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double spreadPips = ToPips(ask - bid);
   double atrPips = GetATRH1Pips();
   int trend = GetTrend();

   //--- v1.5: pendiente H1 (pips/vela, velas cerradas 1..N). Se calcula
   //--- SIEMPRE para auditoria; el FILTRO (rechazo por chasing) se
   //--- aplica en TryOpen, alineado con la direccion de la senal.
   double slopeH1Pips = GetH1SlopePips();

   string signal = "NINGUNA";
   string decision = "ESPERAR";
   string reason = "";
   double close1 = iClose(_Symbol, InpEntryTF, 1);

   //--- v1.1: estado de cada filtro (1 = PASO, 0 = bloqueo)
   int fTendencia = (trend != 0) ? 1 : 0;
   int fSpread    = (spreadPips <= InpMaxSpreadPips) ? 1 : 0;
   int fAtr       = (atrPips >= InpMinATRPips) ? 1 : 0;
   int fHorario   = InTimeWindow() ? 1 : 0;
   //--- v1.3: noticia relevante en la ventana de bloqueo (se registra
   //--- SIEMPRE en news_event, aunque el filtro este apagado)
   bool newsEvent = HasRelevantNews();
   int fNoticias  = (newsEvent && USE_NEWS_FILTER) ? 0 : 1;
   int fLimites   = (WeeklyLimitReached() || MonthlyLimitReached()) ? 0 : 1;

   //--- v1.2: f_posicion_abierta=0 solo si el bloqueo es por cupo lleno;
   //--- si hay cupo pero la zona esta ocupada, el filtro pasa (=1) y la
   //--- razon queda en rejected_signals para auditar la regla de zonas.
   int openCount = CountOpenPositions();
   bool positionsFull = (openCount >= InpMaxPositions);
   int fPosAbierta = positionsFull ? 0 : 1;

   //--- v1.1: distancia al nivel mas cercano (arriba o abajo) en pips
   int idxAbove = NearestLevelAbove(g_levels, g_levelCount, close1);
   int idxBelow = NearestLevelBelow(g_levels, g_levelCount, close1);
   double distAbove = (idxAbove >= 0) ? ToPips(g_levels[idxAbove].price - close1) : DBL_MAX;
   double distBelow = (idxBelow >= 0) ? ToPips(close1 - g_levels[idxBelow].price) : DBL_MAX;
   double distNivelPips = MathMin(distAbove, distBelow);
   if(distNivelPips >= DBL_MAX) distNivelPips = 0.0;
   int fDistNivel = (distNivelPips > 0.0) ? 1 : 0;

   //--- v1.1: datos de volumen y RSI para la auditoria
   long tickVolume = 0;
   double volRatio = GetVolumeRatio();
   long volumes[];
   ArraySetAsSeries(volumes, true);
   if(CopyTickVolume(_Symbol, InpEntryTF, 1, 1, volumes) == 1)
      tickVolume = volumes[0];
   double rsiH1 = GetRSIH1();

   //--- v1.1: condiciones de mercado (datos) vs permiso de operar (estado)
   bool marketOk = (trend != 0 && spreadPips <= InpMaxSpreadPips &&
                    atrPips >= InpMinATRPips && InTimeWindow());
   bool canTrade = marketOk && !newsEvent && !WeeklyLimitReached() &&
                   !MonthlyLimitReached() && !positionsFull;

   //--- Motivo del bloqueo (se registra en decision_inputs); los setups se
   //--- evaluan aparte para auditar senales bloqueadas en rejected_signals
   if(trend == 0)
     { reason = "sin tendencia clara D1"; }
   else if(spreadPips > InpMaxSpreadPips)
     { reason = StringFormat("spread %.1f > %.1f pips", spreadPips, InpMaxSpreadPips); }
   else if(atrPips < InpMinATRPips)
     { reason = StringFormat("ATR H1 %.1f < %.1f pips (mercado muerto)", atrPips, InpMinATRPips); }
   else if(!InTimeWindow())
     { reason = "fuera de ventana horaria"; }
   else if(newsEvent && USE_NEWS_FILTER)
     { reason = "noticia NFP/CPI/FOMC en ventana de bloqueo"; }
   else if(WeeklyLimitReached())
     { reason = "limite semanal de operaciones alcanzado (configurable)"; }
   else if(MonthlyLimitReached())
     { reason = "limite mensual de perdida alcanzado (configurable)"; }
   else if(positionsFull)
     { reason = StringFormat("posiciones llenas (%d/%d)", openCount, InpMaxPositions); }

   if(marketOk)
     {
      //--- Datos de las dos ultimas velas H1 cerradas
      double close2 = iClose(_Symbol, InpEntryTF, 2);
      double high1  = iHigh(_Symbol, InpEntryTF, 1);
      double low1   = iLow(_Symbol, InpEntryTF, 1);

      //--- SETUP 1: REBOTE a favor de tendencia
      //    Tendencia alcista: la vela toca la zona de SOPORTE alineada,
      //    no cierra al otro lado, y cierra por encima de la zona
      //    (rechazo confirmado por cierre, no por mecha).
      if(InpEnableBounce && trend == 1 && idxBelow >= 0)
        {
         SLevel lvl = g_levels[idxBelow];
         bool touched   = (low1 <= lvl.price + lvl.halfWidth);
         bool closedIn  = (close1 > lvl.price - lvl.halfWidth);
         bool confirmed = (close1 > lvl.price + lvl.halfWidth);
         if(touched && closedIn && confirmed)
           {
            signal = "REBOTE_ALCISTA";
            //--- v1.5: sin gating de consenso; TryOpen aplica el filtro
            //--- de pendiente H1 (anti-chasing) alineado con la direccion
            if(canTrade)
               TryOpen(ORDER_TYPE_BUY, "REBOTE", lvl, atrPips, volRatio, slopeH1Pips, decision, reason);
           }
        }
      if(signal == "NINGUNA" && InpEnableBounce && trend == -1 && idxAbove >= 0)
        {
         SLevel lvl = g_levels[idxAbove];
         bool touched   = (high1 >= lvl.price - lvl.halfWidth);
         bool closedIn  = (close1 < lvl.price + lvl.halfWidth);
         bool confirmed = (close1 < lvl.price - lvl.halfWidth);
         if(touched && closedIn && confirmed)
           {
            signal = "REBOTE_BAJISTA";
            //--- v1.5: sin gating de consenso; TryOpen aplica el filtro
            //--- de pendiente H1 (anti-chasing) alineado con la direccion
            if(canTrade)
               TryOpen(ORDER_TYPE_SELL, "REBOTE", lvl, atrPips, volRatio, slopeH1Pips, decision, reason);
           }
        }

      //--- SETUP 2: FALSA RUPTURA (criterio mejorado del dueno)
      //    a) La vela 2 CERRO fuera de la zona (ruptura por cierre, no mecha)
      //    b) La vela 1 REENTRA y cierra dentro de la zona (ruptura fallida)
      //    c) Volumen de la vela de ruptura < 1.5x promedio 20 (sin conviccion)
      //    d) Retesteo: la vela 1 toca la zona al reentrar
      if(signal == "NINGUNA" && InpEnableFakeout)
        {
         //--- Falsa ruptura ALCISTA fallida -> VENTA (contra la ruptura)
         int idxR = NearestLevelAbove(g_levels, g_levelCount, close2);
         if(idxR >= 0)
           {
            SLevel lvl = g_levels[idxR];
            bool brokeOut  = (close2 > lvl.price + lvl.halfWidth);
            bool reentered = (close1 < lvl.price + lvl.halfWidth &&
                              close1 > lvl.price - lvl.halfWidth);
            bool retested  = (high1 >= lvl.price - lvl.halfWidth);
            bool lowVolume = (volRatio < InpVolAvgMult);
            if(brokeOut && reentered && retested && lowVolume)
              {
               signal = "FAKEOUT_BAJISTA";
               //--- v1.5: sin gating de consenso; filtro pendiente en TryOpen
               if(canTrade)
                  TryOpen(ORDER_TYPE_SELL, "FAKEOUT", lvl, atrPips, volRatio, slopeH1Pips, decision, reason);
              }
           }
         //--- Falsa ruptura BAJISTA fallida -> COMPRA
         if(signal == "NINGUNA")
           {
            int idxS = NearestLevelBelow(g_levels, g_levelCount, close2);
            if(idxS >= 0)
              {
               SLevel lvl = g_levels[idxS];
               bool brokeOut  = (close2 < lvl.price - lvl.halfWidth);
               bool reentered = (close1 < lvl.price + lvl.halfWidth &&
                                 close1 > lvl.price - lvl.halfWidth);
               bool retested  = (low1 <= lvl.price + lvl.halfWidth);
               bool lowVolume = (volRatio < InpVolAvgMult);
               if(brokeOut && reentered && retested && lowVolume)
                 {
                  signal = "FAKEOUT_ALCISTA";
                  //--- v1.5: sin gating de consenso; filtro pendiente en TryOpen
                  if(canTrade)
                     TryOpen(ORDER_TYPE_BUY, "FAKEOUT", lvl, atrPips, volRatio, slopeH1Pips, decision, reason);
                 }
              }
           }
        }
     }

   //--- v1.1: senal detectada pero bloqueada -> auditar en rejected_signals
   //--- (posicion abierta, o TryOpen rechazo la orden por filtro/costo/broker)
   //--- v1.5: si la razon quedo vacia, el unico bloqueo fue el filtro de
   //--- pendiente H1 (chasing) aplicado dentro de TryOpen.
   if(signal != "NINGUNA" && decision != "ABRIR_COMPRA" && decision != "ABRIR_VENTA")
     {
      if(reason == "")
         reason = StringFormat("chasing: pendiente H1 %+.2f pips/vela > %.2f",
                               slopeH1Pips, InpMaxSlopePips);
      if(InpDbEnabled && g_db != INVALID_HANDLE)
        {
         double lvlPrice = 0.0;
         if(idxAbove >= 0 && idxBelow >= 0)
            lvlPrice = (distAbove <= distBelow) ? g_levels[idxAbove].price : g_levels[idxBelow].price;
         else if(idxAbove >= 0) lvlPrice = g_levels[idxAbove].price;
         else if(idxBelow >= 0) lvlPrice = g_levels[idxBelow].price;
         long rejRowId = DB_LogRejectedSignal(g_db, TimeToString(TimeCurrent(), TIME_DATE|TIME_MINUTES|TIME_SECONDS),
                                              signal, lvlPrice, distNivelPips, reason);
         //--- v1.5.1: registrar la operacion hipotetica para simular
         //--- would_have_profit con precios reales (solo telemetria).
         //--- Se reconstruye la direccion y el nivel EXACTOS que uso el
         //--- setup: REBOTE/FAKEOUT alcista -> BUY sobre el soporte
         //--- (idxBelow); bajista -> SELL sobre la resistencia (idxAbove).
         if(rejRowId >= 0)
           {
            ENUM_ORDER_TYPE rejType = ORDER_TYPE_BUY;
            int rejIdx = idxBelow;
            if(signal == "REBOTE_BAJISTA" || signal == "FAKEOUT_BAJISTA")
              {
               rejType = ORDER_TYPE_SELL;
               rejIdx = idxAbove;
              }
            if(rejIdx >= 0)
              {
               TrackRejectedCandidate(rejType, g_levels[rejIdx], atrPips);
               if(g_rejSimCount > 0)
                  g_rejSim[g_rejSimCount - 1].rowId = rejRowId;
              }
           }
        }
     }

   //--- Auditoria SIEMPRE en decision_inputs (con o sin senal)
   if(InpDbEnabled && g_db != INVALID_HANDLE)
     {
      //--- v1.5: si hubo senal, se registra la pendiente ALINEADA con la
      //--- direccion (BUY: +slope, SELL: -slope), igual que en el filtro;
      //--- sin senal, la pendiente cruda.
      double slopeParaLog = slopeH1Pips;
      if(signal == "REBOTE_ALCISTA" || signal == "FAKEOUT_ALCISTA")
         slopeParaLog = slopeH1Pips;
      else if(signal == "REBOTE_BAJISTA" || signal == "FAKEOUT_BAJISTA")
         slopeParaLog = -slopeH1Pips;
      DB_LogDecision(g_db, TimeToString(TimeCurrent(), TIME_DATE|TIME_MINUTES|TIME_SECONDS),
                     _Symbol, EnumToString(InpEntryTF), close1, bid, ask, spreadPips,
                     trend == 1 ? "ALCISTA" : (trend == -1 ? "BAJISTA" : "SIN_TENDENCIA"),
                     GetEmaFastValue(), GetEmaSlowValue(), GetATRH1Price(), atrPips,
                     distNivelPips, tickVolume, volRatio, rsiH1, LevelsToString(),
                     signal, fHorario, fAtr, fSpread, fTendencia, fDistNivel, fPosAbierta,
                     newsEvent ? 1 : 0,
                     slopeParaLog,
                     decision, reason);
     }
  }

//+------------------------------------------------------------------+
//| Intenta abrir la operacion con SL estructural y TP por R:R       |
//| Los parametros decision/reason se actualizan por referencia      |
//| para quedar auditados en decision_inputs.                        |
//| v1.2: si ya hay posiciones abiertas, exige zona de nivel         |
//| DIFERENTE (IsZoneOccupied); nunca 2 posiciones en el mismo       |
//| nivel/zona. La razon queda para rejected_signals.                |
//| v1.5: FILTRO PENDIENTE H1 (anti-chasing). slopeH1Pips es la      |
//| pendiente cruda (pips/vela); se alinea con la direccion del      |
//| trade (BUY: +slope, SELL: -slope) y se rechaza si supera         |
//| InpMaxSlopePips: el setup es rebote en zona S/R; si el precio    |
//| llega con impulso a favor atraviesa la zona en vez de rebotar.   |
//+------------------------------------------------------------------+
void TryOpen(const ENUM_ORDER_TYPE orderType, const string setup, const SLevel &lvl,
             const double atrPips, const double volRatio, const double slopeH1Pips,
             string &decision, string &reason)
  {
   //--- v1.5: filtro de pendiente H1 alineado con la direccion.
   //--- BUY persigue impulso alcista (slope positivo es malo);
   //--- SELL persigue impulso bajista (slope negativo es malo).
   double slopeAlineado = (orderType == ORDER_TYPE_BUY) ? slopeH1Pips : -slopeH1Pips;
   if(InpMaxSlopePips > 0.0 && slopeAlineado > InpMaxSlopePips)
     {
      reason = StringFormat("chasing: pendiente H1 %+.2f pips/vela > %.2f",
                            slopeAlineado, InpMaxSlopePips);
      return;
     }

   //--- v1.2: regla de zona diferente (solo aplica si ya hay posiciones)
   if(g_posCount > 0 && IsZoneOccupied(lvl.price))
     {
      reason = StringFormat("zona ya ocupada por posicion abierta (zona %.5f)", lvl.price);
      return;
     }

   double point = _Point;
   //--- v1.6: buffer del SL parametrico (mult x ATR del TF elegido).
   //--- Defaults (0.5, H1) = el 0.5 x ATR H1 de v1.5.1. Si el ATR del
   //--- TF elegido no esta disponible, fallback al ATR H1 de la senal.
   double buffer = GetSLBufferPrice();
   if(buffer <= 0.0)
      buffer = InpSLBufferATRMult * atrPips * PipSize();

   double entry, sl, tp;
   if(orderType == ORDER_TYPE_BUY)
     {
      entry = SymbolInfoDouble(_Symbol, SYMBOL_ASK);   // compra al ASK (bug viejo corregido)
      sl    = lvl.price - lvl.halfWidth - buffer;
      tp    = entry + InpMinRR * (entry - sl);
     }
   else
     {
      entry = SymbolInfoDouble(_Symbol, SYMBOL_BID);   // venta al BID
      sl    = lvl.price + lvl.halfWidth + buffer;
      tp    = entry - (sl - entry) * InpMinRR;
     }

   //--- Validaciones de distancia minima del broker
   double stopsLevel = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * point;
   if(MathAbs(entry - sl) < stopsLevel || MathAbs(tp - entry) < stopsLevel)
     {
      reason = "SL/TP dentro del stops level del broker";
      return;
     }

   //--- R:R real y filtro de costo minimo (comision+spread+swap)
   double slPips = ToPips(MathAbs(entry - sl));
   double tpPips = ToPips(MathAbs(tp - entry));
   double rr     = tpPips / slPips;
   if(rr < InpMinRR)
     {
      reason = StringFormat("R:R %.2f < minimo %.2f", rr, InpMinRR);
      return;
     }

   //--- v1.1 sizing dinamico: lote fijo si InpUseFixedLot y InpFixedLot > 0;
   //--- si no, lote calculado para arriesgar InpRiskPercent % del equity
   //--- segun la distancia al SL (CalcLotByRisk).
   double lots = (InpUseFixedLot && InpFixedLot > 0.0)
                 ? InpFixedLot
                 : CalcLotByRisk(MathAbs(entry - sl));
   if(lots <= 0.0)
     {
      reason = "lote calculado invalido";
      return;
     }

   double cost = EstimateTradeCost(lots);
   double tpValue = tpPips * PipValuePerLot() * lots;
   if(cost <= 0.0 || tpPips * PipValuePerLot() * lots < InpMinCostRatio * cost)
     {
      reason = StringFormat("TP $%.2f < %.0f x costo estimado $%.2f",
                            tpValue, InpMinCostRatio, cost);
      return;
     }

   //--- Envio de la orden (SL/TP en la orden, nunca solo mental)
   sl = NormalizeDouble(sl, _Digits);
   tp = NormalizeDouble(tp, _Digits);
   bool sent = (orderType == ORDER_TYPE_BUY)
               ? g_trade.Buy(lots, _Symbol, 0.0, sl, tp, "SwingSR " + setup)
               : g_trade.Sell(lots, _Symbol, 0.0, sl, tp, "SwingSR " + setup);
   if(!sent || g_trade.ResultRetcode() != TRADE_RETCODE_DONE)
     {
      reason = StringFormat("orden rechazada: %d %s", g_trade.ResultRetcode(),
                            g_trade.ResultRetcodeDescription());
      return;
     }

   //--- Exito: registrar en la tabla trades y en el estado de posiciones
   ArrayResize(g_pos, g_posCount + 1);
   g_pos[g_posCount].ticket     = g_trade.ResultOrder();
   g_pos[g_posCount].rowId      = -1;
   g_pos[g_posCount].slDist     = MathAbs(entry - sl);
   g_pos[g_posCount].zonePrice  = lvl.price;
   g_pos[g_posCount].zoneHalf   = lvl.halfWidth;
   g_pos[g_posCount].beDone     = false;
   g_pos[g_posCount].trailDone  = false;
   g_pos[g_posCount].mfePips    = 0.0;
   g_pos[g_posCount].maePips    = 0.0;
   if(InpDbEnabled && g_db != INVALID_HANDLE)
      g_pos[g_posCount].rowId = DB_LogTradeOpen(g_db, g_pos[g_posCount].ticket, _Symbol,
                                                orderType == ORDER_TYPE_BUY ? "BUY" : "SELL",
                                                setup, lots, entry, sl, tp, slPips, tpPips, rr,
                                                GetSignalBarVolume(), GetVolumeRatio(),
                                                HasRelevantNews() ? 1 : 0,
                                                TimeToString(TimeCurrent(), TIME_DATE|TIME_MINUTES|TIME_SECONDS));
   g_posCount++;
   decision = (orderType == ORDER_TYPE_BUY) ? "ABRIR_COMPRA" : "ABRIR_VENTA";
   reason   = StringFormat("%s en zona %.5f, SL %.1f pips, TP %.1f pips, R:R %.2f",
                           setup, lvl.price, slPips, tpPips, rr);
  }

//+------------------------------------------------------------------+
//| Gestion de TODAS las posiciones abiertas (v1.2): MFE/MAE,        |
//| breakeven, trailing y cierre por tiempo.                         |
//|                                                                  |
//| COMPORTAMIENTO EXACTO DEL BREAKEVEN (InpUseBreakeven=true):      |
//|  - Cuando el profit de la posicion alcanza                       |
//|    InpBreakevenAtR x R (R = distancia SL inicial en pips),       |
//|    el SL se mueve a entrada + costos (comision ida y vuelta      |
//|    + swap estimado; equivale a entrada + ~1 pip para cubrir      |
//|    costos). Se hace UNA sola vez por posicion (beDone).          |
//|                                                                  |
//| COMPORTAMIENTO EXACTO DEL TRAILING (InpUseTrailing=true):        |
//|  - Solo actua DESPUES del breakeven (nunca antes).               |
//|  - Cuando el profit alcanza InpTrailingStartR x R, el SL se      |
//|    arrastra a (precio actual - InpTrailingStepR x R) para BUY    |
//|    (simetrico: precio + step x R para SELL).                     |
//|  - SOLO se mueve a favor: un nuevo SL solo se aplica si es       |
//|    mejor (mas alto en BUY, mas bajo en SELL) que el SL actual.   |
//|    Nunca se mueve en contra ni se aleja del precio.              |
//|  - El TP no se toca.                                             |
//+------------------------------------------------------------------+
void ManageOpenPositions()
  {
   if(g_posCount == 0) return;

   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);

   for(int i = g_posCount - 1; i >= 0; i--)
     {
      if(!PositionSelectByTicket(g_pos[i].ticket))
        {
         //--- La posicion ya no existe: fue cerrada por SL/TP/manual
         OnPositionClosedExternally(i);
         continue;
        }

      long   type  = PositionGetInteger(POSITION_TYPE);
      double entry = PositionGetDouble(POSITION_PRICE_OPEN);
      double lots  = PositionGetDouble(POSITION_VOLUME);
      double curSL = PositionGetDouble(POSITION_SL);
      double curTP = PositionGetDouble(POSITION_TP);

      //--- v1.1: excursiones maximas a favor (MFE) y en contra (MAE) en pips.
      //--- Se actualizan en cada tick y se persisten en la DB (tabla trades).
      double mfe = (type == POSITION_TYPE_BUY) ? ToPips(bid - entry) : ToPips(entry - ask);
      double mae = (type == POSITION_TYPE_BUY) ? ToPips(entry - ask) : ToPips(bid - entry);
      if(mfe > g_pos[i].mfePips) g_pos[i].mfePips = mfe;
      if(mae > g_pos[i].maePips) g_pos[i].maePips = mae;
      if(InpDbEnabled && g_db != INVALID_HANDLE && g_pos[i].rowId >= 0 &&
         (g_pos[i].mfePips > 0.0 || g_pos[i].maePips > 0.0))
         DB_UpdateTradeExcursion(g_db, g_pos[i].rowId, g_pos[i].mfePips, g_pos[i].maePips);

      if(g_pos[i].slDist <= 0.0) continue;
      double progress = (type == POSITION_TYPE_BUY) ? (bid - entry) : (entry - ask);

      //--- 1) Breakeven: SL a entrada + costos (una sola vez por posicion)
      //---    v1.6: InpBreakevenAtR <= 0 tambien desactiva (guarda extra;
      //---    el INI de la prueba usa InpUseBreakeven=false)
      if(InpUseBreakeven && InpBreakevenAtR > 0.0 && !g_pos[i].beDone &&
         progress >= InpBreakevenAtR * g_pos[i].slDist)
        {
         double costPerLot = InpCommissionPerLot * 2.0 +
                             MathMin(MathAbs(SymbolInfoDouble(_Symbol, SYMBOL_SWAP_LONG)),
                                     MathAbs(SymbolInfoDouble(_Symbol, SYMBOL_SWAP_SHORT))) * InpSwapNights;
         double beOffset = costPerLot * lots / (PipValuePerLot() * lots) * PipSize(); // en precio
         double newSL = (type == POSITION_TYPE_BUY) ? entry + beOffset : entry - beOffset;
         newSL = NormalizeDouble(newSL, _Digits);
         bool slOk = (type == POSITION_TYPE_BUY) ? (newSL < bid) : (newSL > ask);
         if(slOk && g_trade.PositionModify(g_pos[i].ticket, newSL, curTP))
           {
            g_pos[i].beDone = true;
            if(InpDbEnabled && g_db != INVALID_HANDLE && g_pos[i].rowId >= 0)
               DB_MarkBreakeven(g_db, g_pos[i].rowId);
           }
        }

      //--- 2) Trailing: solo tras el breakeven, SOLO a favor, nunca en contra
      //---    v1.6: InpTrailingStartR <= 0 tambien desactiva (guarda extra;
      //---    el INI de la prueba usa InpUseTrailing=false)
      if(InpUseTrailing && InpTrailingStartR > 0.0 && g_pos[i].beDone &&
         progress >= InpTrailingStartR * g_pos[i].slDist)
        {
         double trailDist = InpTrailingStepR * g_pos[i].slDist;
         double newSL = (type == POSITION_TYPE_BUY)
                        ? bid - trailDist          // BUY: SL a step x R bajo el precio
                        : ask + trailDist;         // SELL: SL a step x R sobre el precio
         newSL = NormalizeDouble(newSL, _Digits);
         //--- Solo a favor: el nuevo SL debe mejorar el actual
         bool improves = (curSL == 0.0) ||
                         (type == POSITION_TYPE_BUY  && newSL > curSL) ||
                         (type == POSITION_TYPE_SELL && newSL < curSL);
         bool slOk = (type == POSITION_TYPE_BUY) ? (newSL < bid) : (newSL > ask);
         if(improves && slOk &&
            g_trade.PositionModify(g_pos[i].ticket, newSL, curTP))
           {
            if(!g_pos[i].trailDone)
              {
               g_pos[i].trailDone = true;
               if(InpDbEnabled && g_db != INVALID_HANDLE && g_pos[i].rowId >= 0)
                  DB_MarkTrailing(g_db, g_pos[i].rowId);
              }
           }
        }

      //--- 3) v1.6: time-stop condicional — si la posicion lleva abierta
      //---    mas de InpTimeStopHours horas y NO esta en ganancia (el
      //---    precio no supero la entrada; con InpTimeStopMinR>0 se exige
      //---    haber superado N x R), se cierra a mercado. 0 = desactivado.
      if(InpTimeStopHours > 0)
        {
         datetime tsOpenTime = (datetime)PositionGetInteger(POSITION_TIME);
         if(TimeCurrent() - tsOpenTime >= (datetime)(InpTimeStopHours * 3600))
           {
            //--- ganancia requerida para NO cerrar: 0 = solo superar entrada
            double minGain = InpTimeStopMinR * g_pos[i].slDist;
            bool inProfit  = (progress > minGain);
            if(!inProfit)
              {
               if(g_trade.PositionClose(g_pos[i].ticket))
                  OnPositionClosedExternally(i);
               continue;
              }
           }
        }

      //--- 4) Cierre por tiempo maximo (facilita backtest; 0 = sin limite)
      if(InpMaxHoldHours > 0)
        {
         datetime openTime = (datetime)PositionGetInteger(POSITION_TIME);
         if(TimeCurrent() - openTime >= (datetime)(InpMaxHoldHours * 3600))
           {
            if(g_trade.PositionClose(g_pos[i].ticket))
               OnPositionClosedExternally(i);
           }
        }
     }
  }

//+------------------------------------------------------------------+
//| La posicion index se cerro (SL/TP/manual/tiempo): auditar en DB  |
//+------------------------------------------------------------------+
void OnPositionClosedExternally(const int index)
  {
   if(index < 0 || index >= g_posCount) return;
   ulong ticket = g_pos[index].ticket;

   //--- Recuperar el deal de cierre desde el historial
   double exitPrice = 0.0, commission = 0.0, swap = 0.0, profit = 0.0;
   string closeReason = "DESCONOCIDO";
   datetime closeTime = TimeCurrent();

   if(HistorySelectByPosition((long)ticket))
     {
      int deals = HistoryDealsTotal();
      for(int i = 0; i < deals; i++)
        {
         ulong dealTicket = HistoryDealGetTicket(i);
         if(dealTicket == 0) continue;
         if(HistoryDealGetInteger(dealTicket, DEAL_ENTRY) == DEAL_ENTRY_OUT)
           {
            exitPrice  = HistoryDealGetDouble(dealTicket, DEAL_PRICE);
            commission = HistoryDealGetDouble(dealTicket, DEAL_COMMISSION);
            swap       = HistoryDealGetDouble(dealTicket, DEAL_SWAP);
            profit     = HistoryDealGetDouble(dealTicket, DEAL_PROFIT);
            closeTime  = (datetime)HistoryDealGetInteger(dealTicket, DEAL_TIME);
            long dealReason = HistoryDealGetInteger(dealTicket, DEAL_REASON);
            if(dealReason == DEAL_REASON_TP)       closeReason = "TP";
            else if(dealReason == DEAL_REASON_SL)  closeReason = "SL";
            else if(dealReason == DEAL_REASON_CLIENT) closeReason = "MANUAL";
            else if(dealReason == DEAL_REASON_EXPERT) closeReason = "EA_TIEMPO";
            break;
           }
        }
     }

   if(InpDbEnabled && g_db != INVALID_HANDLE && g_pos[index].rowId >= 0)
      DB_LogTradeClose(g_db, g_pos[index].rowId, exitPrice, commission, swap, profit,
                       closeReason, TimeToString(closeTime, TIME_DATE|TIME_MINUTES|TIME_SECONDS),
                       AccountInfoDouble(ACCOUNT_BALANCE));

   //--- Compactar el array de posiciones (orden estable)
   for(int j = index; j < g_posCount - 1; j++)
      g_pos[j] = g_pos[j+1];
   g_posCount--;
   ArrayResize(g_pos, g_posCount);
  }

//+------------------------------------------------------------------+
//| v1.5.1 TELEMETRIA (solo logging, no afecta trading):             |
//| Registra la operacion HIPOTETICA de una senal rechazada con los  |
//| mismos parametros que habria usado TryOpen (entry al ask/bid,    |
//| SL estructural con buffer 0.5xATR, TP por R:R, lotes por riesgo  |
//| o fijo). Se guarda en memoria y se simula con precios reales;    |
//| el profit se escribe en rejected_signals.would_have_profit.      |
//| NOTA: replica la matematica de TryOpen PERO sin sus filtros      |
//| (stops level, R:R minimo, costo minimo): si TryOpen habria       |
//| rechazado por esos filtros, la senal ya queda registrada con su  |
//| razon y la simulacion muestra igualmente que habria pasado.      |
//+------------------------------------------------------------------+
void TrackRejectedCandidate(const ENUM_ORDER_TYPE orderType, const SLevel &lvl,
                            const double atrPips)
  {
   //--- v1.6: mismo buffer parametrico que TryOpen (mult x ATR del TF
   //--- InpSLATRTF); fallback al ATR H1 de la senal si no disponible.
   double buffer = GetSLBufferPrice();
   if(buffer <= 0.0)
      buffer = InpSLBufferATRMult * atrPips * PipSize();

   double entry, sl, tp;
   if(orderType == ORDER_TYPE_BUY)
     {
      entry = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
      sl    = lvl.price - lvl.halfWidth - buffer;
      tp    = entry + InpMinRR * (entry - sl);
     }
   else
     {
      entry = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      sl    = lvl.price + lvl.halfWidth + buffer;
      tp    = entry - (sl - entry) * InpMinRR;
     }

   //--- mismo sizing que TryOpen (fijo o por riesgo %)
   double lots = (InpUseFixedLot && InpFixedLot > 0.0)
                 ? InpFixedLot
                 : CalcLotByRisk(MathAbs(entry - sl));
   if(lots <= 0.0) return;   // sin lotes no hay profit que simular

   ArrayResize(g_rejSim, g_rejSimCount + 1);
   g_rejSim[g_rejSimCount].rowId      = -1;
   g_rejSim[g_rejSimCount].signalTime = TimeCurrent();
   g_rejSim[g_rejSimCount].isBuy      = (orderType == ORDER_TYPE_BUY);
   g_rejSim[g_rejSimCount].entry      = entry;
   g_rejSim[g_rejSimCount].sl         = sl;
   g_rejSim[g_rejSimCount].tp         = tp;
   g_rejSim[g_rejSimCount].lots       = lots;
   g_rejSim[g_rejSimCount].slDist     = MathAbs(entry - sl);
   g_rejSimCount++;
  }

//+------------------------------------------------------------------+
//| v1.5.1: profit monetario de la operacion hipotetica al precio    |
//| 'exitPrice' (misma formula que usa el EA para trades reales:     |
//| pips x valor del pip x lotes; el signo sale de la direccion).    |
//+------------------------------------------------------------------+
double HypotheticalProfit(const SRejectedSim &sim, const double exitPrice)
  {
   double pips = (sim.isBuy) ? ToPips(exitPrice - sim.entry)
                             : ToPips(sim.entry - exitPrice);
   return pips * PipValuePerLot() * sim.lots;
  }

//+------------------------------------------------------------------+
//| v1.5.1: resuelve las senales rechazadas pendientes recorriendo   |
//| velas M1 reales desde la ultima vez: si en una vela se tocan SL  |
//| y TP, gana el SL (criterio conservador, igual que un broker no   |
//| puede garantizar cual toco primero); si solo se toca uno, ese    |
//| cierra la simulacion. Al cerrar, escribe would_have_profit en    |
//| la DB y compacta el array.                                       |
//+------------------------------------------------------------------+
void UpdateRejectedSims()
  {
   if(g_rejSimCount == 0) return;
   if(g_db == INVALID_HANDLE || !InpDbEnabled) return;

   for(int i = g_rejSimCount - 1; i >= 0; i--)
     {
      //--- velas M1 desde la senal (o desde el ultimo avance) hasta ahora
      datetime from = (g_rejSim[i].signalTime > 0) ? g_rejSim[i].signalTime : iTime(_Symbol, PERIOD_M1, 0);
      int bars = CopyRates(_Symbol, PERIOD_M1, from, iTime(_Symbol, PERIOD_M1, 0), g_rejRates);
      if(bars <= 0) continue;
      ArraySetAsSeries(g_rejRates, false);   // orden cronologico

      bool resolved = false;
      for(int b = 0; b < bars && !resolved; b++)
        {
         double hi = g_rejRates[b].high;
         double lo = g_rejRates[b].low;
         bool hitSL = (g_rejSim[i].isBuy) ? (lo <= g_rejSim[i].sl) : (hi >= g_rejSim[i].sl);
         bool hitTP = (g_rejSim[i].isBuy) ? (hi >= g_rejSim[i].tp) : (lo <= g_rejSim[i].tp);
         if(hitSL && hitTP)
           {
            //--- ambiguo en la misma vela M1: se asume SL (conservador)
            resolved = true;
            FinishRejectedSim(i, HypotheticalProfit(g_rejSim[i], g_rejSim[i].sl));
           }
         else if(hitSL)
           {
            resolved = true;
            FinishRejectedSim(i, HypotheticalProfit(g_rejSim[i], g_rejSim[i].sl));
           }
         else if(hitTP)
           {
            resolved = true;
            FinishRejectedSim(i, HypotheticalProfit(g_rejSim[i], g_rejSim[i].tp));
           }
        }

      if(!resolved)
        {
         //--- avanza el reloj de la simulacion para no reescanear velas;
         //--- si la ultima vela M1 aun se esta formando, se reescanea
         //--- (su high/low puede seguir creciendo hasta cerrar)
         datetime lastBar = g_rejRates[bars-1].time;
         g_rejSim[i].signalTime = (lastBar + 60 > TimeCurrent()) ? lastBar : lastBar + 60;
        }
     }
  }

//+------------------------------------------------------------------+
//| v1.5.1: cierra una simulacion pendiente: escribe would_have_     |
//| profit en la DB y elimina la entrada del array (orden estable).  |
//+------------------------------------------------------------------+
void FinishRejectedSim(const int index, const double wouldHaveProfit)
  {
   if(index < 0 || index >= g_rejSimCount) return;
   if(g_rejSim[index].rowId >= 0)
      DB_UpdateRejectedProfit(g_db, g_rejSim[index].rowId, wouldHaveProfit);
   for(int j = index; j < g_rejSimCount - 1; j++)
      g_rejSim[j] = g_rejSim[j+1];
   g_rejSimCount--;
   ArrayResize(g_rejSim, g_rejSimCount);
  }

//+------------------------------------------------------------------+
//| v1.5.1: al terminar (fin de backtest o desconexion), las senales |
//| sin resolver se cierran al ultimo precio disponible.             |
//+------------------------------------------------------------------+
void FinalizeRejectedSims()
  {
   if(g_rejSimCount == 0) return;
   double lastBid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   for(int i = g_rejSimCount - 1; i >= 0; i--)
      FinishRejectedSim(i, HypotheticalProfit(g_rejSim[i], lastBid));
  }
//+------------------------------------------------------------------+
