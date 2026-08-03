//+------------------------------------------------------------------+
//|                                        Expert_EURUSD_Advanced.mq5 |
//|                                  Copyright 2026, Miguel Ángel Vargas |
//|                              Advanced EUR/USD Trading System v1.0 |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, Miguel Ángel Vargas"
#property link      "Advanced EUR/USD Trading System"
#property version   "1.00"
#property description "Advanced EUR/USD Trading System with Dual Models"

//--- Inclusiones de librerías personalizadas
#include <CAdvancedRiskManager.mqh>
#include <CMultiTimeframeEngine.mqh>
#include <CTradeLogger.mqh>
#include <CDynamicAnalysisEngine.mqh>

//--- Inputs del usuario
input group "🎯 SELECCIÓN DE MODELO"
input bool UseModel1 = true;                        // true=Classic Trend, false=Advanced Trend (Cambiado a true para probar tu base)
input string ModelDescription = "Model 1: Classic EMA+ADX+RSI | Model 2: Advanced Ichimoku+Hull";

input group "⏰ CONFIGURACIÓN TEMPORAL"
input bool UseTimeFilter = false;                  // Activar filtro horario (Apagado para más oportunidades)
input int StartHour = 6;                           // Hora inicio Colombia
input int EndHour = 10;                            // Hora fin Colombia
input ENUM_TIMEFRAMES MainTimeframe = PERIOD_M5; // Timeframe principal (M5 para Day Trading)
input bool UseMultiTimeframe = true;               // Usar análisis multi-timeframe

input group "💰 GESTIÓN DE RIESGO"
input double MaxRiskPercent = 1.0;               // % de riesgo por operación
input double MaxDailyLoss = 30.0;                 // Pérdida máxima diaria USD
input double DailyProfitTarget = 100.0;           // Objetivo ganancia diaria
input double MaxDrawdownPercent = 5.0;            // Máximo drawdown%
input int MaxTradesPerDay = 4;                    // Máximo trades por día (Subido a 4)
input int MaxTradesPerWeek = 20;                   // Máximo trades por semana (Subido para acompañar los 4 diarios)
input double MinAccountBalance = 200.0;           // Balance mínimo para operar

input group "📊 FILTROS DE MERCADO"
input bool UseNewsFilter = true;                  
input double MaxSpreadPips = 10.0;                // Aumentado drásticamente para evitar rechazos en pruebas
input double MinATR = 0.00005;                    // Bajado a 0.5 pips para aceptar casi cualquier volatilidad de M5
input double MaxATR = 0.0030;                     
input int MinimumADX = 10;                        // Bajado para no exigir una macrotendencia en M5

input group "📈 MODELO 1 - CLASSIC TREND"
input int EMA_Fast_Period = 21;                   
input int EMA_Slow_Period = 55;                   
input int RSI_Period_Model1 = 14;                 
input double RSI_Low_Model1 = 40.0;               
input double RSI_High_Model1 = 60.0;              
input int ADX_Period_Model1 = 14;                 
input double ADX_Threshold_Model1 = 10.0;         // Bajado igual que el MinimumADX       // Umbral ADX (Emparejado con el general)

input group "🎯 MODELO 2 - ADVANCED TREND"
input int EMA_Short_Period = 50;                  // EMA corta período
input int EMA_Long_Period = 200;                 // EMA larga período
input int HullMA_Period = 9;                      // Hull Moving Average período
input int StochRSI_K_Period = 14;                 // Stochastic RSI %K
input int StochRSI_D_Period = 3;                  // Stochastic RSI %D
input double Ichimoku_Offset = 26;                // Desplazamiento Ichimoku

input group "🔄 ANÁLISIS DINÁMICO POR CICLOS"
input bool UseDynamicAnalysis = true;            // Activar análisis dinámico (reemplaza modelos estáticos)
input int PriceSampleInterval = 2;               // Muestrear cada N velas (2=cada 10min en M5)
input int BreakoutConfirmationBars = 2;           // Velas de confirmación de rompimiento
input double BreakoutThresholdPercent = 5.0;     // Umbral de rompimiento (% del rango)
input int MinCycleHours = 2;                     // Mínimo horas para análisis funcional
input int ExtremeValuesToDiscard = 3;            // Máximos/mínimos extremos a descartar
input bool EnableDynamicBands = true;            // Activar bandas dinámicas 80-20/70-30
input bool EnableDetailedLogging = true;         // Activar logging detallado de cálculos
input string DynamicLogDirectory = "Files\\DynamicAnalysis\\"; // Directorio de logs dinámicos

input group "🔧 CONFIGURACIÓN AVANZADA"
input bool EnableTrailingStop = true;             // Activar trailing stop
input double TrailingStopATR_Multiplier = 2.0;     // Multiplicador ATR para trailing (Subido a 2.0 en M5 para que no lo cierre el ruido del mercado)
input bool EnableTimeStop = true;                // Activar stop por tiempo
input int MaxTradeDurationHours = 6;              // Máximo horas por trade (Ajustado a 6 horas para intradía puro)
input bool EnablePanelDisplay = true;             // Mostrar panel informativo
input bool EnableLogging = true;                 // Activar logging detallado
input int MagicNumber = 12345;                    // Magic number único

