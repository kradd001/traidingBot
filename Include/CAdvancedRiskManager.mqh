//+------------------------------------------------------------------+
//|                                         CAdvancedRiskManager.mqh |
//|                                  Copyright 2026, Miguel Ángel Vargas |
//|                                   Advanced Risk Management System |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, Miguel Ángel Vargas"
#property link      "Advanced Risk Management for EUR/USD Trading System"

#include <Trade\Trade.mqh>

//--- Declaración adelantada para usar el logger
class CTradeLogger;

//--- Enumeración de estados de riesgo
enum ENUM_RISK_STATE
{
    RISK_SAFE,           // Sin riesgo, operación normal
    RISK_CAUTION,        // Precaución, reducir tamaño
    RISK_DANGER,         // Peligro, solo operaciones pequeñas
    RISK_CRITICAL        // Crítico, detener trading
};

//--- Estructura de métricas de riesgo
struct SRiskMetrics
{
    double currentDrawdown;        // Drawdown actual
    double dailyPL;              // P&L diario
    double weeklyPL;             // P&L semanal
    int consecutiveLosses;       // Pérdidas consecutivas
    double maxLoss;              // Pérdida máxima
    double maxProfit;            // Ganancia máxima
    double winRate;             // Tasa de ganancias
    double avgRiskPerTrade;     // Riesgo promedio
    datetime lastTradeTime;      // Último tiempo de trade
    int tradesToday;            // Trades hoy
    int tradesThisWeek;         // Trades esta semana
};

//--- Enumeración de métodos de ejecución
enum ENUM_EXECUTION_METHOD
{
    EXECUTION_SIMPLE,      // Método simple mejorado (actual)
    EXECUTION_ADVANCED,   // Método avanzado actual
    EXECUTION_EAUTILS     // Wrapper compatible EAUtils
};

//--- Estructura de configuración de riesgo flexible
struct SRiskConfig
{
    double maxRiskPercent;       
    double maxDailyLoss;         
    double dailyProfitTarget;    
    double maxDrawdownPercent;   
    double maxRiskPerDay;        
    int maxTradesPerDay;        
    int maxTradesPerWeek;       
    double minAccountBalance;   
    double equityStopPercent;    
    double timeStopHours;       
    double newsFilterMinutes;    
    double maxSpread;            
    double minATR;               // Volatilidad mínima aceptable
    double maxATR;               // Volatilidad máxima aceptable
    bool enableDailyLimit;       
    bool enableUnlimitedMode;     
    ENUM_EXECUTION_METHOD executionMethod; 
    double unlimitedModeDailyLossLimit; 
    int unlimitedModeMaxConsecutive; 
    double unlimitedModeDrawdownLimit; 
    string unlimitedModeActivationToken; 
};

//--- Estructura de métricas de ejecución por método
struct SExecutionMetrics
{
    double totalRiskTaken;        // Riesgo total tomado
    double totalProfitEarned;      // Ganancia total obtenida
    double averageRiskPerTrade;   // Riesgo promedio por trade
    double winRateWithMethod;     // Tasa de ganancias del método
    int totalTradesWithMethod;   // Total trades con método
    double recoveryFactor;      // Factor de recuperación
    int consecutiveWins;         // Victorias consecutivas
    int consecutiveLosses;        // Pérdidas consecutivas
    double sharpeRatio;         // Ratio de Sharpe
    double maxDrawdownPercent;   // Drawdown máximo %
};

class CAdvancedRiskManager
{
private:
    SRiskMetrics         m_metrics;           // Métricas actuales
    SRiskConfig          m_config;           // Configuración
    CTrade               m_trade;             // Objeto de trading
    ENUM_RISK_STATE      m_currentState;      // Estado actual de riesgo
    datetime             m_startOfDay;        // Inicio del día
    datetime             m_startOfWeek;       // Inicio de la semana
    double               m_dailyStartBalance;  // Balance inicio del día
    double               m_weeklyStartBalance; // Balance inicio de semana
    double               m_peakBalance;       // Balance pico
    double               m_initialBalance;     // Balance inicial
    
    //--- Buffers dinámicos en memoria RAM
    double               m_spreadHistory[];    // Historial de spread (circular)
    double               m_atrHistory[];      // Historial de ATR (circular)
    int                  m_cyclePhases[];      // Fases de ciclo correspondientes
    int                  m_historySize;       // Tamaño máximo del buffer
    int                  m_currentIndex;       // Índice circular actual
    int                  m_dataCount;          // Cantidad de datos válidos
    
    //--- Umbrales dinámicos calculados
    double               m_dynamicSpreadThreshold;  // Umbral de spread dinámico
    double               m_dynamicATRMin;           // ATR mínimo dinámico
    double               m_dynamicATRMax;           // ATR máximo dinámico
    double               m_dynamicAvgSpread;        // Media móvil de spread
    double               m_dynamicAvgATR;           // Media móvil de ATR
    
    //--- Variables para modo sin límites
    datetime             m_unlimitedStartTime;     // Inicio del modo sin límites
    double               m_unlimitedStartBalance;  // Balance al inicio del modo sin límites
    double               m_unlimitedMaxDrawdown;   // Máximo drawdown en modo sin límites
    int                  m_unlimitedTotalTrades;   // Total de trades en modo sin límites
    double               m_unlimitedProfitLoss;   // P&L acumulado en modo sin límites
    string               m_unlimitedStopReason;   // Razón de parada en modo sin límites
    
    //--- Logger
    CTradeLogger*        m_logger;
    
    //--- Métodos privados
    void UpdateMetrics();
    void CalculateDrawdown();
    void UpdateDailyPL();
    void UpdateWeeklyPL();
    ENUM_RISK_STATE CalculateRiskState();
    bool IsNewsTime();
    double GetOptimalLotSize(double riskAmount, double stopLossPips);
    double GetVolatilityAdjustedRisk();
    
    //--- Métodos para modo sin límites
    bool ShouldStopUnlimitedMode();
    string GetUnlimitedStopReason();
    bool EvaluatePerformanceWindow();
    void ResetUnlimitedMode();
    void InitializeUnlimitedModeMetrics();
    
public:
    //--- Constructor/Destructor
    CAdvancedRiskManager();
    ~CAdvancedRiskManager();
    
