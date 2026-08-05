//+------------------------------------//+------------------------------------------------------------------+
//|                                        Expert_EURUSD_Advanced.mq5 |
//|                                  Copyright 2026, Miguel Ángel Vargas |
//|                              Advanced EUR/USD Trading System v1.0 |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, Miguel Ángel Vargas"
#property link      "Advanced EUR/USD Trading System"
#property version   "1.00"
#property description "Advanced EUR/USD Trading System with Dual Models"

//--- Inclusiones de librerías personalizadas
#include <CDatabaseManager.mqh>
#include <CAdvancedRiskManager.mqh>
#include <CMultiTimeframeEngine.mqh>
#include <CTradeLogger.mqh>
#include <CDynamicAnalysisEngine.mqh>

//--- Inputs del usuario
input group "🎯 SELECCIÓN DE MODELO"
input bool UseModel1 = false;                        
input string ModelDescription = "Model 1: Classic EMA+ADX+RSI | Model 2: Advanced Ichimoku+Hull";

input group "⏰ CONFIGURACIÓN TEMPORAL"
input bool UseTimeFilter = false;                  // Apagado para más oportunidades
input int StartHour = 6;                           
input int EndHour = 10;                            
input ENUM_TIMEFRAMES MainTimeframe = PERIOD_M5; 
input bool UseMultiTimeframe = true;               

input group "💰 GESTIÓN DE RIESGO"
input double MaxRiskPercent = 1.0;               
input double MaxDailyLoss = 100.0;                // AUMENTADO para permitir recuperaciones
input double DailyProfitTarget = 150.0;           // AUMENTADO
input double MaxDrawdownPercent = 5.0;            
input int MaxTradesPerDay = 8;                    // AUMENTADO
input int MaxTradesPerWeek = 30;                   // AUMENTADO
input double MinAccountBalance = 200.0;           

input group "🔒 LÍMITES FLEXIBLES (NUEVO)"
input bool EnableDailyLimit = false;                 
input bool EnableUnlimitedMode = false;               
input ENUM_EXECUTION_METHOD ExecutionMethod = EXECUTION_SIMPLE; 
input double UnlimitedModeDailyLossLimit = 200.0;      
input int UnlimitedModeMaxConsecutive = 8;           
input double UnlimitedModeDrawdownLimit = 15.0;      
input string UnlimitedModeActivationToken = "UNLIMITED123"; 

input group "📊 FILTROS DE MERCADO"
input bool UseNewsFilter = true;                 
input double MaxSpreadPips = 3.0;                 // Dejamos el spread en 3.0
input double MinATR = 0.0003;                     // Bajamos a 0.0003 (3 pips)
input double MaxATR = 0.0035;                     
input int MinimumADX = 10;                    

input group "📈 MODELO 1 - CLASSIC TREND"
input int EMA_Fast_Period = 21;                   
input int EMA_Slow_Period = 55;                   
input int RSI_Period_Model1 = 14;                 
input double RSI_Low_Model1 = 40.0;               
input double RSI_High_Model1 = 60.0;              
input int ADX_Period_Model1 = 14;                 
input double ADX_Threshold_Model1 = 10.0;         

input group "🎯 MODELO 2 - ADVANCED TREND"
input int EMA_Short_Period = 50;                  
input int EMA_Long_Period = 200;                 
input int HullMA_Period = 9;                      
input int StochRSI_K_Period = 14;                 
input int StochRSI_D_Period = 3;                  
input double Ichimoku_Offset = 26;                

input group "🔄 ANÁLISIS DINÁMICO POR CICLOS"
input bool UseDynamicAnalysis = true;            
input int PriceSampleInterval = 2;               
input int BreakoutConfirmationBars = 2;           
input double BreakoutThresholdPercent = 4.0;     // LIGERAMENTE MÁS PERMISIVO
input int MinCycleHours = 2;                     
input int ExtremeValuesToDiscard = 3;            
input bool EnableDynamicBands = true;            
input bool EnableDetailedLogging = true;         
input string DynamicLogDirectory = "Files\\DynamicAnalysis\\"; 