//--- Variables globales
CAdvancedRiskManager* g_riskManager;
CMultiTimeframeEngine* g_mtEngine;
CTradeLogger* g_logger;
CDynamicAnalysisEngine* g_dynamicEngine;
SRiskConfig g_riskConfig;
SDynamicConfig g_dynamicConfig;

datetime g_lastBarTime;
datetime g_dayStartTime;
bool g_initialized = false;
int g_dailyTrades = 0;
double g_dailyProfit = 0.0;

//--- Handles de indicadores
int g_emaFastHandle, g_emaSlowHandle;
int g_rsiHandle, g_adxHandle, g_atrHandle;
int g_hullMAHandle, g_ichimokuHandle, g_stochRSIHandle;

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
{
    Print("🚀 Iniciando Expert_EURUSD_Advanced v1.0");
    
    // Validar símbolo
    if (_Symbol != "EURUSD" && _Symbol != "EURUSDm")
    {
        Print("❌ Este expert está diseñado específicamente para EURUSD");
        return INIT_FAILED;
    }
    
    // Validar timeframe
    /*if (Period() != MainTimeframe && MainTimeframe != PERIOD_CURRENT)
    {
        Print("❌ Por favor, ejecute el expert en el timeframe: ", EnumToString(MainTimeframe));
        return INIT_FAILED;
    }*/
    
    // Inicializar gestor de riesgo
    if (!InitializeRiskManager())
    {
        Print("❌ Error inicializando gestor de riesgo");
        return INIT_FAILED;
    }
    
    // Inicializar motor multi-timeframe
    if (UseMultiTimeframe)
    {
        g_mtEngine = new CMultiTimeframeEngine();
        if (!g_mtEngine.Init(_Symbol))
        {
            Print("❌ Error inicializando motor multi-timeframe");
            return INIT_FAILED;
        }
    }
    
    // Inicializar logger
    g_logger = new CTradeLogger();
    if (!g_logger.Init("EURUSD_Advanced", EnableLogging))
    {
        Print("❌ Error inicializando logger");
        return INIT_FAILED;
    }
    
    // Inicializar motor dinámico si está activado
    if (UseDynamicAnalysis)
    {
        if (!InitializeDynamicEngine())
        {
            Print("❌ Error inicializando motor dinámico");
            return INIT_FAILED;
        }
    }
    else
    {
        // Inicializar indicadores solo si NO se usa análisis dinámico
        if (!InitializeIndicators())
        {
            Print("❌ Error inicializando indicadores");
            return INIT_FAILED;
        }
    }
    
    // Inicializar variables de tiempo
    InitializeTimeVariables();
    
    g_initialized = true;
    
    // Mensaje de inicio
    string modelUsed;
    if (UseDynamicAnalysis)
        modelUsed = "Dynamic Analysis Engine - Ciclos de 8 horas";
    else
        modelUsed = UseModel1 ? "Classic Trend Following" : "Advanced Trend Following";
    
    Print("✅ Expert inicializado correctamente");
    Print("📊 Modelo seleccionado: ", modelUsed);
    Print("🕐 Ventana de trading: ", StartHour, ":00 - ", EndHour, ":00 Colombia");
    Print("💾 Logging: ", EnableLogging ? "ACTIVADO" : "DESACTIVADO");
    Print("🎯 Multi-timeframe: ", UseMultiTimeframe ? "ACTIVADO" : "DESACTIVADO");
    Print("🔄 Análisis Dinámico: ", UseDynamicAnalysis ? "ACTIVADO" : "DESACTIVADO");
    
    if (g_logger != NULL)
    {
        string msg = "Expert Advisor inicializado - " + modelUsed;
        g_logger.LogMessage("INFO", msg);
    }
    
    return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
    if (!g_initialized)
        return;
    
    Print("🔄 Deinitializing Expert_EURUSD_Advanced");
    
    // Cerrar todas las posiciones
    if (g_riskManager != NULL)
        g_riskManager.CloseAllPositions("Deinitialización del expert");
    
    // Liberar memoria
    if (g_riskManager != NULL)
    {
        delete g_riskManager;
        g_riskManager = NULL;
    }
    
    if (g_mtEngine != NULL)
    {
        g_mtEngine.Deinit();
        delete g_mtEngine;
        g_mtEngine = NULL;
    }
    
    if (g_logger != NULL)
    {
        string msg = "Expert Advisor detenido - Razón: " + IntegerToString(reason);
        g_logger.LogMessage("INFO", msg);
        delete g_logger;
        g_logger = NULL;
    }
    
    // Liberar motor dinámico si estaba activo
    if (g_dynamicEngine != NULL)
    {
        g_dynamicEngine.Deinit();
        delete g_dynamicEngine;
        g_dynamicEngine = NULL;
    }
    
    // Liberar handles de indicadores
    DeinitializeIndicators();
    
    Print("✅ Expert deinitializado correctamente");
    
    // Limpiar comentario del chart
    Comment("");
}

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
{
    if (!g_initialized)
        return;
    
    // Verificar nueva vela
    datetime currentBarTime = iTime(_Symbol, Period(), 0);
    if (currentBarTime == g_lastBarTime)
        return;
    
    g_lastBarTime = currentBarTime;
    
    // Actualizar día
    CheckNewDay();
    
    // Actualizar componentes
    UpdateComponents();
    
    // Mostrar panel informativo
    if (EnablePanelDisplay)
        DisplayInfoPanel();
    
    // Procesar señales de trading
    ProcessTradingSignals();
    
    // Gestionar posiciones abiertas
    ManageOpenPositions();
}

