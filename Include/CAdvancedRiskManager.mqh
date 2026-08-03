//+------------------------------------------------------------------+
//|                                             CAdvancedRiskManager.mqh |
//|                                  Copyright 2026, Miguel Ángel Vargas |
//|                                   Advanced Risk Management System |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, Miguel Ángel Vargas"
#property link      "Advanced Risk Management for EUR/USD Trading System"

#include <Trade\Trade.mqh>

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

//--- Estructura de configuración de riesgo
struct SRiskConfig
{
    double maxRiskPercent;       // Máximo % de riesgo por trade
    double maxDailyLoss;         // Máxima pérdida diaria USD
    double dailyProfitTarget;    // Objetivo ganancia diaria
    double maxDrawdownPercent;   // Máximo drawdown %
    double maxRiskPerDay;        // Máximo riesgo acumulado diario
    int maxTradesPerDay;        // Máximo trades por día
    int maxTradesPerWeek;       // Máximo trades por semana
    double minAccountBalance;   // Balance mínimo para operar
    double equityStopPercent;    // Stop de equity %
    double timeStopHours;       // Máximo horas por trade
    double newsFilterMinutes;    // Minutos antes/después de noticias
    double maxSpread;            // Spread máximo permitido en pips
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
    
    //--- Métodos privados
    void UpdateMetrics();
    void CalculateDrawdown();
    void UpdateDailyPL();
    void UpdateWeeklyPL();
    ENUM_RISK_STATE CalculateRiskState();
    bool IsNewsTime();
    double GetOptimalLotSize(double riskAmount, double stopLossPips);
    double GetVolatilityAdjustedRisk();
    
public:
    //--- Constructor/Destructor
    CAdvancedRiskManager();
    ~CAdvancedRiskManager();
    
    //--- Inicialización
    void Init(SRiskConfig &config);
    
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
    
    //--- Setters
    void SetConfig(SRiskConfig &config) { m_config = config; }
    void UpdateDailyTarget(double newTarget) { m_config.dailyProfitTarget = newTarget; }
};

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
    ZeroMemory(m_metrics);
    ZeroMemory(m_config);
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CAdvancedRiskManager::~CAdvancedRiskManager()
{
    // Limpieza si es necesario
}

//+------------------------------------------------------------------+
//| Inicialización con configuración                                   |
//+------------------------------------------------------------------+
void CAdvancedRiskManager::Init(SRiskConfig &config)
{
    m_config = config;
    m_initialBalance = AccountInfoDouble(ACCOUNT_BALANCE);
    m_peakBalance = m_initialBalance;
    
    // Inicializar tiempos
    MqlDateTime dt;
    TimeToStruct(TimeCurrent(), dt);
    
    // Inicio del día (5:30am Colombia para preparar trading 6am)
    m_startOfDay = StringToTime(IntegerToString(dt.year) + "." + 
                               IntegerToString(dt.mon, 2) + "." + 
                               IntegerToString(dt.day, 2) + " 05:30");
    
    // Inicio de la semana (lunes a las 5:30am)
    dt.day = dt.day - (dt.day_of_week == 0 ? 6 : dt.day_of_week - 1);
    m_startOfWeek = StringToTime(IntegerToString(dt.year) + "." + 
                                IntegerToString(dt.mon, 2) + "." + 
                                IntegerToString(dt.day, 2) + " 05:30");
    
    m_dailyStartBalance = AccountInfoDouble(ACCOUNT_BALANCE);
    m_weeklyStartBalance = AccountInfoDouble(ACCOUNT_BALANCE);
    
    UpdateMetrics();
}