    //--- Inicialización
    void Init(SRiskConfig &config);
    void SetLoggerReference(CTradeLogger* logger) { m_logger = logger; }
    
    //--- Métodos dinámicos auto-ajustables (¡AHORA SON PÚBLICOS!)
    void InitializeDynamicBuffers(int bufferSize = 100);
    void AddMarketData(double spread, double atr, int cyclePhase);
    void RecalculateDynamicThresholds();
    double GetCurrentSpread();
    double GetCurrentATR();
    double GetDynamicSpreadThreshold();
    double GetDynamicATRMin();
    double GetDynamicATRMax();
    
    //--- Métodos principales de gestión de riesgo
    bool CanTrade();
    bool ValidateTrade(double price, double stopLoss);
    double CalculatePositionSize(double entryPrice, double stopLoss);
    double CalculateStopLoss(double entryPrice, int orderType);
    double CalculateTakeProfit(double entryPrice, double stopLoss, int orderType);
    
    //--- Gestión de posiciones
    bool OpenPosition(int orderType, double volume, double price, double sl, double tp, string comment = "");
    void CloseAllPositions(string reason = "");
    void ManageOpenPositions();
    bool ModifyStopLoss(ulong ticket, double newSL);
    bool SetTrailingStop();
    
    //--- Información y estados
    ENUM_RISK_STATE GetCurrentRiskState() { return m_currentState; }
    SRiskMetrics GetMetrics() { return m_metrics; }
    SRiskConfig GetConfig() { return m_config; }
    
    //--- Reportes y logging
    void LogRiskState();
    string GetRiskReport();
    void UpdateMetricsAfterTrade(double profit, bool isWin);
    
    //--- Validaciones
    bool IsWithinTimeWindow();
    bool IsSpreadAcceptable();
    bool IsVolatilityAcceptable();
    bool HasEnoughMargin(double volume);
    
    //--- Setters y métodos para modo sin límites
    void SetConfig(SRiskConfig &config) { m_config = config; }
    void UpdateDailyTarget(double newTarget) { m_config.dailyProfitTarget = newTarget; }
    
    void SetUnlimitedMode(bool enabled, double dailyLossLimit = 50.0, int maxConsecutive = 6, double drawdownLimit = 10.0)
    {
        m_config.enableUnlimitedMode = enabled;
        m_config.unlimitedModeDailyLossLimit = dailyLossLimit;
        m_config.unlimitedModeMaxConsecutive = maxConsecutive;
        m_config.unlimitedModeDrawdownLimit = drawdownLimit;
        
        if (enabled && m_unlimitedStartTime == 0)
            InitializeUnlimitedModeMetrics();
    }
    
    void EnableDailyLimit(bool enabled)
    {
        m_config.enableDailyLimit = enabled;
        if (!enabled)
            m_config.maxTradesPerDay = 9999; 
        else
            m_config.maxTradesPerDay = 4; 
    }
    
    void ToggleUnlimitedMode()
    {
        m_config.enableUnlimitedMode = !m_config.enableUnlimitedMode;
        
        if (m_config.enableUnlimitedMode && m_unlimitedStartTime == 0)
        {
            InitializeUnlimitedModeMetrics();
            Print("🔄 Modo SIN LÍMITES activado");
        }
        else if (!m_config.enableUnlimitedMode)
        {
            ResetUnlimitedMode();
        }
    }
    
    void StopUnlimitedMode(string reason = "Manual")
    {
        if (m_config.enableUnlimitedMode)
        {
            m_unlimitedStopReason = reason;
            ResetUnlimitedMode();
            Print("🔴 Modo sin límites detenido: " + reason);
        }
    }
    
    //--- Información de modo sin límites
    bool IsUnlimitedModeActive() { return m_config.enableUnlimitedMode; }
    string GetUnlimitedModeStatus()
    {
        if (!m_config.enableUnlimitedMode)
            return "Modo con límite diario";
        
        string status = "Modo SIN LÍMITES activado\n";
        status += StringFormat("Duración: %s\n", TimeToString(TimeCurrent() - m_unlimitedStartTime));
        status += StringFormat("Trades: %d\n", m_unlimitedTotalTrades);
        status += StringFormat("P&L: $%.2f\n", m_unlimitedProfitLoss);
        status += StringFormat("Drawdown: %.2f%%\n", m_unlimitedMaxDrawdown);
        
        if (m_unlimitedStopReason != "")
            status += "Parada: " + m_unlimitedStopReason;
        
        return status;
    }
    
    void SetExecutionMethod(ENUM_EXECUTION_METHOD method)
    {
        m_config.executionMethod = method;
    }
    
    SExecutionMetrics GetExecutionMetrics();
    string GetExecutionReport();
    string GetComprehensiveReport();
    void LogComprehensiveStatus();
};