//+------------------------------------------------------------------+
//| Inicialización del gestor de riesgo                              |
//+------------------------------------------------------------------+
bool InitializeRiskManager()
{
    g_riskConfig.maxRiskPercent = MaxRiskPercent;
    g_riskConfig.maxDailyLoss = MaxDailyLoss;
    g_riskConfig.dailyProfitTarget = DailyProfitTarget;
    g_riskConfig.maxDrawdownPercent = MaxDrawdownPercent;
    g_riskConfig.maxTradesPerDay = MaxTradesPerDay;
    g_riskConfig.maxTradesPerWeek = MaxTradesPerWeek;
    g_riskConfig.minAccountBalance = MinAccountBalance;
    g_riskConfig.equityStopPercent = 5.0;
    g_riskConfig.timeStopHours = MaxTradeDurationHours;
    g_riskConfig.newsFilterMinutes = UseNewsFilter ? 15 : 0;
    g_riskConfig.maxSpread = MaxSpreadPips;
    
    g_riskManager = new CAdvancedRiskManager();
    g_riskManager.Init(g_riskConfig);
    
    return true;
}

//+------------------------------------------------------------------+
//| Inicialización del motor dinámico                                 |
//+------------------------------------------------------------------+
bool InitializeDynamicEngine()
{
    // Configurar parámetros del análisis dinámico
    g_dynamicConfig.priceSampleInterval = PriceSampleInterval;
    g_dynamicConfig.breakoutConfirmationBars = BreakoutConfirmationBars;
    g_dynamicConfig.breakoutThresholdPercent = BreakoutThresholdPercent;
    g_dynamicConfig.minCycleHours = MinCycleHours;
    g_dynamicConfig.extremeValuesToDiscard = ExtremeValuesToDiscard;
    g_dynamicConfig.enableDynamicBands = EnableDynamicBands;
    g_dynamicConfig.enableDetailedLogging = EnableDetailedLogging;
    g_dynamicConfig.logDirectory = DynamicLogDirectory;
    
    // Crear e inicializar el motor dinámico
    g_dynamicEngine = new CDynamicAnalysisEngine();
    if (!g_dynamicEngine.Init(g_dynamicConfig))
    {
        Print("❌ Error inicializando motor dinámico");
        delete g_dynamicEngine;
        g_dynamicEngine = NULL;
        return false;
    }
    
    Print("✅ Motor dinámico inicializado correctamente");
    Print("📊 Muestreo: Cada ", PriceSampleInterval, " velas");
    Print("🎯 Umbral rompimiento: ", BreakoutThresholdPercent, "%");
    Print("📈 Ciclos de 8 horas activados");
    Print("💾 Logging detallado: ", EnableDetailedLogging ? "ACTIVADO" : "DESACTIVADO");
    
    return true;
}