//+------------------------------------------------------------------+
//| Actualización de métricas                                          |
//+------------------------------------------------------------------+
void CAdvancedRiskManager::UpdateMetrics()
{
    // Actualizar balance y equity
    double currentBalance = AccountInfoDouble(ACCOUNT_BALANCE);
    double currentEquity = AccountInfoDouble(ACCOUNT_EQUITY);
    
    // Actualizar pico de balance
    if (currentBalance > m_peakBalance)
        m_peakBalance = currentBalance;
    
    // Calcular drawdown
    CalculateDrawdown();
    
    // Actualizar P&L diario y semanal
    UpdateDailyPL();
    UpdateWeeklyPL();
    
    // Actualizar trades diarios/semanales (se llama después de cada trade)
    // Esto requiere historial de trades - implementar en UpdateMetricsAfterTrade
    
    // Calcular estado actual de riesgo
    m_currentState = CalculateRiskState();
    
    // Not used in this context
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
    
    // Reiniciar si es nuevo día
    if (TimeCurrent() >= m_startOfDay + 86400) // 24 horas
    {
        MqlDateTime dt;
        TimeToStruct(TimeCurrent(), dt);
        m_startOfDay = StringToTime(IntegerToString(dt.year) + "." + 
                                   IntegerToString(dt.mon, 2) + "." + 
                                   IntegerToString(dt.day, 2) + " 05:30");
        m_dailyStartBalance = currentBalance;
        
        // --- LIMPIEZA PROFUNDA DE MEMORIA ---
        m_metrics.tradesToday = 0;
        m_metrics.dailyPL = 0.0;
        m_metrics.maxLoss = 0.0;
        m_metrics.consecutiveLosses = 0;
        m_currentState = RISK_SAFE; // ¡Libera el candado de riesgo!
        
        Print("🔄 RIESGO RESETEADO: Nuevo día iniciado desde cero.");
        // ------------------------------------
    }
    
    m_metrics.dailyPL = currentBalance - m_dailyStartBalance;
}
//+------------------------------------------------------------------+
//| Actualización de P&L semanal                                     |
//+------------------------------------------------------------------+
void CAdvancedRiskManager::UpdateWeeklyPL()
{
    double currentBalance = AccountInfoDouble(ACCOUNT_BALANCE);
    
    // Reiniciar si es nueva semana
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
//| Cálculo del estado de riesgo                                      |
//+------------------------------------------------------------------+
ENUM_RISK_STATE CAdvancedRiskManager::CalculateRiskState()
{
    // Verificar condiciones críticas primero
    if (m_metrics.currentDrawdown >= m_config.maxDrawdownPercent)
        return RISK_CRITICAL;
    
    if (m_metrics.dailyPL <= -m_config.maxDailyLoss)
        return RISK_CRITICAL;
    
    if (AccountInfoDouble(ACCOUNT_EQUITY) < m_config.minAccountBalance)
        return RISK_CRITICAL;
    
    // Verificar condiciones de peligro
    if (m_metrics.currentDrawdown >= m_config.maxDrawdownPercent * 0.7)
        return RISK_DANGER;
    
    if (m_metrics.dailyPL <= -m_config.maxDailyLoss * 0.7)
        return RISK_DANGER;
    
    // Verificar condiciones de precaución
    if (m_metrics.currentDrawdown >= m_config.maxDrawdownPercent * 0.4)
        return RISK_CAUTION;
    
    if (m_metrics.consecutiveLosses >= 3)
        return RISK_CAUTION;
    
    if (m_metrics.dailyPL >= m_config.dailyProfitTarget)
        return RISK_CAUTION; // Cerrar día
    
    return RISK_SAFE;
}

//+------------------------------------------------------------------+
//| Verificación si es posible operar                                |
//+------------------------------------------------------------------+
bool CAdvancedRiskManager::CanTrade()
{
    UpdateMetrics();
    
    // Verificar estado de riesgo
    if (m_currentState == RISK_CRITICAL)
    {
        string reason = "Motivo desconocido";
        
        // Identificar exactamente por qué estamos en estado crítico
        if (m_metrics.currentDrawdown >= m_config.maxDrawdownPercent)
            reason = StringFormat("Drawdown (Actual: %.2f%% | Límite: %.2f%%)", m_metrics.currentDrawdown, m_config.maxDrawdownPercent);
        else if (m_metrics.dailyPL <= -m_config.maxDailyLoss)
            reason = StringFormat("Pérdida Diaria (Actual: -$%.2f | Límite: -$%.2f)", MathAbs(m_metrics.dailyPL), m_config.maxDailyLoss);
        else if (AccountInfoDouble(ACCOUNT_EQUITY) < m_config.minAccountBalance)
            reason = StringFormat("Balance bajo (Actual: $%.2f | Mínimo: $%.2f)", AccountInfoDouble(ACCOUNT_EQUITY), m_config.minAccountBalance);
            
        PrintFormat("❌ CRITICAL: Trading detenido -> %s", reason);
        return false;
    }
    
    // Verificar límites de trades
    if (m_metrics.tradesToday >= m_config.maxTradesPerDay)
    {
        Print("❌ LÍMITE: Máximo de trades diarios alcanzado: ", m_metrics.tradesToday);
        return false;
    }
    
    if (m_metrics.tradesThisWeek >= m_config.maxTradesPerWeek)
    {
        Print("❌ LÍMITE: Máximo de trades semanales alcanzado: ", m_metrics.tradesThisWeek);
        return false;
    }
    
    // Verificar objetivo diario de ganancia
    if (m_metrics.dailyPL >= m_config.dailyProfitTarget)
    {
        Print("✅ OBJETIVO: Meta de ganancia diaria alcanzada: $", m_metrics.dailyPL);
        return false;
    }
    
    // Verificar ventana de tiempo
    if (!IsWithinTimeWindow())
    {
        Print("❌ TIEMPO: Fuera de ventana de trading permitida");
        return false;
    }
    
    // Verificar spread
    if (!IsSpreadAcceptable())
    {
        Print("❌ SPREAD: Spread no aceptable");
        return false;
    }
    
    // Verificar volatilidad
    if (!IsVolatilityAcceptable())
    {
        Print("❌ VOLATILIDAD: Condiciones de volatilidad no adecuadas");
        return false;
    }
    
    // Verificar noticias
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
    MqlDateTime dt;
    TimeToStruct(TimeCurrent(), dt);
    
    // 6am - 10am Colombia = 11am - 3pm GMT
    // Ajustar según el broker server time
    int gmtOffset = 5; // Colombia GMT-5, asumir broker GMT+0 (ajustar según sea necesario)
    int serverHour = dt.hour;
    
    // Si el broker está en GMT+5 (común), entonces 6am Colombia = 11am server time
    int colombiaHour = (serverHour - gmtOffset + 24) % 24;
    
    /*return (colombiaHour >= 6 && colombiaHour < 10);*/
    return true;
}

//+------------------------------------------------------------------+
//| Verificación de spread aceptable con Print de Auditoría          |
//+------------------------------------------------------------------+
bool CAdvancedRiskManager::IsSpreadAcceptable()
{
    double spread = (SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID)) / 
                   SymbolInfoDouble(_Symbol, SYMBOL_POINT);
    
    double maxSpread = (SymbolInfoInteger(_Symbol, SYMBOL_SPREAD_FLOAT) > 0) ? 
                      m_config.maxSpread : 
                      (double)SymbolInfoInteger(_Symbol, SYMBOL_SPREAD);
    
    bool isAcceptable = (spread <= maxSpread);
    
    if(!isAcceptable)
    {
        PrintFormat("🔍 Spread Actual: %.1f pips | Límite Max: %.1f pips", spread, maxSpread);
    }
    
    return isAcceptable;
}