input group "🔧 CONFIGURACIÓN AVANZADA"
input bool EnableTrailingStop = true;             
input double TrailingStopATR_Multiplier = 2.0;     
input bool EnableTimeStop = false;  // ⚠️ CAMBIA ESTO A FALSE
input int MaxTradeDurationHours = 24; // ⚠️ CAMBIA ESTO A 24          
input bool EnablePanelDisplay = true;             
input bool EnableLogging = true;                 
input int MagicNumber = 12345;                   

//--- Variables globales
CDatabaseManager* g_dbManager;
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

//--- Variables para modo sin límites
bool g_unlimitedModeActivated = false;
datetime g_unlimitedActivationTime;
double g_unlimitedStartBalance;
int g_consecutiveLosses = 0;
string g_lastStopReason = "";

//--- Handles de indicadores
int g_emaFastHandle, g_emaSlowHandle;
int g_rsiHandle, g_adxHandle, g_atrHandle;
int g_hullMAHandle, g_ichimokuHandle, g_stochRSIHandle;

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
{
    Print("🚀 Iniciando Expert_EURUSD_Advanced v1.0 - Self-Tuning Engine");
    
    // Validar símbolo
    if (_Symbol != "EURUSD" && _Symbol != "EURUSDm")
    {
        Print("❌ Este expert está diseñado específicamente para EURUSD");
        return INIT_FAILED;
    }
    
    // Inicializar gestor de base de datos (PASO 1: BOOTSTRAPPING)
    if (!InitializeDatabaseManager())
    {
        Print("❌ Error inicializando gestor de base de datos");
        return INIT_FAILED;
    }
    
    // Validar timeframe
    /*if (Period() != MainTimeframe && MainTimeframe != PERIOD_CURRENT)
    {
        Print("❌ Por favor, ejecute el expert en el timeframe: ", EnumToString(MainTimeframe));
        return INIT_FAILED;
    }*/
    
    // Inicializar gestor de riesgo con bootstrapping desde BD
    if (!InitializeRiskManagerWithBootstrapping())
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
    
    // PASO 5: Guardar estado antes de desinicializar
    SaveStateToDB();
    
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
    
    // 👇 ESTAS SON LAS DOS LÍNEAS FALTANTES 👇
    g_riskConfig.minATR = MinATR;
    g_riskConfig.maxATR = MaxATR;
    // 👆 ----------------------------------- 👆
    
    // Nuevas configuraciones flexibles
    g_riskConfig.enableDailyLimit = EnableDailyLimit;
    g_riskConfig.enableUnlimitedMode = EnableUnlimitedMode;
    g_riskConfig.executionMethod = ExecutionMethod;
    g_riskConfig.unlimitedModeDailyLossLimit = UnlimitedModeDailyLossLimit;
    g_riskConfig.unlimitedModeMaxConsecutive = UnlimitedModeMaxConsecutive;
    g_riskConfig.unlimitedModeDrawdownLimit = UnlimitedModeDrawdownLimit;
    g_riskConfig.unlimitedModeActivationToken = UnlimitedModeActivationToken;
    
    g_riskManager = new CAdvancedRiskManager();
    g_riskManager.Init(g_riskConfig);
    
    // Mostrar información del modo actual
    string modeText = g_riskConfig.enableUnlimitedMode ? 
                     "🔄 MODO SIN LÍMITE ACTIVADO" : 
                     "🔒 MODO CON LÍMITES ACTIVO";
    Print("🎯 ", modeText);
    Print("📊 Límite diario: ", g_riskConfig.enableDailyLimit ? "ACTIVADO" : "DESACTIVADO");
    Print("🔓 Trades máx/día: ", IntegerToString(g_riskConfig.maxTradesPerDay));
    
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
//| PASO 5: Guardar estado en base de datos                          |
//+------------------------------------------------------------------+
void SaveStateToDB()
{
    // Verificar que el gestor de base de datos esté disponible
    if(g_dbManager == NULL || !g_dbManager.IsInitialized())
    {
        Print("⚠️ Base de datos no disponible - No se puede guardar estado");
        return;
    }
    
    Print("💾 Guardando estado actual en base de datos...");
    
    // Obtener datos actuales del mercado
    double currentSpread = 0.0;
    double currentATR = 0.0;
    int currentCycle = 0;
    
    if(g_riskManager != NULL)
    {
        currentSpread = g_riskManager.GetCurrentSpread();
        currentATR = g_riskManager.GetCurrentATR();
    }
    
    if(g_dynamicEngine != NULL)
    {
        currentCycle = g_dynamicEngine.GetCurrentCycle().cycleIndex;
    }
    
    // Guardar estado actual del mercado
    bool saved = g_dbManager.SaveMarketContext(TimeCurrent(), _Symbol, currentSpread, currentATR, currentCycle);
    
    if(saved)
    {
        Print("✅ Estado guardado exitosamente");
        Print("📊 Spread: ", DoubleToString(currentSpread, 1), " pips");
        Print("📈 ATR: ", DoubleToString(currentATR * 10000, 1), " pips");
        Print("🔄 Ciclo: ", currentCycle);
    }
    else
    {
        Print("❌ Error guardando estado en base de datos");
    }
    
    // Si estamos en modo tester, optimizar la base de datos
    if(MQLInfoInteger(MQL_TESTER))
    {
        Print("🔧 Optimizando base de datos en modo tester...");
        g_dbManager.VacuumDatabase();
        Print("✅ Base de datos optimizada");
    }
    
    // Logging del guardado de estado
    if(g_logger != NULL)
    {
        string logMsg = StringFormat("SAVE_STATE|Spread:%.1f|ATR:%.6f|Ciclo:%d|Timestamp:%s",
                                    currentSpread, currentATR, currentCycle, TimeToString(TimeCurrent()));
        g_logger.LogMessage("DB_SAVE", logMsg);
    }
    
    // Mostrar información final de la base de datos
    Print("📊 Información final de base de datos:");
    Print(g_dbManager.GetDatabaseInfo());
    Print("🕒 Última actualización: ", g_dbManager.GetLastUpdateTime());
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
//| Actualización de componentes (Con Flush Periódico INCONDICIONAL) |
//+------------------------------------------------------------------+
void UpdateComponents()
{
    // Actualizar motor multi-timeframe
    if (g_mtEngine != NULL && UseMultiTimeframe)
    {
        g_mtEngine.UpdateAllTimeframes();
    }
    
    // El Cerebro recopila datos siempre
    if (g_dynamicEngine != NULL && UseDynamicAnalysis)
    {
        g_dynamicEngine.Update();

        // Sincronización de ciclos para los Umbrales (Cada X Velas)
        if (g_dynamicEngine.IsNewSamplingCycle()) 
        {
            g_riskManager.RecalculateDynamicThresholds();
            
            double currentSpread = g_riskManager.GetCurrentSpread();
            double currentATR = g_riskManager.GetCurrentATR();
            int currentCycle = g_dynamicEngine.GetCurrentCycle().cycleIndex;
            
            g_riskManager.AddMarketData(currentSpread, currentATR, currentCycle);
        }
    }
    
    // 💾 GUARDADO PERIÓDICO (FLUSH) EN DISCO CADA 1 HORA DE MERCADO
    // Fuera de cualquier condicional restrictiva
    static datetime lastDbFlushTime = 0;
    datetime currentTime = TimeCurrent();
    
    if (currentTime - lastDbFlushTime >= 3600) // 3600 segundos = 1 hora
    {
        if(g_dbManager != NULL && g_dbManager.IsInitialized())
        {
            double currentSpread = (g_riskManager != NULL) ? g_riskManager.GetCurrentSpread() : 0.0;
            double currentATR = (g_riskManager != NULL) ? g_riskManager.GetCurrentATR() : 0.0;
            int currentCycle = (g_dynamicEngine != NULL) ? g_dynamicEngine.GetCurrentCycle().cycleIndex : 0;
            
            // Guardar el contexto del mercado (Snapshot)
            bool saved = g_dbManager.SaveMarketContext(currentTime, _Symbol, currentSpread, currentATR, currentCycle);
            
            // Solo en modo Tester: Hacemos un COMMIT/VACUUM suave para forzar la escritura
            if(MQLInfoInteger(MQL_TESTER))
            {
                g_dbManager.VacuumDatabase();
            }
            
            if(saved)
            {
                // Print silencioso para no spamear demasiado
                // Print("💾 Auto-Guardado en BD completado (Flush Periódico)");
            }
        }
        lastDbFlushTime = currentTime; // Actualizamos el reloj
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
            signalType = g_dynamicEngine.GetDynamicSignal();
            
            // 🧠 NUEVO LOGGING ENRIQUECIDO DE LA SEÑAL DINÁMICA
            if (g_logger != NULL && signalType != 0)
            {
                string signalStr = (signalType == 1) ? "BUY" : "SELL";
                
                // Extraer el contexto matemático del ciclo actual
                SCycleData cycle = g_dynamicEngine.GetCurrentCycle();
                double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);
                double currentSpread = g_riskManager.GetCurrentSpread();
                double currentATR = g_riskManager.GetCurrentATR();
                
                // Construir el string de auditoría detallado
                string detailedMsg = StringFormat(
                    "Señal: %s | Precio: %.5f | Banda Sup(P80): %.5f | Banda Inf(P20): %.5f | Mediana: %.5f | Volatilidad Ciclo: %.1f%% | Spread: %.1f",
                    signalStr, currentPrice, cycle.percentile80, cycle.percentile20, cycle.medianPrice, 
                    (cycle.volatilityScore * 100.0), currentSpread
                );
                
                g_logger.LogMessage("DYNAMIC_SIGNAL", detailedMsg);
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

/*//+------------------------------------------------------------------+
//| Ejecución de trade (LÓGICA PERSONALIZADA DEL USUARIO)            |
//+------------------------------------------------------------------+
void ExecuteTrade(int signalType)
{
    // 1. Mapear la señal del motor dinámico (1 = BUY, -1 = SELL)
    ENUM_ORDER_TYPE tipoOperacion;
    if (signalType == 1 || signalType == ORDER_TYPE_BUY) 
        tipoOperacion = ORDER_TYPE_BUY;
    else if (signalType == -1 || signalType == ORDER_TYPE_SELL) 
        tipoOperacion = ORDER_TYPE_SELL;
    else 
        return; // Señal inválida

    // 2. Obtener información sobre el volumen mínimo, máximo y paso
    double volumenMin = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
    double volumenMax = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
    double volumenStep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);

    // Parámetros de la operación
    double pip = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
    double precioActual = (tipoOperacion == ORDER_TYPE_BUY) ? SymbolInfoDouble(_Symbol, SYMBOL_ASK) : SymbolInfoDouble(_Symbol, SYMBOL_BID);
    double stoploss, takeprofit, volumen;

    // 3. Calcular stop loss y take profit fijos (0.4% y 1.0%)
    if (tipoOperacion == ORDER_TYPE_BUY)
    {
        stoploss = NormalizeDouble(precioActual - (precioActual * 0.004), _Digits); 
        takeprofit = NormalizeDouble(precioActual + (precioActual * 0.010), _Digits); 
    }
    else // ORDER_TYPE_SELL
    {
        stoploss = NormalizeDouble(precioActual + (precioActual * 0.004), _Digits); 
        takeprofit = NormalizeDouble(precioActual - (precioActual * 0.010), _Digits); 
    }

    // 4. Calcular el volumen (lote) basado en el riesgo
    double dif4dec = (MathAbs(stoploss - precioActual)) * 10000; // Diferencia en pips
    double perdidaLote = dif4dec * pip; // Pérdida en términos monetarios por lote
    double balance = AccountInfoDouble(ACCOUNT_BALANCE); // Balance de la cuenta
    
    // Conectamos tu variable 'riesgo' con el Input global del EA (ej. 1.0% = 0.01)
    double riesgo = MaxRiskPercent / 100.0; 
    double aArriesgar = balance * riesgo; 
    
    if(perdidaLote > 0)
        volumen = aArriesgar / perdidaLote; 
    else
        volumen = volumenMin;

    // Ajustar el volumen al paso más cercano
    volumen = MathMax(volumenMin, MathMin(volumen, volumenMax)); 
    volumen = MathRound(volumen / volumenStep) * volumenStep; 

    Print("Volumen ajustado (Lógica Propia): " + DoubleToString(volumen, 2));

    // 5. Preparar la estructura de la orden
    MqlTradeRequest request;
    MqlTradeResult result;
    ZeroMemory(request);
    ZeroMemory(result);

    request.action = TRADE_ACTION_DEAL;
    request.symbol = _Symbol;
    request.volume = volumen;
    request.price = precioActual;
    request.sl = stoploss;
    request.tp = takeprofit;
    request.deviation = 3;
    request.magic = 12345; // Magic number del bot
    request.type_filling = ORDER_FILLING_IOC;
    request.type = tipoOperacion;  
    request.comment = (tipoOperacion == ORDER_TYPE_BUY) ? "Compra_Test" : "Venta_Test";

    // 6. Enviar la orden
    if(!OrderSend(request, result))
    {
        int errorCode = GetLastError();
        Print("❌ Error al enviar la orden: ", errorCode);
    }
    else
    {
        string orderStr = (tipoOperacion == ORDER_TYPE_BUY) ? "BUY" : "SELL";
        Print("✅ Orden ejecutada con éxito: ", orderStr, " a precio: ", result.price);
        
        // --- 💾 AQUÍ INTEGRAMOS EL GUARDADO A LA BASE DE DATOS ---
        if(g_dbManager != NULL && g_dbManager.IsInitialized())
        {
            bool dbSaved = g_dbManager.SaveTradeToLedger(
                TimeCurrent(), 
                orderStr, 
                result.volume, 
                result.price, 
                stoploss, 
                takeprofit, 
                0.0, // El PnL inicial al abrir es 0.0
                "Lógica Personalizada"
            );
            
            if(dbSaved) 
                Print("💾 Trade guardado correctamente en Trade_Ledger (SQLite)");
            else 
                Print("⚠️ No se pudo guardar la operación en la Base de Datos");
        }
        
        // Log al archivo de texto CSV
        if (g_logger != NULL)
        {
            g_logger.LogTradeExecution(orderStr, result.volume, result.price, stoploss, takeprofit, aArriesgar, 0.0);
        }
        
        g_dailyTrades++; // Actualizamos el contador visual del panel
    }
}
*/
void ExecuteTrade(int signalType)
{
    if (g_riskManager == NULL)
        return;
        
    double entryPrice = (signalType == 1) ? 
                       SymbolInfoDouble(_Symbol, SYMBOL_ASK) : 
                       SymbolInfoDouble(_Symbol, SYMBOL_BID);
    
    // Calcular SL y TP (Corrigiendo posibles SL muy ajustados)
    double stopLoss = g_riskManager.CalculateStopLoss(entryPrice, signalType);
    double takeProfit = g_riskManager.CalculateTakeProfit(entryPrice, stopLoss, signalType);
    
    // VALIDACIÓN CRÍTICA: Ajustar SL mínimo permitido por el Bróker
    double minStopsLevel = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * SymbolInfoDouble(_Symbol, SYMBOL_POINT);
    if(minStopsLevel == 0) minStopsLevel = SymbolInfoDouble(_Symbol, SYMBOL_POINT) * 10; // Fallback 10 pips
    
    if (signalType == 1 && (entryPrice - stopLoss) < minStopsLevel) // BUY
    {
        stopLoss = entryPrice - minStopsLevel - (SymbolInfoDouble(_Symbol, SYMBOL_POINT) * 5); // 5 pips de margen extra
    }
    else if (signalType == -1 && (stopLoss - entryPrice) < minStopsLevel) // SELL
    {
        stopLoss = entryPrice + minStopsLevel + (SymbolInfoDouble(_Symbol, SYMBOL_POINT) * 5); // 5 pips de margen extra
    }
    
    // Recalcular TP si el SL cambió por obligación del bróker
    takeProfit = g_riskManager.CalculateTakeProfit(entryPrice, stopLoss, signalType);
    
    // Calcular tamaño de posición
    double lots = g_riskManager.CalculatePositionSize(entryPrice, stopLoss);
    
    if (lots <= 0)
    {
        if (g_logger != NULL)
            g_logger.LogMessage("ERROR", "Error calculando tamaño de posición - SL: " + DoubleToString(stopLoss, 5));
        return;
    }
    
    // Validar trade
    bool tradeValid = g_riskManager.ValidateTrade(entryPrice, stopLoss);
    if (!tradeValid)
    {
        if (g_logger != NULL)
            g_logger.LogMessage("DEBUG", "Trade no pasó validación de riesgo");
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
        
        // Guardar en el Archivo de Texto (Log)
        if (g_logger != NULL)
        {
            g_logger.LogTradeExecution(orderType, lots, entryPrice, stopLoss, takeProfit, potentialRisk, potentialProfit);
        }
        
        // 💾 NUEVO: GUARDAR EN LA BASE DE DATOS (Trade_Ledger)
        if(g_dbManager != NULL && g_dbManager.IsInitialized())
        {
            string modelId = UseDynamicAnalysis ? "EURUSD_Dynamic_v1.0" : (UseModel1 ? "EURUSD_Classic_v1.0" : "EURUSD_Advanced_v1.0");
            string reason = "Señal del " + orderType;
            
            // Enviamos el Trade al Ledger. El PnL inicialmente es 0.0 (se actualizará al cerrar si diseñamos la lógica)
            bool dbSaved = g_dbManager.SaveTradeToLedger(TimeCurrent(), orderType, lots, entryPrice, stopLoss, takeProfit, 0.0, reason);
            if(!dbSaved) Print("⚠️ Advertencia: No se pudo guardar la apertura en el Ledger de la Base de Datos");
        }
        
        Print("✅ ", orderType, " orden ejecutada - Lotes: ", lots, " SL: ", stopLoss, " TP: ", takeProfit);
    }
    else
    {
        if (g_logger != NULL)
            g_logger.LogMessage("ERROR", "Error ejecutando orden " + orderType + " (Revise el Journal para ver el error exacto del bróker)");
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
    panelText += "📊 EUR/USD Advanced Trading System v1.1\n";
    panelText += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n";
    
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
    panelText += "$" + DoubleToString(AccountInfoDouble(ACCOUNT_BALANCE), 2) + "\n";
    panelText += "$" + DoubleToString(AccountInfoDouble(ACCOUNT_EQUITY), 2) + "\n";
    panelText += "Trades Hoy: " + IntegerToString(g_dailyTrades) + "\n";
    panelText += "P&L Hoy: $" + DoubleToString(g_dailyProfit, 2) + "\n";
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
    
    // Mostrar estado del modo sin límites
    panelText += "\n🔄 ESTADO DE OPERACIÓN\n";
    if (g_unlimitedModeActivated)
    {
        panelText += "🔄 MODO SIN LÍMITES: ACTIVO ✅\n";
        panelText += "Activado: " + TimeToString(g_unlimitedActivationTime) + "\n";
        panelText += "Balance Inicial: $" + DoubleToString(g_unlimitedStartBalance, 2) + "\n";
        panelText += "P&L Acumulado: $" + DoubleToString(g_dailyProfit, 2) + "\n";
        panelText += "Trades Totales: " + IntegerToString(g_dailyTrades) + "\n";
    }
    else
    {
        panelText += "🔒 MODO CON LÍMITES: ACTIVO 📊\n";
        panelText += "Límite actual: " + IntegerToString(g_riskManager.GetConfig().maxTradesPerDay) + " trades\n";
    }
    
    // Botones de control
    panelText += "\n🎛️ CONTROL MANUAL\n";
    panelText += "[1] Activar Modo Sin Límites\n";
    if (g_unlimitedModeActivated)
    {
        panelText += "[2] Detener Modo Sin Límites\n";
    }
    else
    {
        panelText += "[2] ❌ DESACTIVADO\n";
    }
    panelText += "[3] Resetear Modo Manual en Panel\n";
    
    panelText += "\n🔑 TOKEN DE SEGURIDAD: " + UnlimitedModeActivationToken + "\n";
    
    // Mostrar análisis dinámico o multi-timeframe según el modo
    if (UseDynamicAnalysis && g_dynamicEngine != NULL)
    {
        ShowDynamicAnalysis(panelText);
    }
    else if (g_mtEngine != NULL && UseMultiTimeframe)
    {
        panelText += "\n📈 TENDENCIA MULTI-TIMEFRAME\n";
        panelText += g_mtEngine.GetTrendSummary() + "\n";
    //    panelText += "Fuerza: " + DoubleToString(g_mtEngine.getTrendStrength() * 100, 1) + "%\n";
    }
    
    // Mostrar indicadores actuales solo para modelos estáticos
    if (!UseDynamicAnalysis)
    {
        ShowCurrentIndicators(panelText);
    }
    
    panelText += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n";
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
//| Inicialización del gestor de base de datos                       |
//+------------------------------------------------------------------+
bool InitializeDatabaseManager()
{
    // Limpiar datos si estamos en modo tester
    if(MQLInfoInteger(MQL_TESTER))
    {
        Print("🧹 Modo Tester detectado - Limpiando datos previos");
        // La limpieza se hará después de crear el gestor
    }
    
    // Crear gestor de base de datos
    g_dbManager = new CDatabaseManager();
    
    // Generar ID único para este modelo basado en configuración
    string modelId = "";
    if(UseDynamicAnalysis)
        modelId = "EURUSD_Dynamic_v1.0";
    else
        modelId = UseModel1 ? "EURUSD_Classic_v1.0" : "EURUSD_Advanced_v1.0";
    
    // Inicializar base de datos
    if(!g_dbManager.Init(modelId))
    {
        Print("❌ Error inicializando base de datos con ID: ", modelId);
        delete g_dbManager;
        g_dbManager = NULL;
        return false;
    }
    
    // Limpiar datos si estamos en modo tester
    if(MQLInfoInteger(MQL_TESTER))
    {
        g_dbManager.ClearTestData();
        g_dbManager.VacuumDatabase();
        Print("🧹 Datos de tester limpiados y BD optimizada");
    }
    
    // Guardar metadatos del modelo
    string executionMode = UseDynamicAnalysis ? "DYNAMIC_ANALYSIS" : 
                           (UseModel1 ? "CLASSIC_TREND" : "ADVANCED_TREND");
    
    if(!g_dbManager.SaveModelMeta(executionMode, MaxRiskPercent))
    {
        Print("⚠️ Advertencia: No se pudieron guardar metadatos del modelo");
    }
    
    Print("✅ Base de datos inicializada correctamente");
    Print("📊 Modelo ID: ", modelId);
    Print("🔄 Modo ejecución: ", executionMode);
    Print("💾 Registros BD: ", g_dbManager.GetRecordCount("Market_Context"));
    
    return true;
}

//+------------------------------------------------------------------+
//| Inicialización del gestor de riesgo con bootstrapping             |
//+------------------------------------------------------------------+
bool InitializeRiskManagerWithBootstrapping()
{
    // Configuración inicial del risk manager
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
    g_riskConfig.maxSpread = MaxSpreadPips;  // Mantener como fallback
    g_riskConfig.minATR = MinATR;          // Mantener como fallback
    g_riskConfig.maxATR = MaxATR;          // Mantener como fallback
    
    // Configuraciones de modo flexible
    g_riskConfig.enableDailyLimit = EnableDailyLimit;
    g_riskConfig.enableUnlimitedMode = EnableUnlimitedMode;
    g_riskConfig.executionMethod = ExecutionMethod;
    g_riskConfig.unlimitedModeDailyLossLimit = UnlimitedModeDailyLossLimit;
    g_riskConfig.unlimitedModeMaxConsecutive = UnlimitedModeMaxConsecutive;
    g_riskConfig.unlimitedModeDrawdownLimit = UnlimitedModeDrawdownLimit;
    g_riskConfig.unlimitedModeActivationToken = UnlimitedModeActivationToken;
    
    // Crear e inicializar el risk manager
    g_riskManager = new CAdvancedRiskManager();
    g_riskManager.Init(g_riskConfig);
    
    // Inicializar buffers dinámicos en memoria RAM
    g_riskManager.InitializeDynamicBuffers(100);
    
    // PASO 2: HIDRATACIÓN DE MEMORIA DESDE BD
    if(g_dbManager != NULL && g_dbManager.IsInitialized())
    {
        Print("💾 Iniciando hidratación de memoria desde base de datos...");
        
        double spreadHistory[];
        double atrHistory[];
        int cyclePhases[];
        
        // Cargar últimos 100 registros
        if(g_dbManager.LoadMarketContext(spreadHistory, atrHistory, cyclePhases, 100))
        {
            // Hidratar buffers del risk manager con datos históricos
            for(int i = 0; i < ArraySize(spreadHistory); i++)
            {
                g_riskManager.AddMarketData(spreadHistory[i], atrHistory[i], cyclePhases[i]);
            }
            
            // Recalcular umbrales dinámicos con datos históricos
            g_riskManager.RecalculateDynamicThresholds();
            
            Print("✅ Memoria hidratada con ", ArraySize(spreadHistory), " registros históricos");
            Print("🧠 El bot arranca con memoria pre-calentada");
        }
        else
        {
            Print("⚠️ No hay datos históricos en BD - El bot aprenderá desde cero");
        }
    }
    else
    {
        Print("⚠️ Base de datos no disponible - Usando umbrales configurados");
    }
    
    // Mostrar información del estado actual
    string modeText = g_riskConfig.enableUnlimitedMode ? 
                     "🔄 MODO SIN LÍMITE ACTIVADO" : 
                     "🔒 MODO CON LÍMITES ACTIVO";
    Print("🎯 ", modeText);
    Print("📊 Límite diario: ", g_riskConfig.enableDailyLimit ? "ACTIVADO" : "DESACTIVADO");
    Print("🔓 Trades máx/día: ", IntegerToString(g_riskConfig.maxTradesPerDay));
    
    // Mostrar estado de los umbrales dinámicos
    if(g_riskManager != NULL)
    {
        Print("📊 Umbral Spread: ", DoubleToString(g_riskManager.GetDynamicSpreadThreshold(), 1), " pips (DINÁMICO)");
        Print("📈 Rango ATR: ", DoubleToString(g_riskManager.GetDynamicATRMin() * 10000, 1), 
              "-", DoubleToString(g_riskManager.GetDynamicATRMax() * 10000, 1), " pips (DINÁMICO)");
    }
    
    return true;
}

//+------------------------------------------------------------------+
//| Trade Transaction function (RADAR DE CIERRES DE OPERACIONES)     |
//+------------------------------------------------------------------+
void OnTradeTransaction(const MqlTradeTransaction& trans,
                        const MqlTradeRequest& request,
                        const MqlTradeResult& result)
{
    // Solo nos interesan las "Transacciones de Historial" (Deals) que cierran posiciones (OUT)
    if(trans.type == TRADE_TRANSACTION_DEAL_ADD)
    {
        if(HistoryDealSelect(trans.deal))
        {
            long dealEntry = HistoryDealGetInteger(trans.deal, DEAL_ENTRY);
            
            // DEAL_ENTRY_OUT significa que una posición acaba de ser cerrada (TP, SL o Manual)
            if(dealEntry == DEAL_ENTRY_OUT)
            {
                double profit = HistoryDealGetDouble(trans.deal, DEAL_PROFIT);
                double exitPrice = HistoryDealGetDouble(trans.deal, DEAL_PRICE);
                datetime exitTime = (datetime)HistoryDealGetInteger(trans.deal, DEAL_TIME);
                
                // Actualizar las métricas internas
                if(g_riskManager != NULL)
                {
                    bool isWin = (profit > 0);
                    g_riskManager.UpdateMetricsAfterTrade(profit, isWin);
                }
                
                // 💾 Actualizar la base de datos con el Profit Real!
                if(g_dbManager != NULL && g_dbManager.IsInitialized())
                {
                    g_dbManager.UpdateTradeExit(exitTime, profit, exitPrice);
                }
            }
        }
    }
}

//+------------------------------------------------------------------+