//+------------------------------------------------------------------+
//| Inicialización de indicadores                                     |
//+------------------------------------------------------------------+
bool InitializeIndicators()
{
    if (UseModel1)
    {
        // Indicadores Modelo 1 - Classic Trend
        g_emaFastHandle = iMA(_Symbol, MainTimeframe, EMA_Fast_Period, 0, MODE_EMA, PRICE_CLOSE);
        g_emaSlowHandle = iMA(_Symbol, MainTimeframe, EMA_Slow_Period, 0, MODE_EMA, PRICE_CLOSE);
        g_rsiHandle = iRSI(_Symbol, MainTimeframe, RSI_Period_Model1, PRICE_CLOSE);
        g_adxHandle = iADX(_Symbol, MainTimeframe, ADX_Period_Model1);
        g_atrHandle = iATR(_Symbol, MainTimeframe, 14);
        
        if (g_emaFastHandle == INVALID_HANDLE || g_emaSlowHandle == INVALID_HANDLE ||
            g_rsiHandle == INVALID_HANDLE || g_adxHandle == INVALID_HANDLE ||
            g_atrHandle == INVALID_HANDLE)
        {
            Print("❌ Error creando handles de indicadores Modelo 1");
            return false;
        }
    }
    else
    {
        // Indicadores Modelo 2 - Advanced Trend
        g_emaFastHandle = iMA(_Symbol, MainTimeframe, EMA_Short_Period, 0, MODE_EMA, PRICE_CLOSE);
        g_emaSlowHandle = iMA(_Symbol, MainTimeframe, EMA_Long_Period, 0, MODE_EMA, PRICE_CLOSE);
        g_rsiHandle = iRSI(_Symbol, MainTimeframe, 14, PRICE_CLOSE);
        g_adxHandle = iADX(_Symbol, MainTimeframe, 14);
        g_atrHandle = iATR(_Symbol, MainTimeframe, 14);
        
        if (g_emaFastHandle == INVALID_HANDLE || g_emaSlowHandle == INVALID_HANDLE ||
            g_rsiHandle == INVALID_HANDLE || g_adxHandle == INVALID_HANDLE ||
            g_atrHandle == INVALID_HANDLE)
        {
            Print("❌ Error creando handles de indicadores Modelo 2");
            return false;
        }
    }
    
    return true;
}

//+------------------------------------------------------------------+
//| Deinitialización de indicadores                                  |
//+------------------------------------------------------------------+
void DeinitializeIndicators()
{
    if (g_emaFastHandle != INVALID_HANDLE) IndicatorRelease(g_emaFastHandle);
    if (g_emaSlowHandle != INVALID_HANDLE) IndicatorRelease(g_emaSlowHandle);
    if (g_rsiHandle != INVALID_HANDLE) IndicatorRelease(g_rsiHandle);
    if (g_adxHandle != INVALID_HANDLE) IndicatorRelease(g_adxHandle);
    if (g_atrHandle != INVALID_HANDLE) IndicatorRelease(g_atrHandle);
    if (g_hullMAHandle != INVALID_HANDLE) IndicatorRelease(g_hullMAHandle);
    if (g_ichimokuHandle != INVALID_HANDLE) IndicatorRelease(g_ichimokuHandle);
    if (g_stochRSIHandle != INVALID_HANDLE) IndicatorRelease(g_stochRSIHandle);
}

//+------------------------------------------------------------------+
//| Inicialización de variables de tiempo                             |
//+------------------------------------------------------------------+
void InitializeTimeVariables()
{
    g_lastBarTime = iTime(_Symbol, Period(), 0);
    
    MqlDateTime dt;
    TimeToStruct(TimeCurrent(), dt);
    g_dayStartTime = StringToTime(IntegerToString(dt.year) + "." + 
                                 IntegerToString(dt.mon, 2) + "." + 
                                 IntegerToString(dt.day, 2) + " 00:00");
}

   //+------------------------------------------------------------------+
//| Verificación de nuevo día                                        |
//+------------------------------------------------------------------+
void CheckNewDay()
{
    datetime currentDayStart = StringToTime(TimeToString(TimeCurrent(), TIME_DATE) + " 00:00");
    
    if (currentDayStart > g_dayStartTime)
    {
        g_dayStartTime = currentDayStart;
        g_dailyTrades = 0;
        g_dailyProfit = 0.0;
        
        // --- CORRECCIÓN: Resetear el cerebro del Risk Manager ---
        if (g_riskManager != NULL)
        {
            delete g_riskManager;        // Destruimos la memoria del día anterior
            InitializeRiskManager();     // Creamos uno fresco con límites en 0
        }
        // --------------------------------------------------------
        
        if (g_logger != NULL)
            g_logger.LogMessage("INFO", "Nuevo día de trading iniciado");
    }
}

//+------------------------------------------------------------------+
//| Actualización de componentes                                      |
//+------------------------------------------------------------------+
void UpdateComponents()
{
    // Actualizar motor multi-timeframe
    if (g_mtEngine != NULL && UseMultiTimeframe)
    {
        g_mtEngine.UpdateAllTimeframes();
    }
}

//+------------------------------------------------------------------+
//| Procesamiento de señales de trading                              |
//+------------------------------------------------------------------+
void ProcessTradingSignals()
{
    // Verificar si podemos operar
    if (g_riskManager == NULL || !g_riskManager.CanTrade())
        return;
    
    // Verificar si ya hay posición abierta
    if (PositionsTotal() > 0)
        return;
    
    // Generar señales según modelo seleccionado
    int signalType = 0; // 0 = sin señal, 1 = BUY, -1 = SELL
    
    if (UseDynamicAnalysis)
    {
        // Usar análisis dinámico por ciclos
        if (g_dynamicEngine != NULL)
        {
            g_dynamicEngine.Update();
            signalType = g_dynamicEngine.GetDynamicSignal();
            
            // Logging de señal dinámica
            if (g_logger != NULL && signalType != 0)
            {
                string signalStr = (signalType == 1) ? "BUY" : "SELL";
                g_logger.LogMessage("DYNAMIC_SIGNAL", "Señal dinámica detectada: " + signalStr);
            }
        }
    }
    else
    {
        // Usar modelos estáticos tradicionales
        if (UseModel1)
            signalType = GenerateSignalModel1();
        else
            signalType = GenerateSignalModel2();
    }
    
    // Validación adicional con multi-timeframe (solo para modelos estáticos)
    if (!UseDynamicAnalysis && UseMultiTimeframe && g_mtEngine != NULL)
    {
        if (!ValidateSignalWithMTF(signalType))
        {
            if (g_logger != NULL)
                g_logger.LogMessage("DEBUG", "Señal rechazada por multi-timeframe");
            return;
        }
    }
    
    // Ejecutar operación si hay señal válida
    if (signalType != 0)
    {
        ExecuteTrade(signalType);
    }
}