// ... Constructor, Destructor, Init, UpdateMetrics, CalculateDrawdown, UpdateDailyPL, UpdateWeeklyPL, CalculateRiskState, CanTrade, IsWithinTimeWindow se mantienen igual ...
//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CAdvancedRiskManager::CAdvancedRiskManager()
{
    m_currentState = RISK_SAFE;
    m_startOfDay = 0;
    m_startOfWeek = 0;
    m_dailyStartBalance = 0;
    m_weeklyStartBalance = 0;
    m_peakBalance = 0;
    m_initialBalance = 0;
    
    // Inicializar variables de modo sin límites
    m_unlimitedStartTime = 0;
    m_unlimitedStartBalance = 0;
    m_unlimitedMaxDrawdown = 0.0;
    m_unlimitedTotalTrades = 0;
    m_unlimitedProfitLoss = 0.0;
    m_unlimitedStopReason = "";
    
    m_logger = NULL;
    
    ZeroMemory(m_metrics);
    ZeroMemory(m_config);
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CAdvancedRiskManager::~CAdvancedRiskManager()
{
}

//+------------------------------------------------------------------+
//| Inicialización con configuración                                 |
//+------------------------------------------------------------------+
void CAdvancedRiskManager::Init(SRiskConfig &config)
{
    m_config = config;
    m_initialBalance = AccountInfoDouble(ACCOUNT_BALANCE);
    m_peakBalance = m_initialBalance;
    
    // Inicializar tiempos
    MqlDateTime dt;
    TimeToStruct(TimeCurrent(), dt);
    
    m_startOfDay = StringToTime(IntegerToString(dt.year) + "." + 
                               IntegerToString(dt.mon, 2) + "." + 
                               IntegerToString(dt.day, 2) + " 05:30");
    
    dt.day = dt.day - (dt.day_of_week == 0 ? 6 : dt.day_of_week - 1);
    m_startOfWeek = StringToTime(IntegerToString(dt.year) + "." + 
                                IntegerToString(dt.mon, 2) + "." + 
                                IntegerToString(dt.day, 2) + " 05:30");
    
    m_dailyStartBalance = AccountInfoDouble(ACCOUNT_BALANCE);
    m_weeklyStartBalance = AccountInfoDouble(ACCOUNT_BALANCE);
    
    UpdateMetrics();
}

//+------------------------------------------------------------------+
//| Actualización de métricas                                        |
//+------------------------------------------------------------------+
void CAdvancedRiskManager::UpdateMetrics()
{
    double currentBalance = AccountInfoDouble(ACCOUNT_BALANCE);
    
    if (currentBalance > m_peakBalance)
        m_peakBalance = currentBalance;
    
    CalculateDrawdown();
    UpdateDailyPL();
    UpdateWeeklyPL();
    
    m_currentState = CalculateRiskState();
}

//+------------------------------------------------------------------+
//| Cálculo de drawdown                                              |
//+------------------------------------------------------------------+
void CAdvancedRiskManager::CalculateDrawdown()
{
    double currentEquity = AccountInfoDouble(ACCOUNT_EQUITY);
    if (m_peakBalance > 0)
        m_metrics.currentDrawdown = ((m_peakBalance - currentEquity) / m_peakBalance) * 100.0;
    else
        m_metrics.currentDrawdown = 0.0;
}

//+------------------------------------------------------------------+
//| Actualización de P&L diario con Reset Total a las 00:00          |
//+------------------------------------------------------------------+
void CAdvancedRiskManager::UpdateDailyPL()
{
    double currentBalance = AccountInfoDouble(ACCOUNT_BALANCE);
    
    if (TimeCurrent() >= m_startOfDay + 86400) // 24 horas
    {
        MqlDateTime dt;
        TimeToStruct(TimeCurrent(), dt);
        m_startOfDay = StringToTime(IntegerToString(dt.year) + "." + 
                                   IntegerToString(dt.mon, 2) + "." + 
                                   IntegerToString(dt.day, 2) + " 05:30");
        m_dailyStartBalance = currentBalance;
        
        m_metrics.tradesToday = 0;
        m_metrics.dailyPL = 0.0;
        m_metrics.maxLoss = 0.0;
        m_metrics.consecutiveLosses = 0;
        m_currentState = RISK_SAFE; 
        
        Print("🔄 RIESGO RESETEADO: Nuevo día iniciado desde cero.");
    }
    
    m_metrics.dailyPL = currentBalance - m_dailyStartBalance;
}

//+------------------------------------------------------------------+
//| Actualización de P&L semanal                                     |
//+------------------------------------------------------------------+
void CAdvancedRiskManager::UpdateWeeklyPL()
{
    double currentBalance = AccountInfoDouble(ACCOUNT_BALANCE);
    
    if (TimeCurrent() >= m_startOfWeek + 604800) // 7 días
    {
        MqlDateTime dt;
        TimeToStruct(TimeCurrent(), dt);
        dt.day = dt.day - (dt.day_of_week == 0 ? 6 : dt.day_of_week - 1);
        m_startOfWeek = StringToTime(IntegerToString(dt.year) + "." + 
                                    IntegerToString(dt.mon, 2) + "." + 
                                    IntegerToString(dt.day, 2) + " 05:30");
        m_weeklyStartBalance = currentBalance;
        m_metrics.tradesThisWeek = 0;
    }
    
    m_metrics.weeklyPL = currentBalance - m_weeklyStartBalance;
}

//+------------------------------------------------------------------+
//| Cálculo del estado de riesgo                                     |
//+------------------------------------------------------------------+
ENUM_RISK_STATE CAdvancedRiskManager::CalculateRiskState()
{
    if (m_metrics.currentDrawdown >= m_config.maxDrawdownPercent)
        return RISK_CRITICAL;
    
    if (m_metrics.dailyPL <= -m_config.maxDailyLoss)
        return RISK_CRITICAL;
    
    if (AccountInfoDouble(ACCOUNT_EQUITY) < m_config.minAccountBalance)
        return RISK_CRITICAL;
    
    if (m_metrics.currentDrawdown >= m_config.maxDrawdownPercent * 0.7)
        return RISK_DANGER;
    
    if (m_metrics.dailyPL <= -m_config.maxDailyLoss * 0.7)
        return RISK_DANGER;
    
    if (m_metrics.currentDrawdown >= m_config.maxDrawdownPercent * 0.4)
        return RISK_CAUTION;
    
    if (m_metrics.consecutiveLosses >= 3)
        return RISK_CAUTION;
    
    if (m_metrics.dailyPL >= m_config.dailyProfitTarget)
        return RISK_CAUTION; 
    
    return RISK_SAFE;
}

//+------------------------------------------------------------------+
//| Verificación si es posible operar                                |
//+------------------------------------------------------------------+
bool CAdvancedRiskManager::CanTrade()
{
    UpdateMetrics();
    
    if (m_currentState == RISK_CRITICAL)
    {
        string reason = "Motivo desconocido";
        if (m_metrics.currentDrawdown >= m_config.maxDrawdownPercent)
            reason = StringFormat("Drawdown (Actual: %.2f%% | Límite: %.2f%%)", m_metrics.currentDrawdown, m_config.maxDrawdownPercent);
        else if (m_metrics.dailyPL <= -m_config.maxDailyLoss)
            reason = StringFormat("Pérdida Diaria (Actual: -$%.2f | Límite: -$%.2f)", MathAbs(m_metrics.dailyPL), m_config.maxDailyLoss);
        else if (AccountInfoDouble(ACCOUNT_EQUITY) < m_config.minAccountBalance)
            reason = StringFormat("Balance bajo (Actual: $%.2f | Mínimo: $%.2f)", AccountInfoDouble(ACCOUNT_EQUITY), m_config.minAccountBalance);
            
        PrintFormat("❌ CRITICAL: Trading detenido -> %s", reason);
        return false;
    }
    
    if (!m_config.enableUnlimitedMode)
    {
        if (m_metrics.tradesToday >= m_config.maxTradesPerDay)
        {
            Print("❌ LÍMITE: Máximo de trades diarios alcanzado: ", m_metrics.tradesToday);
            return false;
        }
    }
    else
    {
        if (ShouldStopUnlimitedMode())
        {
            string reason = GetUnlimitedStopReason();
            Print("🔄 LÍMITE AUTOMÁTICO: ", reason);
            return false;
        }
    }
    
    if (m_metrics.tradesThisWeek >= m_config.maxTradesPerWeek)
    {
        Print("❌ LÍMITE: Máximo de trades semanales alcanzado: ", m_metrics.tradesThisWeek);
        return false;
    }
    
    if (m_metrics.dailyPL >= m_config.dailyProfitTarget)
    {
        Print("✅ OBJETIVO: Meta de ganancia diaria alcanzada: $", m_metrics.dailyPL);
        return false;
    }
    
    if (!IsWithinTimeWindow())
    {
        Print("❌ TIEMPO: Fuera de ventana de trading permitida");
        return false;
    }
    
    if (!IsSpreadAcceptable())
    {
        return false;
    }
    
    if (!IsVolatilityAcceptable())
    {
        return false;
    }
    
    if (m_config.newsFilterMinutes > 0 && IsNewsTime())
    {
        Print("❌ NOTICIAS: Período de noticias de alto impacto");
        return false;
    }
    
    return true;
}

//+------------------------------------------------------------------+
//| Verificación de ventana de tiempo                                |
//+------------------------------------------------------------------+
bool CAdvancedRiskManager::IsWithinTimeWindow()
{
    return true; // Simplificado por la petición
}

//+------------------------------------------------------------------+
//| Verificación de spread aceptable con Print de Auditoría          |
//+------------------------------------------------------------------+
bool CAdvancedRiskManager::IsSpreadAcceptable()
{
    double spread = GetCurrentSpread();
    
    // Usar umbral dinámico si hay datos suficientes, si no usar el configurado
    double dynamicThreshold = GetDynamicSpreadThreshold();
    double maxSpread = (m_dataCount >= 10) ? dynamicThreshold : m_config.maxSpread;
    
    bool isAcceptable = (spread <= maxSpread);
    
    if(!isAcceptable)
    {
        string thresholdType = (m_dataCount >= 10) ? "DINÁMICO" : "CONFIGURADO";
        PrintFormat("❌ SPREAD (%s): Actual %.1f pips | Umbral Max %.1f pips | Datos: %d", 
                    thresholdType, spread, maxSpread, m_dataCount);
    }
    
    return isAcceptable;
}

//+------------------------------------------------------------------+
//| Verificación de volatilidad aceptable con Print de Auditoría     |
//+------------------------------------------------------------------+
bool CAdvancedRiskManager::IsVolatilityAcceptable()
{
    double currentATR = GetCurrentATR();
    
    if (currentATR <= 0)
        return true; 
    
    // Usar umbrales dinámicos si hay datos suficientes, si no usar los configurados
    double dynamicMin = GetDynamicATRMin();
    double dynamicMax = GetDynamicATRMax();
    
    double minATR = (m_dataCount >= 10) ? dynamicMin : m_config.minATR;
    double maxATR = (m_dataCount >= 10) ? dynamicMax : m_config.maxATR;
    
    bool isAcceptable = (currentATR >= minATR && currentATR <= maxATR);
    
    if(!isAcceptable)
    {
        string thresholdType = (m_dataCount >= 10) ? "DINÁMICO" : "CONFIGURADO";
        PrintFormat("❌ VOLATILIDAD (%s): ATR Actual %.6f | Rango %.6f - %.6f pips | Datos: %d", 
                    thresholdType, currentATR, minATR, maxATR, m_dataCount);
    }
    
    return isAcceptable;
}

//+------------------------------------------------------------------+
//| Verificación de tiempo de noticias                               |
//+------------------------------------------------------------------+
bool CAdvancedRiskManager::IsNewsTime()
{
    MqlDateTime dt;
    TimeToStruct(TimeCurrent(), dt);
    
    if (dt.day_of_week == 5 && dt.day <= 7 && dt.hour >= 13 && dt.hour <= 14)
        return true;
    
    return false;
}

//+------------------------------------------------------------------+
//| Cálculo de tamaño de posición (CON AUDITORÍA)                    |
//+------------------------------------------------------------------+
double CAdvancedRiskManager::CalculatePositionSize(double entryPrice, double stopLoss)
{
    if (stopLoss <= 0 || entryPrice <= 0)
    {
        PrintFormat("❌ LOTE 0: Precios inválidos - Entry: %.5f | SL: %.5f", entryPrice, stopLoss);
        return 0.0;
    }
    
    double pipValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
    double point = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
    
    if(pipValue <= 0 || point <= 0)
    {
        PrintFormat("❌ LOTE 0: Datos de broker inválidos - PipValue: %.5f | Point: %.5f", pipValue, point);
        return 0.0;
    }

    double stopLossDistance = MathAbs(entryPrice - stopLoss);
    double stopLossPips = stopLossDistance / point;

    double riskMultiplier = 1.0;
    switch (m_currentState)
    {
        case RISK_CAUTION: riskMultiplier = 0.5; break;
        case RISK_DANGER:  riskMultiplier = 0.25; break;
        case RISK_CRITICAL: return 0.0;
    }
    
    double volatilityAdjustedRisk = GetVolatilityAdjustedRisk();
    double riskAmount = AccountInfoDouble(ACCOUNT_BALANCE) * 
                       (m_config.maxRiskPercent / 100.0) * 
                       riskMultiplier * 
                       volatilityAdjustedRisk;
    
    double positionSize = riskAmount / (stopLossPips * pipValue);
    
    double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
    double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
    double stepLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
    
    positionSize = MathFloor(positionSize / stepLot) * stepLot;
    
    if(positionSize < minLot)
    {
        PrintFormat("❌ LOTE 0: Lote calculado (%.3f) es menor que el mínimo del broker (%.2f). SL lejano (%.1f pips) o Balance bajo.", positionSize, minLot, stopLossPips);
        return 0.0;
    }
    
    positionSize = MathMin(positionSize, maxLot);
    
    if (!HasEnoughMargin(positionSize))
    {
        positionSize *= 0.8; 
        positionSize = MathFloor(positionSize / stepLot) * stepLot;
        
        if (positionSize < minLot || !HasEnoughMargin(positionSize))
        {
            PrintFormat("❌ LOTE 0: Margen insuficiente para abrir %.2f lotes.", positionSize);
            return 0.0;
        }
    }
    
    PrintFormat("✅ Lote Exitoso: %.2f | Riesgo USD: $%.2f | SL: %.1f pips", positionSize, riskAmount, stopLossPips);
    return positionSize;
}

//+------------------------------------------------------------------+
//| Ajuste de riesgo por volatilidad                                 |
//+------------------------------------------------------------------+
double CAdvancedRiskManager::GetVolatilityAdjustedRisk()
{
    double atr[1];
    if (CopyBuffer(iATR(_Symbol, PERIOD_CURRENT, 14), 0, 0, 1, atr) <= 0)
        return 1.0;
    
    double currentATR = atr[0];
    double avgATR = 0.0012; 
    
    if (currentATR > avgATR * 1.5)
        return 0.7; 
    else if (currentATR < avgATR * 0.7)
        return 1.2; 
    
    return 1.0;
}

//+------------------------------------------------------------------+
//| Verificación de márgenes suficientes                             |
//+------------------------------------------------------------------+
bool CAdvancedRiskManager::HasEnoughMargin(double volume)
{
    double marginRequired = 0;
    if (!OrderCalcMargin(ORDER_TYPE_BUY, _Symbol, volume, SymbolInfoDouble(_Symbol, SYMBOL_ASK), marginRequired))
        return false;
    
    double freeMargin = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
    
    return (freeMargin >= marginRequired * 1.5); 
}

//+------------------------------------------------------------------+
//| MEJORA: Cálculo de Stop Loss DINÁMICO (Basado en ATR)            |
//+------------------------------------------------------------------+
double CAdvancedRiskManager::CalculateStopLoss(double entryPrice, int orderType)
{
    double stoploss = 0.0;
    
    // Si tenemos datos en memoria, calculamos basado en el ATR (volatilidad)
    double currentATR = GetCurrentATR();
    double stopDistance = (currentATR > 0) ? (currentATR * 1.5) : (entryPrice * 0.004); // Fallback al 0.4%
    
    if (orderType == ORDER_TYPE_BUY || orderType == 0 || orderType == 1) 
    {
        stoploss = NormalizeDouble(entryPrice - stopDistance, _Digits); 
    }
    else // SELL
    {
        stoploss = NormalizeDouble(entryPrice + stopDistance, _Digits); 
    }
    
    return stoploss;
}

//+------------------------------------------------------------------+
//| MEJORA: Cálculo de Take Profit DINÁMICO (Basado en ATR)          |
//+------------------------------------------------------------------+
double CAdvancedRiskManager::CalculateTakeProfit(double entryPrice, double stopLoss, int orderType)
{
    double takeprofit = 0.0;
    
    // El TP es 1.5 veces el tamaño del StopLoss dinámico (Risk/Reward de 1:1.5)
    double stopDistance = MathAbs(entryPrice - stopLoss);
    double tpDistance = (stopDistance > 0) ? (stopDistance * 1.5) : (entryPrice * 0.006); // Fallback al 0.6%
    
    if (orderType == ORDER_TYPE_BUY || orderType == 0 || orderType == 1) 
    {
        takeprofit = NormalizeDouble(entryPrice + tpDistance, _Digits); 
    }
    else // SELL
    {
        takeprofit = NormalizeDouble(entryPrice - tpDistance, _Digits); 
    }
    
    return takeprofit;
}

//+------------------------------------------------------------------+
//| Apertura de posición con validación completa                     |
//+------------------------------------------------------------------+
bool CAdvancedRiskManager::OpenPosition(int orderType, double volume, double price, double sl, double tp, string comment = "")
{
    if (!CanTrade())
        return false;
    
    if (!ValidateTrade(price, sl))
        return false;
        
    ENUM_ORDER_TYPE mt5Type;
    
    // 🔥 CORRECCIÓN DEL BUG ASESINO 🔥
    // 1 = BUY, -1 = SELL
    if (orderType == 1 || orderType == ORDER_TYPE_BUY) 
        mt5Type = ORDER_TYPE_BUY;
    else if (orderType == -1 || orderType == ORDER_TYPE_SELL) 
        mt5Type = ORDER_TYPE_SELL;
    else 
    {
        Print("❌ Señal inválida para abrir orden: ", orderType);
        return false; 
    }
    
    // 🛡️ MANTENEMOS TU ESTRUCTURA INTACTA (Magic, IOC, Deviation)
    MqlTradeRequest request = {};
    MqlTradeResult result = {};
    
    request.action = TRADE_ACTION_DEAL;
    request.symbol = _Symbol;
    request.volume = volume;
    request.type = mt5Type; 
    request.price = price;
    request.sl = sl;
    request.tp = tp;
    request.deviation = 3;
    request.magic = 12345; 
    request.comment = comment;
    request.type_filling = ORDER_FILLING_IOC;
    
    bool success = m_trade.OrderSend(request, result);
    
    if (success)
    {
        Print("✅ Posición abierta: ", EnumToString(mt5Type), 
              " Volume: ", volume, " SL: ", sl, " TP: ", tp);
              
        m_metrics.tradesToday++;
        m_metrics.tradesThisWeek++;
        m_metrics.lastTradeTime = TimeCurrent();
    }
    else
    {
        Print("❌ Error abriendo posición: ", m_trade.ResultComment(), 
              " Código: ", m_trade.ResultRetcode());
    }
    
    return success;
}

//+------------------------------------------------------------------+
//| Validación de trade                                              |
//+------------------------------------------------------------------+
bool CAdvancedRiskManager::ValidateTrade(double price, double stopLoss)
{
    double currentPrice = (price > 0) ? price : SymbolInfoDouble(_Symbol, SYMBOL_BID);
    double stopDistance = MathAbs(currentPrice - stopLoss);
    double atr[1];
    
    if (CopyBuffer(iATR(_Symbol, PERIOD_CURRENT, 14), 0, 0, 1, atr) > 0)
    {
        if (stopDistance > atr[0] * 3.0) 
        {
            Print("❌ Stop loss demasiado lejos: ", stopDistance, " > ", atr[0] * 3.0);
            return false;
        }
        
        if (stopDistance < atr[0] * 0.5) 
        {
            Print("❌ Stop loss demasiado cerca: ", stopDistance, " < ", atr[0] * 0.5);
            return false;
        }
    }
    
    return true;
}

//+------------------------------------------------------------------+
//| Actualización después de trade                                   |
//+------------------------------------------------------------------+
void CAdvancedRiskManager::UpdateMetricsAfterTrade(double profit, bool isWin)
{
    if (isWin)
    {
        m_metrics.consecutiveLosses = 0;
        if (profit > m_metrics.maxProfit)
            m_metrics.maxProfit = profit;
    }
    else
    {
        m_metrics.consecutiveLosses++;
        double absLoss = MathAbs(profit);
        if (absLoss > m_metrics.maxLoss)
            m_metrics.maxLoss = absLoss;
    }
    
    UpdateMetrics();
}

//+------------------------------------------------------------------+
//| Reporte de estado de riesgo                                      |
//+------------------------------------------------------------------+
string CAdvancedRiskManager::GetRiskReport()
{
    string report = "";
    report += "📊 ESTADO DE RIESGO ACTUAL\n";
    report += "━━━━━━━━━━━━━━━━━━━━━━━━━━\n";
    report += "Estado: " + EnumToString(m_currentState) + "\n";
    report += "Balance: $" + DoubleToString(AccountInfoDouble(ACCOUNT_BALANCE), 2) + "\n";
    report += "Equity: $" + DoubleToString(AccountInfoDouble(ACCOUNT_EQUITY), 2) + "\n";
    report += "Drawdown: " + DoubleToString(m_metrics.currentDrawdown, 2) + "%\n";
    report += "P&L Diario: $" + DoubleToString(m_metrics.dailyPL, 2) + "\n";
    report += "P&L Semanal: $" + DoubleToString(m_metrics.weeklyPL, 2) + "\n";
    report += "Trades Hoy: " + IntegerToString(m_metrics.tradesToday) + "\n";
    report += "Pérdidas Consecutivas: " + IntegerToString(m_metrics.consecutiveLosses) + "\n";
    report += "━━━━━━━━━━━━━━━━━━━━━━━━━━\n";
    
    return report;
}

//+------------------------------------------------------------------+
//| Logging del estado de riesgo                                     |
//+------------------------------------------------------------------+
void CAdvancedRiskManager::LogRiskState()
{
    Print(GetRiskReport());
}

//+------------------------------------------------------------------+
//| Cerrar todas las posiciones                                      |
//+------------------------------------------------------------------+
void CAdvancedRiskManager::CloseAllPositions(string reason = "")
{
    for (int i = PositionsTotal() - 1; i >= 0; i--)
    {
        if (PositionGetTicket(i) > 0)
        {
            ulong ticket = PositionGetInteger(POSITION_TICKET);
            m_trade.PositionClose(ticket);
        }
    }
    
    if (reason != "")
        Print("Todas las posiciones cerradas: ", reason);
}

//+------------------------------------------------------------------+
//| Modificar Stop Loss                                              |
//+------------------------------------------------------------------+
bool CAdvancedRiskManager::ModifyStopLoss(ulong ticket, double newSL)
{
    if (!PositionSelectByTicket(ticket))
        return false;
    
    MqlTradeRequest request = {};
    MqlTradeResult result = {};
    
    request.action = TRADE_ACTION_SLTP;
    request.position = ticket;
    request.sl = newSL;
    request.tp = PositionGetDouble(POSITION_TP);
    
    return m_trade.OrderSend(request, result);
}

//+------------------------------------------------------------------+
//| Gestión de posiciones abiertas                                   |
//+------------------------------------------------------------------+
void CAdvancedRiskManager::ManageOpenPositions()
{
    // Ya está implementado en el expert principal
}

//+------------------------------------------------------------------+
//| Set Trailing Stop                                                |
//+------------------------------------------------------------------+
bool CAdvancedRiskManager::SetTrailingStop()
{
    return true;
}

//+------------------------------------------------------------------+
//| Verificación si se debe detener modo sin límites                 |
//+------------------------------------------------------------------+
bool CAdvancedRiskManager::ShouldStopUnlimitedMode()
{
    if (m_metrics.dailyPL <= -m_config.unlimitedModeDailyLossLimit)
    {
        m_unlimitedStopReason = "Pérdida diaria máxima alcanzada en modo sin límites";
        return true;
    }
    
    if (m_metrics.consecutiveLosses >= m_config.unlimitedModeMaxConsecutive)
    {
        m_unlimitedStopReason = StringFormat("Demasiadas pérdidas consecutivas (%d)", m_metrics.consecutiveLosses);
        return true;
    }
    
    if (m_metrics.currentDrawdown >= m_config.unlimitedModeDrawdownLimit)
    {
        m_unlimitedStopReason = StringFormat("Drawdown excesivo (%.2f%%)", m_metrics.currentDrawdown);
        return true;
    }
    
    if (m_metrics.dailyPL >= m_config.dailyProfitTarget * 1.5) 
    {
        m_unlimitedStopReason = "Objetivo superado, volviendo a modo normal";
        ResetUnlimitedMode();
        return false; 
    }
    
    MqlDateTime dt;
    TimeToStruct(TimeCurrent(), dt);
    if (dt.day == 1) 
    {
        m_unlimitedStopReason = "Protección de nuevo mes";
        return true;
    }
    
    return false;
}

//+------------------------------------------------------------------+
//| Obtener razón de parada en modo sin límites                      |
//+------------------------------------------------------------------+
string CAdvancedRiskManager::GetUnlimitedStopReason()
{
    if (!m_config.enableUnlimitedMode)
        return "";
    return m_unlimitedStopReason;
}

//+------------------------------------------------------------------+
//| Evaluar ventana de rendimiento                                   |
//+------------------------------------------------------------------+
bool CAdvancedRiskManager::EvaluatePerformanceWindow()
{
    static datetime lastAnalysis = 0;
    if (TimeCurrent() - lastAnalysis < 3600) 
        return true; 
    
    lastAnalysis = TimeCurrent();
    return true;
}

//+------------------------------------------------------------------+
//| Reset a modo normal después de modo sin límites                  |
//+------------------------------------------------------------------+
void CAdvancedRiskManager::ResetUnlimitedMode()
{
    m_config.enableUnlimitedMode = false;
    m_config.maxTradesPerDay = 4; 
    Print("🔄 Modo sin límites desactivado");
}

//+------------------------------------------------------------------+
//| Inicializar métricas de modo sin límites                         |
//+------------------------------------------------------------------+
void CAdvancedRiskManager::InitializeUnlimitedModeMetrics()
{
    m_unlimitedStartTime = TimeCurrent();
    m_unlimitedStartBalance = AccountInfoDouble(ACCOUNT_BALANCE);
    m_unlimitedMaxDrawdown = 0.0;
    m_unlimitedTotalTrades = 0;
    m_unlimitedProfitLoss = 0.0;
    m_unlimitedStopReason = "";
}

//+------------------------------------------------------------------+
//| Obtener métricas de ejecución por método                         |
//+------------------------------------------------------------------+
SExecutionMetrics CAdvancedRiskManager::GetExecutionMetrics()
{
    SExecutionMetrics metrics;
    ZeroMemory(metrics);
    
    metrics.totalRiskTaken = AccountInfoDouble(ACCOUNT_BALANCE) * (m_config.maxRiskPercent / 100.0);
    metrics.totalProfitEarned = m_metrics.dailyPL;
    metrics.averageRiskPerTrade = (m_metrics.tradesToday > 0) ? metrics.totalRiskTaken / m_metrics.tradesToday : 0;
    
    // Simplificación temporal del WinRate sin errores
    metrics.winRateWithMethod = 0.0; 
    metrics.totalTradesWithMethod = m_metrics.tradesToday;
    
    if (metrics.totalProfitEarned > 0 && metrics.totalRiskTaken > 0)
        metrics.recoveryFactor = metrics.totalProfitEarned / metrics.totalRiskTaken;
    else
        metrics.recoveryFactor = 0.0;
    
    metrics.consecutiveWins = (m_metrics.consecutiveLosses == 0) ? 1 : 0;
    metrics.consecutiveLosses = m_metrics.consecutiveLosses;
    
    if (m_metrics.tradesToday > 1 && metrics.totalRiskTaken > 0)
        metrics.sharpeRatio = (metrics.totalProfitEarned / metrics.totalRiskTaken) * MathSqrt(m_metrics.tradesToday);
    else
        metrics.sharpeRatio = 0.0;
    
    metrics.maxDrawdownPercent = m_metrics.currentDrawdown;
    
    return metrics;
}

//+------------------------------------------------------------------+
//| Obtener reporte de ejecución por método                          |
//+------------------------------------------------------------------+
string CAdvancedRiskManager::GetExecutionReport()
{
    SExecutionMetrics metrics = GetExecutionMetrics();
    
    string report = "";
    report += "📊 MÉTRICAS DE EJECUCIÓN\n";
    report += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n";
    report += "Método Actual: " + EnumToString(m_config.executionMethod) + "\n";
    report += "Trades Totales: " + IntegerToString(metrics.totalTradesWithMethod) + "\n";
    report += "Tasa Ganancia: " + DoubleToString(metrics.winRateWithMethod * 100, 2) + "%\n";
    report += "Factor Recuperación: " + DoubleToString(metrics.recoveryFactor, 2) + "\n";
    report += "Sharpe Ratio: " + DoubleToString(metrics.sharpeRatio, 3) + "\n";
    report += "Drawdown Máximo: " + DoubleToString(metrics.maxDrawdownPercent, 2) + "%\n";
    report += "Victorias Consecutivas: " + IntegerToString(metrics.consecutiveWins) + "\n";
    report += "Pérdidas Consecutivas: " + IntegerToString(m_metrics.consecutiveLosses) + "\n";
    report += "Riesgo Total: $" + DoubleToString(metrics.totalRiskTaken, 2) + "\n";
    report += "Beneficio Total: $" + DoubleToString(metrics.totalProfitEarned, 2) + "\n";
    report += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n";
    
    return report;
}

//+------------------------------------------------------------------+
//| Obtener reporte integral completo                                |
//+------------------------------------------------------------------+
string CAdvancedRiskManager::GetComprehensiveReport()
{
    string report = "";
    
    report += GetRiskReport() + "\n\n";
    
    report += "🔄 ESTADO MODO SIN LÍMITES\n";
    report += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n";
    report += GetUnlimitedModeStatus() + "\n\n";
    
    report += "⚙️ MÉTRICAS DE EJECUCIÓN\n";
    report += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n";
    report += GetExecutionReport() + "\n\n";
    
    report += "📊 CONDICIÓN ACTUAL\n";
    report += "━━━━━━━━━━━━━━━━━━━━━━━━━━\n";
    
    if (m_config.enableUnlimitedMode)
    {
        report += "Modo: SIN LÍMITES ACTIVADO ✅\n";
        report += "Activado desde: " + TimeToString(m_unlimitedStartTime) + "\n";
    }
    else
    {
        report += "Modo: CON LÍMITE DIARIO 📊\n";
        report += "Límite: " + IntegerToString(m_config.maxTradesPerDay) + " trades/día\n";
    }
    
    report += "Trades hoy: " + IntegerToString(m_metrics.tradesToday) + "\n";
    report += "Rendimiento: $" + DoubleToString(m_metrics.dailyPL, 2) + "\n";
    report += "Drawdown: " + DoubleToString(m_metrics.currentDrawdown, 2) + "%\n";
    report += "Estado: " + EnumToString(m_currentState) + "\n";
    
    return report;
}

//+------------------------------------------------------------------+
//| Logging del estado integral                                      |
//+------------------------------------------------------------------+
void CAdvancedRiskManager::LogComprehensiveStatus()
{
    Print(GetComprehensiveReport());
}

//+------------------------------------------------------------------+
//| Inicializar buffers dinámicos en memoria RAM                     |
//+------------------------------------------------------------------+
void CAdvancedRiskManager::InitializeDynamicBuffers(int bufferSize = 100)
{
    m_historySize = bufferSize;
    m_currentIndex = 0;
    m_dataCount = 0;
    
    // Inicializar arrays circulares
    ArrayResize(m_spreadHistory, m_historySize);
    ArrayResize(m_atrHistory, m_historySize);
    ArrayResize(m_cyclePhases, m_historySize);
    
    // Inicializar valores
    ArrayInitialize(m_spreadHistory, 0.0);
    ArrayInitialize(m_atrHistory, 0.0);
    ArrayInitialize(m_cyclePhases, 0);
    
    // Inicializar umbrales dinámicos con valores por defecto
    m_dynamicSpreadThreshold = 2.0;  // 2 pips por defecto
    m_dynamicATRMin = 0.0005;         // 5 pips por defecto
    m_dynamicATRMax = 0.0030;         // 30 pips por defecto
    m_dynamicAvgSpread = 2.0;        // 2 pips por defecto
    m_dynamicAvgATR = 0.0012;         // 12 pips por defecto
    
    Print("🧠 Buffers dinámicos inicializados - Tamaño: ", m_historySize);
}

//+------------------------------------------------------------------+
//| Agregar datos de mercado a los buffers                          |
//+------------------------------------------------------------------+
void CAdvancedRiskManager::AddMarketData(double spread, double atr, int cyclePhase)
{
    // Añadir datos en posición circular
    m_spreadHistory[m_currentIndex] = spread;
    m_atrHistory[m_currentIndex] = atr;
    m_cyclePhases[m_currentIndex] = cyclePhase;
    
    // Actualizar índice circular
    m_currentIndex = (m_currentIndex + 1) % m_historySize;
    
    // Contar datos válidos
    if(m_dataCount < m_historySize)
        m_dataCount++;
    
    // Opcional: Logging para debugging
    static datetime lastLog = 0;
    if(TimeCurrent() - lastLog > 300) // Log cada 5 minutos
    {
        Print("📊 Datos agregados - Spread: ", DoubleToString(spread, 1), " pips | ATR: ", DoubleToString(atr * 10000, 1), " pips");
        lastLog = TimeCurrent();
    }
}

//+------------------------------------------------------------------+
//| Recalcular umbrales dinámicos basados en historial               |
//+------------------------------------------------------------------+
void CAdvancedRiskManager::RecalculateDynamicThresholds()
{
    if(m_dataCount < 10) // Necesitamos suficientes datos
    {
        Print("⚠️ Datos insuficientes para recalcular umbrales (", m_dataCount, " registros)");
        return;
    }
    
    // Calcular media móvil de spread
    double spreadSum = 0.0;
    for(int i = 0; i < m_dataCount; i++)
    {
        spreadSum += m_spreadHistory[i];
    }
    m_dynamicAvgSpread = spreadSum / m_dataCount;
    
    // Calcular media móvil de ATR
    double atrSum = 0.0;
    for(int i = 0; i < m_dataCount; i++)
    {
        atrSum += m_atrHistory[i];
    }
    m_dynamicAvgATR = atrSum / m_dataCount;
    
    // Calcular umbrales dinámicos
    m_dynamicSpreadThreshold = m_dynamicAvgSpread * 1.5;  // 50% por encima de la media
    m_dynamicATRMin = m_dynamicAvgATR * 0.8;              // 20% por debajo de la media
    m_dynamicATRMax = m_dynamicAvgATR * 1.5;              // 50% por encima de la media
    
    // Logging del recálculo
    Print("🔄 UMBRALES DINÁMICOS RECÁLCULADOS");
    Print("📊 Spread - Media: ", DoubleToString(m_dynamicAvgSpread, 1), 
          " pips | Umbral: ", DoubleToString(m_dynamicSpreadThreshold, 1), " pips");
    Print("📈 ATR - Media: ", DoubleToString(m_dynamicAvgATR * 10000, 1), 
          " pips | Rango: ", DoubleToString(m_dynamicATRMin * 10000, 1), 
          "-", DoubleToString(m_dynamicATRMax * 10000, 1), " pips");
}

//+------------------------------------------------------------------+
//| Obtener spread actual del mercado                                |
//+------------------------------------------------------------------+
double CAdvancedRiskManager::GetCurrentSpread()
{
    double spread = (SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID)) / 
                   SymbolInfoDouble(_Symbol, SYMBOL_POINT);
    return spread;
}

//+------------------------------------------------------------------+
//| Obtener ATR actual del mercado                                  |
//+------------------------------------------------------------------+
double CAdvancedRiskManager::GetCurrentATR()
{
    double atr[1];
    int copied = CopyBuffer(iATR(_Symbol, PERIOD_CURRENT, 14), 0, 0, 1, atr);
    
    if(copied <= 0)
        return 0.0;
    
    return atr[0];
}

//+------------------------------------------------------------------+
//| Obtener umbral de spread dinámico                               |
//+------------------------------------------------------------------+
double CAdvancedRiskManager::GetDynamicSpreadThreshold()
{
    return m_dynamicSpreadThreshold;
}

//+------------------------------------------------------------------+
//| Obtener ATR mínimo dinámico                                      |
//+------------------------------------------------------------------+
double CAdvancedRiskManager::GetDynamicATRMin()
{
    return m_dynamicATRMin;
}

//+------------------------------------------------------------------+
//| Obtener ATR máximo dinámico                                      |
//+------------------------------------------------------------------+
double CAdvancedRiskManager::GetDynamicATRMax()
{
    return m_dynamicATRMax;
}
//+------------------------------------------------------------------+