//+------------------------------------------------------------------+
//| Verificación de volatilidad aceptable con Print de Auditoría     |
//+------------------------------------------------------------------+
bool CAdvancedRiskManager::IsVolatilityAcceptable()
{
    double atr[1];
    int copied = CopyBuffer(iATR(_Symbol, PERIOD_CURRENT, 14), 0, 0, 1, atr);
    
    if (copied <= 0)
        return true; 
    
    double currentATR = atr[0];
    
    // Cambiamos el 0.0005 fijo por el 0.00005 super flexible que querías
    bool isAcceptable = (currentATR >= 0.00005 && currentATR <= 0.0030);
    
    // Si no es aceptable, imprime los datos para que sepas el por qué
    if(!isAcceptable)
    {
        PrintFormat("🔍 ATR Actual: %.6f | Límite Min: %.6f | Límite Max: %.6f", 
                    currentATR, 0.00005, 0.0030);
    }
    
    return isAcceptable;
}

//+------------------------------------------------------------------+
//| Verificación de tiempo de noticias                              |
//+------------------------------------------------------------------+
bool CAdvancedRiskManager::IsNewsTime()
{
    // Implementación básica - en producción se conectaría a calendario económico
    // Por ahora, omitir eventos principales días/horas problemáticas
    
    MqlDateTime dt;
    TimeToStruct(TimeCurrent(), dt);
    
    // Evitar viernes después del NFP (primer viernes del mes)
    if (dt.day_of_week == 5 && dt.day <= 7 && dt.hour >= 13 && dt.hour <= 14)
        return true;
    
    // Evitar reuniones FOMC (executar análisis de calendario económico)
    // Esta es una implementación básica
    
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
    
    // Calcular riesgo en pips
    double pipValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
    double point = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
    
    if(pipValue <= 0 || point <= 0)
    {
        PrintFormat("❌ LOTE 0: Datos de broker inválidos - PipValue: %.5f | Point: %.5f", pipValue, point);
        return 0.0;
    }

    double stopLossDistance = MathAbs(entryPrice - stopLoss);
    double stopLossPips = stopLossDistance / point;

    // Ajustar riesgo según estado actual
    double riskMultiplier = 1.0;
    switch (m_currentState)
    {
        case RISK_CAUTION: riskMultiplier = 0.5; break;
        case RISK_DANGER:  riskMultiplier = 0.25; break;
        case RISK_CRITICAL: return 0.0;
    }
    
    // Ajustar por volatilidad
    double volatilityAdjustedRisk = GetVolatilityAdjustedRisk();
    double riskAmount = AccountInfoDouble(ACCOUNT_BALANCE) * 
                       (m_config.maxRiskPercent / 100.0) * 
                       riskMultiplier * 
                       volatilityAdjustedRisk;
    
    // Calcular tamaño de posición teórico
    double positionSize = riskAmount / (stopLossPips * pipValue);
    
    // Ajustar a límites del broker
    double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
    double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
    double stepLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
    
    // Redondear a los decimales correctos que pide el broker
    positionSize = MathFloor(positionSize / stepLot) * stepLot;
    
    if(positionSize < minLot)
    {
        PrintFormat("❌ LOTE 0: Lote calculado (%.3f) es menor que el mínimo del broker (%.2f). SL muy lejano (%.1f pips) o Balance muy bajo.", positionSize, minLot, stopLossPips);
        return 0.0;
    }
    
    positionSize = MathMin(positionSize, maxLot);
    
    // Verificar márgenes
    if (!HasEnoughMargin(positionSize))
    {
        positionSize *= 0.8; // Reducir 20% e intentar de nuevo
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
    double avgATR = 0.0012; // ATR promedio para EUR/USD
    
    // Reducir riesgo en alta volatilidad, aumentar en baja volatilidad
    if (currentATR > avgATR * 1.5)
        return 0.7; // Reducir 30%
    else if (currentATR < avgATR * 0.7)
        return 1.2; // Aumentar 20%
    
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
    
    return (freeMargin >= marginRequired * 1.5); // Mantener 50% de margen libre
}

//+------------------------------------------------------------------+
//| Cálculo de Stop Loss dinámico                                    |
//+------------------------------------------------------------------+
double CAdvancedRiskManager::CalculateStopLoss(double entryPrice, int orderType)
{
    double atr[1];
    if (CopyBuffer(iATR(_Symbol, PERIOD_CURRENT, 14), 0, 0, 1, atr) <= 0)
        return 0.0;
    
    double currentATR = atr[0];
    double stopDistance = currentATR * 1.5; // 1.5x ATR como stop base
    
    // Ajustar según volatilidad
    if (currentATR > 0.0020) // Alta volatilidad
        stopDistance = currentATR * 2.0;
    else if (currentATR < 0.0008) // Baja volatilidad
        stopDistance = currentATR * 1.2;
    
    if (orderType == ORDER_TYPE_BUY)
        return entryPrice - stopDistance;
    else
        return entryPrice + stopDistance;
}

//+------------------------------------------------------------------+
//| Cálculo de Take Profit dinámico                                  |
//+------------------------------------------------------------------+
double CAdvancedRiskManager::CalculateTakeProfit(double entryPrice, double stopLoss, int orderType)
{
    double risk = MathAbs(entryPrice - stopLoss);
    
    // Ratios riesgo/recompensa según condiciones
    double rrRatio = 1.5; // Base 1:1.5
    
    // Mejorar ratio en tendencias fuertes
    double adx[1];
    if (CopyBuffer(iADX(_Symbol, PERIOD_CURRENT, 14), 0, 0, 1, adx) > 0)
    {
        if (adx[0] > 35) // Tendencia muy fuerte
            rrRatio = 2.5;
        else if (adx[0] > 30) // Tendencia fuerte
            rrRatio = 2.0;
    }
    
    double profit = risk * rrRatio;
    
    if (orderType == ORDER_TYPE_BUY)
        return entryPrice + profit;
    else
        return entryPrice - profit;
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
        
    // --- TRADUCCIÓN SEGURA DE ORDEN ---
    ENUM_ORDER_TYPE mt5Type;
    if (orderType == 0 || orderType == ORDER_TYPE_BUY) 
        mt5Type = ORDER_TYPE_BUY;
    else if (orderType == 1 || orderType == -1 || orderType == ORDER_TYPE_SELL) 
        mt5Type = ORDER_TYPE_SELL;
    else 
        mt5Type = ORDER_TYPE_BUY; // Fallback de seguridad
    // -----------------------------------
    
    MqlTradeRequest request = {};
    MqlTradeResult result = {};
    
    request.action = TRADE_ACTION_DEAL;
    request.symbol = _Symbol;
    request.volume = volume;
    request.type = mt5Type; // <-- Usamos la variable traducida
    request.price = price;
    request.sl = sl;
    request.tp = tp;
    request.deviation = 3;
    request.magic = 12345; // Magic number único
    request.comment = comment;
    request.type_filling = ORDER_FILLING_IOC;
    
    bool success = m_trade.OrderSend(request, result);
    
    if (success)
    {
        Print("✅ Posición abierta: ", EnumToString((ENUM_ORDER_TYPE)orderType), 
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
//| Validación de trade                                               |
//+------------------------------------------------------------------+
bool CAdvancedRiskManager::ValidateTrade(double price, double stopLoss)
{
    // Verificar que el stop loss no esté demasiado lejos
    double currentPrice = (price > 0) ? price : SymbolInfoDouble(_Symbol, SYMBOL_BID);
    double stopDistance = MathAbs(currentPrice - stopLoss);
    double atr[1];
    
    if (CopyBuffer(iATR(_Symbol, PERIOD_CURRENT, 14), 0, 0, 1, atr) > 0)
    {
        if (stopDistance > atr[0] * 3.0) // Máximo 3x ATR
        {
            Print("❌ Stop loss demasiado lejos: ", stopDistance, " > ", atr[0] * 3.0);
            return false;
        }
        
        if (stopDistance < atr[0] * 0.5) // Mínimo 0.5x ATR
        {
            Print("❌ Stop loss demasiado cerca: ", stopDistance, " < ", atr[0] * 0.5);
            return false;
        }
    }
    
    return true;
}

//+------------------------------------------------------------------+
//| Actualización después de trade                                     |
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
    
    // Actualizar win rate (requiere historial completo)
    // Esto debería implementarse con un historial persistente
    UpdateMetrics();
}

//+------------------------------------------------------------------+
//| Reporte de estado de riesgo                                       |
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
//| Modificar Stop Loss                                             |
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
    // Implementación aquí para trailing stops, time stops, etc.
    // Ya está implementado en el expert principal
}

//+------------------------------------------------------------------+
//| Set Trailing Stop                                               |
//+------------------------------------------------------------------+
bool CAdvancedRiskManager::SetTrailingStop()
{
    // Implementación básica
    return true;
}

//+------------------------------------------------------------------+