//+------------------------------------------------------------------+
//| Generación de señal - Modelo 1                                   |
//+------------------------------------------------------------------+
int GenerateSignalModel1()
{
    double emaFastBuffer[1], emaSlowBuffer[1];
    double rsiBuffer[1], adxBuffer[1], atrBuffer[1];
    
    // Obtener valores de indicadores
    if (CopyBuffer(g_emaFastHandle, 0, 0, 1, emaFastBuffer) <= 0 ||
        CopyBuffer(g_emaSlowHandle, 0, 0, 1, emaSlowBuffer) <= 0 ||
        CopyBuffer(g_rsiHandle, 0, 0, 1, rsiBuffer) <= 0 ||
        CopyBuffer(g_adxHandle, 0, 0, 1, adxBuffer) <= 0 ||
        CopyBuffer(g_atrHandle, 0, 0, 1, atrBuffer) <= 0)
    {
        if (g_logger != NULL)
            g_logger.LogMessage("ERROR", "Error obteniendo datos de indicadores Modelo 1");
        return 0;
    }
    
    double emaFast = emaFastBuffer[0];
    double emaSlow = emaSlowBuffer[0];
    double rsi = rsiBuffer[0];
    double adx = adxBuffer[0];
    double atr = atrBuffer[0];
    double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);
    
    // Filtrar por volatilidad
    if (atr < MinATR || atr > MaxATR)
    {
        if (g_logger != NULL)
        {
            string msg = "Señal filtrada por volatilidad - ATR: " + DoubleToString(atr, 5);
            g_logger.LogMessage("DEBUG", msg);
        }
        return 0;
    }
    
    // Filtrar por ADX (fuerza de tendencia)
    if (adx < MinimumADX)
    {
        if (g_logger != NULL)
        {
            string msg = "Señal filtrada por ADX bajo: " + DoubleToString(adx, 1);
            g_logger.LogMessage("DEBUG", msg);
        }
        return 0;
    }
    
    // Lógica de señal BUY
    if (emaFast > emaSlow && currentPrice > emaFast &&
        rsi > RSI_Low_Model1 && rsi < RSI_High_Model1)
    {
        if (g_logger != NULL)
        {
            g_logger.LogMessage("SIGNAL", "BUY señal detectada - Modelo 1");
        }
        return 1;
    }
    
    // Lógica de señal SELL
    if (emaFast < emaSlow && currentPrice < emaFast &&
        rsi < (100 - RSI_Low_Model1) && rsi > (100 - RSI_High_Model1))
    {
        if (g_logger != NULL)
        {
            g_logger.LogMessage("SIGNAL", "SELL señal detectada - Modelo 1");
        }
        return -1;
    }
    
    return 0;
}

//+------------------------------------------------------------------+
//| Generación de señal - Modelo 2                                   |
//+------------------------------------------------------------------+
int GenerateSignalModel2()
{
    // Implementación simplificada del Modelo 2
    
    double emaShortBuffer[1], emaLongBuffer[1];
    double rsiBuffer[1], adxBuffer[1], atrBuffer[1];
    
    if (CopyBuffer(g_emaFastHandle, 0, 0, 1, emaShortBuffer) <= 0 ||
        CopyBuffer(g_emaSlowHandle, 0, 0, 1, emaLongBuffer) <= 0 ||
        CopyBuffer(g_rsiHandle, 0, 0, 1, rsiBuffer) <= 0 ||
        CopyBuffer(g_adxHandle, 0, 0, 1, adxBuffer) <= 0 ||
        CopyBuffer(g_atrHandle, 0, 0, 1, atrBuffer) <= 0)
    {
        if (g_logger != NULL)
            g_logger.LogMessage("ERROR", "Error obteniendo datos de indicadores Modelo 2");
        return 0;
    }
    
    double emaShort = emaShortBuffer[0];
    double emaLong = emaLongBuffer[0];
    double rsi = rsiBuffer[0];
    double adx = adxBuffer[0];
    double atr = atrBuffer[0];
    double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);
    
    // Filtrar por volatilidad
    if (atr < MinATR || atr > MaxATR)
        return 0;
    
    // Filtrar por ADX
    if (adx < MinimumADX)
        return 0;
    
    // Lógica de señal BUY (simplificada para Modelo 2)
    if (emaShort > emaLong && currentPrice > emaShort && rsi < 70 && rsi > 30)
    {
        if (g_logger != NULL)
        {
            g_logger.LogMessage("SIGNAL", "BUY señal detectada - Modelo 2");
        }
        return 1;
    }
    
    // Lógica de señal SELL
    if (emaShort < emaLong && currentPrice < emaShort && rsi < 70 && rsi > 30)
    {
        if (g_logger != NULL)
        {
            g_logger.LogMessage("SIGNAL", "SELL señal detectada - Modelo 2");
        }
        return -1;
    }
    
    return 0;
}

//+------------------------------------------------------------------+
//| Validación de señal con multi-timeframe                           |
//+------------------------------------------------------------------+
bool ValidateSignalWithMTF(int signalType)
{
    if (!UseMultiTimeframe || g_mtEngine == NULL)
        return true;
    
    // Validar señal BUY
    if (signalType == 1)
    {
        if (!g_mtEngine.IsBullishTrend())
        {
            if (g_logger != NULL)
            {
                string msg = "Señal BUY rechazada - MTF no confirma tendencia alcista";
                g_logger.LogMessage("DEBUG", msg);
            }
            return false;
        }
    }
    
    // Validar señal SELL
    if (signalType == -1)
    {
        if (!g_mtEngine.IsBearishTrend())
        {
            if (g_logger != NULL)
            {
                string msg = "Señal SELL rechazada - MTF no confirma tendencia bajista";
                g_logger.LogMessage("DEBUG", msg);
            }
            return false;
        }
    }
    
    return true;
}

//+------------------------------------------------------------------+
//| Ejecución de trade                                                |
//+------------------------------------------------------------------+
void ExecuteTrade(int signalType)
{
    if (g_riskManager == NULL)
        return;
        
    double entryPrice = (signalType == 1) ? 
                       SymbolInfoDouble(_Symbol, SYMBOL_ASK) : 
                       SymbolInfoDouble(_Symbol, SYMBOL_BID);
    
    // Calcular SL y TP
    double stopLoss = g_riskManager.CalculateStopLoss(entryPrice, signalType);
    double takeProfit = g_riskManager.CalculateTakeProfit(entryPrice, stopLoss, signalType);
    
    // Calcular tamaño de posición
    double lots = g_riskManager.CalculatePositionSize(entryPrice, stopLoss);
    
    if (lots <= 0)
    {
        if (g_logger != NULL)
            g_logger.LogMessage("ERROR", "Error calculando tamaño de posición");
        return;
    }
    
    // Validar trade
    bool tradeValid = g_riskManager.ValidateTrade(entryPrice, stopLoss);
    if (!tradeValid)
    {
        if (g_logger != NULL)
            g_logger.LogDebug("Trade no pasó validación de riesgo");
        return;
    }
    
    // Ejecutar orden
    string orderType = (signalType == 1) ? "BUY" : "SELL";
    string comment = "EURUSD_Advanced_" + orderType;
    
    bool success = g_riskManager.OpenPosition(signalType, lots, entryPrice, stopLoss, takeProfit, comment);
    
    if (success)
    {
        g_dailyTrades++;
        double potentialProfit = MathAbs(takeProfit - entryPrice) * lots;
        double potentialRisk = MathAbs(stopLoss - entryPrice) * lots;
        
        if (g_logger != NULL)
        {
            g_logger.LogTradeExecution(orderType, lots, entryPrice, stopLoss, takeProfit, 
                                     potentialRisk, potentialProfit);
        }
        
        Print("✅ ", orderType, " orden ejecutada - Lotes: ", lots, 
              " SL: ", stopLoss, " TP: ", takeProfit);
    }
    else
    {
        if (g_logger != NULL)
            g_logger.LogError("Error ejecutando orden " + orderType);
    }
}

//+------------------------------------------------------------------+
//| Gestión de posiciones abiertas                                   |
//+------------------------------------------------------------------+
void ManageOpenPositions()
{
    if (PositionsTotal() == 0 || g_riskManager == NULL)
        return;
    
    for (int i = PositionsTotal() - 1; i >= 0; i--)
    {
        if (PositionGetTicket(i) > 0)
        {
            ulong ticket = PositionGetInteger(POSITION_TICKET);
            double currentPrice = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ?
                                SymbolInfoDouble(_Symbol, SYMBOL_BID) :
                                SymbolInfoDouble(_Symbol, SYMBOL_ASK);
            double stopLoss = PositionGetDouble(POSITION_SL);
            double takeProfit = PositionGetDouble(POSITION_TP);
            double currentProfit = PositionGetDouble(POSITION_PROFIT);
            
            // Trailing stop
            if (EnableTrailingStop)
            {
                ManageTrailingStop(ticket);
            }
            
            // Time stop
            if (EnableTimeStop)
            {
                ManageTimeStop(ticket);
            }
            
            // Update profit tracking
            if (currentProfit > 0)
            {
                g_dailyProfit += currentProfit;
            }
        }
    }
}

//+------------------------------------------------------------------+
//| Gestión de trailing stop                                         |
//+------------------------------------------------------------------+
void ManageTrailingStop(ulong ticket)
{
    if (g_riskManager == NULL)
        return;
        
    // Implementación básica de trailing stop
    double atrBuffer[1];
    if (CopyBuffer(g_atrHandle, 0, 0, 1, atrBuffer) <= 0)
        return;
        
    double atr = atrBuffer[0];
    double trailDistance = atr * TrailingStopATR_Multiplier;
    
    if (!PositionSelectByTicket(ticket))
        return;
    
    double sl = PositionGetDouble(POSITION_SL);
    double currentPrice = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ?
                        SymbolInfoDouble(_Symbol, SYMBOL_BID) :
                        SymbolInfoDouble(_Symbol, SYMBOL_ASK);
    
    double newSL = 0;
    if (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY)
    {
        newSL = currentPrice - trailDistance;
        if (newSL <= sl) // Solo mover SL si favorece la posición
            return;
    }
    else
    {
        newSL = currentPrice + trailDistance;
        if (newSL >= sl)
            return;
    }
    
    // Modificar stop loss
    if (g_riskManager.ModifyStopLoss(ticket, newSL))
    {
        if (g_logger != NULL)
        {
            string msg = "Trailing stop actualizado - Ticket: " + (string)ticket + 
                         " Nuevo SL: " + DoubleToString(newSL, 5);
            g_logger.LogInfo(msg);
        }
    }
}

//+------------------------------------------------------------------+
//| Gestión de time stop                                             |
//+------------------------------------------------------------------+
void ManageTimeStop(ulong ticket)
{
    if (!PositionSelectByTicket(ticket) || g_riskManager == NULL)
        return;
    
    datetime openTime = (datetime)PositionGetInteger(POSITION_TIME);
    datetime currentTime = TimeCurrent();
    
    // Calcular duración en horas
    double durationHours = (currentTime - openTime) / 3600.0;
    
    if (durationHours >= MaxTradeDurationHours)
    {
        g_riskManager.CloseAllPositions("Time stop - Máximo tiempo alcanzado");
        if (g_logger != NULL)
        {
            string msg = "Posición cerrada por time stop - Ticket: " + (string)ticket;
            g_logger.LogInfo(msg);
        }
    }
}

//+------------------------------------------------------------------+
//| Display panel informativo                                         |
//+------------------------------------------------------------------+
void DisplayInfoPanel()
{
    string panelText = "";
    panelText += "📊 EUR/USD Advanced Trading System v1.0\n";
    panelText += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n";
    
    // Mostrar modelo activo
    string modelName;
    if (UseDynamicAnalysis)
        modelName = "Dynamic Analysis Engine";
    else
        modelName = UseModel1 ? "Classic Trend" : "Advanced Trend";
    
    panelText += "Modelo: " + modelName + "\n";
    panelText += "Timeframe: " + EnumToString(MainTimeframe) + "\n";
    panelText += "\n";
    
    panelText += "💰 CUENTA\n";
    panelText += "Balance: $" + DoubleToString(AccountInfoDouble(ACCOUNT_BALANCE), 2) + "\n";
    panelText += "Equity: $" + DoubleToString(AccountInfoDouble(ACCOUNT_EQUITY), 2) + "\n";
    panelText += "Trades Hoy: " + IntegerToString(g_dailyTrades) + "\n";
    panelText += "Ganancia Hoy: $" + DoubleToString(g_dailyProfit, 2) + "\n";
    panelText += "\n";
    
    if (g_riskManager != NULL)
    {
        ENUM_RISK_STATE riskState = g_riskManager.GetCurrentRiskState();
        string riskStr = "";
        switch(riskState)
        {
            case RISK_SAFE: riskStr = "✅ SEGURO"; break;
            case RISK_CAUTION: riskStr = "⚠️ PRECAUCIÓN"; break;
            case RISK_DANGER: riskStr = "🔴 PELIGRO"; break;
            case RISK_CRITICAL: riskStr = "❌ CRÍTICO"; break;
        }
        panelText += "🛡️ ESTADO DE RIESGO: " + riskStr + "\n";
    }
    
    // Mostrar análisis dinámico o multi-timeframe según el modo
    if (UseDynamicAnalysis && g_dynamicEngine != NULL)
    {
        ShowDynamicAnalysis(panelText);
    }
    else if (g_mtEngine != NULL && UseMultiTimeframe)
    {
        panelText += "\n📈 TENDENCIA MULTI-TIMEFRAME\n";
        panelText += g_mtEngine.GetTrendSummary() + "\n";
        panelText += "Fuerza: " + DoubleToString(g_mtEngine.GetTrendStrength() * 100, 1) + "%\n";
    }
    
    // Mostrar indicadores actuales solo para modelos estáticos
    if (!UseDynamicAnalysis)
    {
        ShowCurrentIndicators(panelText);
    }
    
    panelText += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n";
    panelText += "Última actualización: " + TimeToString(TimeCurrent(), TIME_SECONDS) + "\n";
    
    Comment(panelText);
}

//+------------------------------------------------------------------+
//| Mostrar análisis dinámico en panel                               |
//+------------------------------------------------------------------+
void ShowDynamicAnalysis(string &panelText)
{
    if (g_dynamicEngine == NULL)
        return;
    
    SCycleData currentCycle = g_dynamicEngine.GetCurrentCycle();
    
    panelText += "\n🔄 ANÁLISIS DINÁMICO\n";
    panelText += "Estado: " + g_dynamicEngine.GetSystemStatus() + "\n";
    panelText += "Ciclo Actual: " + IntegerToString(currentCycle.cycleIndex + 1) + "/3\n";
    panelText += "Bandas: " + (g_dynamicEngine.GetCurrentBandType() == BANDS_NORMAL ? "80-20" : "70-30") + "\n";
    
    if (currentCycle.isValid)
    {
        panelText += "\n📊 CICLO ACTUAL\n";
        panelText += "Muestras: " + IntegerToString(currentCycle.sampleCount) + "\n";
        panelText += "Rango: " + DoubleToString(currentCycle.cycleRange, 5) + "\n";
        panelText += "Mediana: " + DoubleToString(currentCycle.medianPrice, 5) + "\n";
        panelText += "Volatilidad: " + DoubleToString(currentCycle.volatilityScore * 100, 1) + "%\n";
        
        panelText += "\n📈 LÍMITES DINÁMICOS\n";
        panelText += "P80: " + DoubleToString(currentCycle.percentile80, 5) + "\n";
        panelText += "P70: " + DoubleToString(currentCycle.percentile70, 5) + "\n";
        panelText += "Precio: " + DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_BID), 5) + "\n";
        panelText += "P30: " + DoubleToString(currentCycle.percentile30, 5) + "\n";
        panelText += "P20: " + DoubleToString(currentCycle.percentile20, 5) + "\n";
        
        // Calcular posición en bandas
        double position = ((SymbolInfoDouble(_Symbol, SYMBOL_BID) - currentCycle.minPrice) / currentCycle.cycleRange) * 100.0;
        panelText += "\n🎯 POSICIÓN: " + DoubleToString(position, 1) + "% en bandas\n";
        
        // Mostrar referencia del día anterior si existe
        SCycleData previousCycle = g_dynamicEngine.GetYesterdayCycle(currentCycle.cycleIndex);
        if (previousCycle.isValid)
        {
            double medianTrend = currentCycle.medianPrice - previousCycle.medianPrice;
            panelText += "Mediana Anterior: " + DoubleToString(previousCycle.medianPrice, 5) + "\n";
            panelText += "Tendencia Medianas: " + DoubleToString(medianTrend, 5) + "\n";
        }
    }
    else
    {
        panelText += "\n⚠️ Ciclo acumulando datos...\n";
        panelText += "Muestras: " + IntegerToString(currentCycle.sampleCount) + "/" + IntegerToString(MinCycleHours * 12) + "\n";
    }
}

//+------------------------------------------------------------------+
//| Mostrar indicadores actuales en panel                             |
//+------------------------------------------------------------------+
void ShowCurrentIndicators(string &panelText)
{
    double emaFastBuffer[1], emaSlowBuffer[1];
    double rsiBuffer[1], adxBuffer[1], atrBuffer[1];
    
    if (CopyBuffer(g_emaFastHandle, 0, 0, 1, emaFastBuffer) > 0 &&
        CopyBuffer(g_emaSlowHandle, 0, 0, 1, emaSlowBuffer) > 0 &&
        CopyBuffer(g_rsiHandle, 0, 0, 1, rsiBuffer) > 0 &&
        CopyBuffer(g_adxHandle, 0, 0, 1, adxBuffer) > 0 &&
        CopyBuffer(g_atrHandle, 0, 0, 1, atrBuffer) > 0)
    {
        panelText += "\n📊 INDICADORES ACTUALES\n";
        panelText += "EMA Rápida: " + DoubleToString(emaFastBuffer[0], 5) + "\n";
        panelText += "EMA Lenta: " + DoubleToString(emaSlowBuffer[0], 5) + "\n";
        panelText += "RSI: " + DoubleToString(rsiBuffer[0], 1) + "\n";
        panelText += "ADX: " + DoubleToString(adxBuffer[0], 1) + "\n";
        panelText += "ATR: " + DoubleToString(atrBuffer[0], 5) + "\n";
    }
}

//+------------------------------------------------------------------+
