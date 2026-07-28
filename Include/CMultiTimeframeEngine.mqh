//+------------------------------------------------------------------+
//|                                           CMultiTimeframeEngine.mqh |
//|                                  Copyright 2026, Miguel Ángel Vargas |
//|                                   Multi-Timeframe Analysis System |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, Miguel Ángel Vargas"
#property link      "Multi-Timeframe Analysis for EUR/USD Trading System"

//--- Estructura de datos multi-timeframe
struct STrendData
{
    ENUM_TIMEFRAMES timeframe;
    double emaFast;
    double emaSlow;
    double price;
    int trendDirection;  // 1 = alcista, -1 = bajista, 0 = neutral
    double adx;
    double atr;
    double rsi;
    double volume;
    bool isValid;
};

//--- Estructura de confirmación de tendencia
struct STrendConfirmation
{
    int bullishVotes;
    int bearishVotes;
    int neutralVotes;
    int totalTimeframes;
    double overallStrength;
    bool isConfirmed;
    string trendSummary;
};

//--- Estructura de niveles clave
struct SKeyLevels
{
    double supportLevel;
    double resistanceLevel;
    double dailyHigh;
    double dailyLow;
    double weeklyHigh;
    double weeklyLow;
    double monthlyHigh;
    double monthlyLow;
    double pivotPoint;
    double r1, r2, r3;  // Resistance levels
    double s1, s2, s3;  // Support levels
};

class CMultiTimeframeEngine
{
private:
    STrendData       m_trendData[];        // Array de datos por timeframe
    STrendConfirmation m_confirmation;      // Confirmación de tendencia
    SKeyLevels       m_keyLevels;         // Niveles clave del mercado
    string           m_symbol;            // Símbolo a analizar
    
    //--- Handles de indicadores por timeframe
    int m_emaFastHandles[];
    int m_emaSlowHandles[];
    int m_adxHandles[];
    int m_atrHandles[];
    int m_rsiHandles[];
    int m_volumeHandles[];
    
    //--- Timeframes a analizar
    ENUM_TIMEFRAMES m_timeframes[];
    int m_timeframeCount;
    
    //--- Métodos privados
    void InitializeTimeframes();
    bool InitializeIndicatorHandles();
    bool UpdateTrendData(ENUM_TIMEFRAMES tf, int index);
    bool UpdateKeyLevels();
    double GetEMAValue(ENUM_TIMEFRAMES tf, int period);
    double GetADXValue(ENUM_TIMEFRAMES tf);
    double GetATRValue(ENUM_TIMEFRAMES tf);
    double GetRSIValue(ENUM_TIMEFRAMES tf, int period);
    double GetVolumeValue(ENUM_TIMEFRAMES tf);
    int CalculateTrendDirection(double emaFast, double emaSlow, double price);
    void CalculateTrendConfirmation();
    double CalculateTrendStrength();
    string GetTimeframeName(ENUM_TIMEFRAMES tf);
    bool ResizeArrays(int size);
    
public:
    //--- Constructor/Destructor
    CMultiTimeframeEngine();
    ~CMultiTimeframeEngine();
    
    //--- Inicialización
    bool Init(string symbol = "");
    void Deinit();
    
    //--- Métodos principales
    bool UpdateAllTimeframes();
    STrendConfirmation GetTrendConfirmation() { return m_confirmation; }
STrendData GetTrendData(ENUM_TIMEFRAMES tf)
{
    for (int i = 0; i < m_timeframeCount; i++)
    {
        if (m_trendData[i].timeframe == tf)
            return m_trendData[i];
    }
    
    STrendData emptyData;
    ZeroMemory(emptyData);
    return emptyData;
}
    SKeyLevels GetKeyLevels() { return m_keyLevels; }
    
    //--- Análisis de tendencia
    bool IsBullishTrend();
    bool IsBearishTrend();
    bool IsStrongTrend();
    double GetTrendStrength();
    string GetTrendSummary();
    
    //--- Análisis de niveles
    bool NearSupportLevel(double price, double tolerance = 0.001);
    bool NearResistanceLevel(double price, double tolerance = 0.001);
    double GetNearestSupport(double price);
    double GetNearestResistance(double price);
    
    //--- Análisis de momentum
    bool IsMomentumBullish();
    bool IsMomentumBearish();
    double GetMomentumScore();
    
    //--- Divergence detection
    bool CheckRSIDivergence(int timeframe = PERIOD_H4);
    bool CheckMACDDivergence(int timeframe = PERIOD_H4);
    
    //--- Volatilidad analysis
    bool IsHighVolatility(ENUM_TIMEFRAMES tf = PERIOD_CURRENT);
    bool IsLowVolatility(ENUM_TIMEFRAMES tf = PERIOD_CURRENT);
    double GetVolatilityRatio(ENUM_TIMEFRAMES tf = PERIOD_CURRENT);
    
    //--- Market structure
    bool IsUptrendStructure();
    bool IsDowntrendStructure();
    bool isInConsolidation();
    
    //--- Report and logging
    string GetMultiTimeframeReport();
    void LogMultiTimeframeAnalysis();
    void DisplayOnChart(int corner = 0, int x = 20, int y = 20);
    void GenerateTrendSummary();
};

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CMultiTimeframeEngine::CMultiTimeframeEngine()
{
    m_symbol = _Symbol;
    m_timeframeCount = 0;
    ZeroMemory(m_confirmation);
    ZeroMemory(m_keyLevels);
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CMultiTimeframeEngine::~CMultiTimeframeEngine()
{
    Deinit();
}

//+------------------------------------------------------------------+
//| Inicialización delengine                                        |
//+------------------------------------------------------------------+
bool CMultiTimeframeEngine::Init(string symbol = "")
{
    if (symbol != "")
        m_symbol = symbol;
    
    // Paso 1: Inicializar timeframes primero
    InitializeTimeframes();
    
    // Validar que tenemos timeframes válidos
    if (m_timeframeCount <= 0)
    {
        Print("❌ Error: m_timeframeCount inválido: ", m_timeframeCount);
        return false;
    }
    
    Print("🔧 Inicializando ", m_timeframeCount, " timeframes en CMultiTimeframeEngine");
    
    // Paso 2: Redimensionar arrays ANTES de inicializar handles
    if (!ResizeArrays(m_timeframeCount))
    {
        Print("❌ Error redimensionando arrays en CMultiTimeframeEngine");
        return false;
    }
    
    // Paso 3: Inicializar handles de indicadores
    if (!InitializeIndicatorHandles())
    {
        Print("❌ Error inicializando handles de indicadores en CMultiTimeframeEngine");
        return false;
    }
    
    // Paso 4: Actualizar datos iniciales con validación
    bool updateResult = UpdateAllTimeframes();
    
    // Evaluamos el resultado (El equivalente a tu "Catch")
    if(!updateResult)
    {
        Print("⚠️ Advertencia: MTF no pudo cargar historial en el arranque. Se intentará en el primer OnTick.");
    }
    else
    {
        Print("📊 Actualización inicial de timeframes: EXITOSA");
    }
    
    return true;
}

//+------------------------------------------------------------------+
//| Redimensionamiento de arrays                                     |
//+------------------------------------------------------------------+
bool CMultiTimeframeEngine::ResizeArrays(int size)
{
    if (size <= 0)
    {
        Print("❌ Error: tamaño inválido para arrays: ", size);
        return false;
    }
    
    Print("🔧 Redimensionando arrays a tamaño: ", size);
    
    // Redimensionar todos los arrays
    ArrayResize(m_trendData, size);
    ArrayResize(m_emaFastHandles, size);
    ArrayResize(m_emaSlowHandles, size);
    ArrayResize(m_adxHandles, size);
    ArrayResize(m_atrHandles, size);
    ArrayResize(m_rsiHandles, size);
    ArrayResize(m_volumeHandles, size);
    
    // Inicializar arrays de handles a INVALID_HANDLE
    for (int i = 0; i < size; i++)
    {
        m_emaFastHandles[i] = INVALID_HANDLE;
        m_emaSlowHandles[i] = INVALID_HANDLE;
        m_adxHandles[i] = INVALID_HANDLE;
        m_atrHandles[i] = INVALID_HANDLE;
        m_rsiHandles[i] = INVALID_HANDLE;
        m_volumeHandles[i] = 0;
        
        // Inicializar array de datos
        ZeroMemory(m_trendData[i]);
        m_trendData[i].isValid = false;
    }
    
    Print("✅ Arrays redimensionados correctamente");
    return true;
}

//+------------------------------------------------------------------+
//| Inicialización de timeframes                                     |
//+------------------------------------------------------------------+
void CMultiTimeframeEngine::InitializeTimeframes()
{
    // Configurar timeframes para análisis prioritario según estrategia
    ENUM_TIMEFRAMES tfArray[] = {
        PERIOD_M15,   // Confirmación de corto plazo
        PERIOD_M30,   // Análisis principal
        PERIOD_H1,    // Confirmación de tendencia
        PERIOD_H4,    // Tendencia de mediano plazo
        PERIOD_D1     // Tendencia de largo plazo
    };
    
    int count = ArraySize(tfArray);
    ArrayResize(m_timeframes, count);
    
    for (int i = 0; i < count; i++)
    {
        m_timeframes[i] = tfArray[i];
    }
    
    m_timeframeCount = count;
}

//+------------------------------------------------------------------+
//| Inicialización de handles de indicadores                          |
//+------------------------------------------------------------------+
bool CMultiTimeframeEngine::InitializeIndicatorHandles()
{
    for (int i = 0; i < m_timeframeCount; i++)
    {
        ENUM_TIMEFRAMES tf = m_timeframes[i];
        
        // EMA Fast (21 para M30, ajustar para otros timeframes)
        int emaFastPeriod = 21;
        if (tf == PERIOD_M15) emaFastPeriod = 13;
        else if (tf == PERIOD_H1) emaFastPeriod = 21;
        else if (tf == PERIOD_H4) emaFastPeriod = 34;
        else if (tf == PERIOD_D1) emaFastPeriod = 50;
        
        // EMA Slow (55 para M30, ajustar para otros timeframes)
        int emaSlowPeriod = 55;
        if (tf == PERIOD_M15) emaSlowPeriod = 34;
        else if (tf == PERIOD_H1) emaSlowPeriod = 55;
        else if (tf == PERIOD_H4) emaSlowPeriod = 89;
        else if (tf == PERIOD_D1) emaSlowPeriod = 200;
        
        // Crear handles
        m_emaFastHandles[i] = iMA(m_symbol, tf, emaFastPeriod, 0, MODE_EMA, PRICE_CLOSE);
        m_emaSlowHandles[i] = iMA(m_symbol, tf, emaSlowPeriod, 0, MODE_EMA, PRICE_CLOSE);
        m_adxHandles[i] = iADX(m_symbol, tf, 14);
        m_atrHandles[i] = iATR(m_symbol, tf, 14);
        m_rsiHandles[i] = iRSI(m_symbol, tf, 14, PRICE_CLOSE);
        m_volumeHandles[i] = 0; // No se necesita handle para volumen
        
        // Verificar handles
        if (m_emaFastHandles[i] == INVALID_HANDLE ||
            m_emaSlowHandles[i] == INVALID_HANDLE ||
            m_adxHandles[i] == INVALID_HANDLE ||
            m_atrHandles[i] == INVALID_HANDLE ||
            m_rsiHandles[i] == INVALID_HANDLE)
        {
            Print("❌ Error creando handle para timeframe ", EnumToString(tf));
            return false;
        }
    }
    
    return true;
}

//+------------------------------------------------------------------+
//| Actualización de todos los timeframes                            |
//+------------------------------------------------------------------+
bool CMultiTimeframeEngine::UpdateAllTimeframes()
{
    // Validación CRÍTICA antes de procesar
    if (m_timeframeCount <= 0)
    {
        Print("❌ ERROR: m_timeframeCount inválido en UpdateAllTimeframes: ", m_timeframeCount);
        return false;
    }
    
    // Validar sincronización de arrays
    int dataSize = ArraySize(m_trendData);
    int handlesSize = ArraySize(m_emaFastHandles);
    int timeframesSize = ArraySize(m_timeframes);
    
    if (dataSize != m_timeframeCount || handlesSize != m_timeframeCount || timeframesSize != m_timeframeCount)
    {
        Print("❌ ERROR CRÍTICO: Desincronización de arrays en UpdateAllTimeframes:");
        Print("   m_timeframeCount: ", m_timeframeCount);
        Print("   m_trendData size: ", dataSize);
        Print("   handles size: ", handlesSize);
        Print("   m_timeframes size: ", timeframesSize);
        return false;
    }
    
    bool allValid = true;
    
    for (int i = 0; i < m_timeframeCount; i++)
    {
        // Validación adicional del índice
        if (i < 0 || i >= m_timeframeCount)
        {
            Print("❌ ERROR: Índice inválido en UpdateAllTimeframes: ", i);
            allValid = false;
            continue;
        }
        
        if (!UpdateTrendData(m_timeframes[i], i))
        {
            Print("❌ Error actualizando timeframe ", EnumToString(m_timeframes[i]), " índice: ", i);
            allValid = false;
        }
    }
    
    // Actualizar niveles clave
    UpdateKeyLevels();
    
    // Calcular confirmación de tendencia
    CalculateTrendConfirmation();
    
    return allValid;
}

//+------------------------------------------------------------------+
//| Actualización de datos de un timeframe específico                |
//+------------------------------------------------------------------+
bool CMultiTimeframeEngine::UpdateTrendData(ENUM_TIMEFRAMES tf, int index)
{
    // Validación de límites CRÍTICA para prevenir array out of range
    if (index < 0 || index >= ArraySize(m_trendData))
    {
        Print("❌ ERROR CRÍTICO: UpdateTrendData - Índice fuera de rango: ", index, 
              " (tamaño array: ", ArraySize(m_trendData), ")");
        return false;
    }
    
    if (index >= ArraySize(m_emaFastHandles) || index >= ArraySize(m_emaSlowHandles) ||
        index >= ArraySize(m_adxHandles) || index >= ArraySize(m_atrHandles) ||
        index >= ArraySize(m_rsiHandles))
    {
        Print("❌ ERROR CRÍTICO: UpdateTrendData - Índice de handles fuera de rango: ", index);
        return false;
    }
    
    STrendData data;
    data.timeframe = tf;
    data.isValid = false;
    
    // Obtener values de indicadores
    double emaFastBuffer[1], emaSlowBuffer[1];
    double adxBuffer[1], atrBuffer[1], rsiBuffer[1];
    long volumeBuffer[1];
    
    // Validar handles antes de usarlos
    if (m_emaFastHandles[index] == INVALID_HANDLE || m_emaSlowHandles[index] == INVALID_HANDLE)
    {
        Print("❌ Error: Handle EMA inválido para ", EnumToString(tf), " índice: ", index);
        return false;
    }
    
    // EMA values
    if (CopyBuffer(m_emaFastHandles[index], 0, 0, 1, emaFastBuffer) <= 0 ||
        CopyBuffer(m_emaSlowHandles[index], 0, 0, 1, emaSlowBuffer) <= 0)
    {
        Print("❌ Error obteniendo EMA para ", EnumToString(tf), " índice: ", index);
        return false;
    }
    
    // ADX value
    if (CopyBuffer(m_adxHandles[index], 0, 0, 1, adxBuffer) <= 0)
    {
        Print("❌ Error obteniendo ADX para ", EnumToString(tf));
        return false;
    }
    
    // ATR value
    if (CopyBuffer(m_atrHandles[index], 0, 0, 1, atrBuffer) <= 0)
    {
        Print("❌ Error obteniendo ATR para ", EnumToString(tf));
        return false;
    }
    
    // RSI value
    if (CopyBuffer(m_rsiHandles[index], 0, 0, 1, rsiBuffer) <= 0)
    {
        Print("❌ Error obteniendo RSI para ", EnumToString(tf));
        return false;
    }
    
    // Volume value - obtener directamente con iVolume
    data.volume = (double)iVolume(m_symbol, tf, 0);
    if (data.volume <= 0)
    {
        Print("❌ Error obteniendo Volume para ", EnumToString(tf));
        return false;
    }
    
    // Current price
    double currentPrice = iClose(m_symbol, tf, 0);
    if (currentPrice == 0)
    {
        Print("❌ Error obteniendo price para ", EnumToString(tf));
        return false;
    }
    
    // Llenar estructura de datos
    data.emaFast = emaFastBuffer[0];
    data.emaSlow = emaSlowBuffer[0];
    data.adx = adxBuffer[0];
    data.atr = atrBuffer[0];
    data.rsi = rsiBuffer[0];
    data.price = currentPrice;
    
    // Calcular dirección de tendencia
    data.trendDirection = CalculateTrendDirection(data.emaFast, data.emaSlow, data.price);
    
    // Validar datos
    if (data.emaFast > 0 && data.emaSlow > 0 && data.price > 0 &&
        data.adx > 0 && data.atr > 0 && data.rsi > 0 && data.rsi < 100)
    {
        data.isValid = true;
        // Generar resumen automático
        if (m_confirmation.bullishVotes > m_confirmation.bearishVotes)
        {
            m_confirmation.trendSummary = "TENDENCIA ALCISTA";
            if (m_confirmation.overallStrength > 0.7)
                m_confirmation.trendSummary += " FUERTE";
            else if (m_confirmation.overallStrength > 0.4)
                m_confirmation.trendSummary += " MODERADA";
            else
                m_confirmation.trendSummary += " DÉBIL";
        }
        else if (m_confirmation.bearishVotes > m_confirmation.bullishVotes)
        {
            m_confirmation.trendSummary = "TENDENCIA BAJISTA";
            if (m_confirmation.overallStrength > 0.7)
                m_confirmation.trendSummary += " FUERTE";
            else if (m_confirmation.overallStrength > 0.4)
                m_confirmation.trendSummary += " MODERADA";
            else
                m_confirmation.trendSummary += " DÉBIL";
        }
        else
        {
            m_confirmation.trendSummary = "TENDENCIA NEUTRAL/SIN DIRECCIÓN";
        }
    }
    
    m_trendData[index] = data;
    
    return data.isValid;
}

//+------------------------------------------------------------------+
//| Cálculo de dirección de tendencia                                |
//+------------------------------------------------------------------+
int CMultiTimeframeEngine::CalculateTrendDirection(double emaFast, double emaSlow, double price)
{
    double const_tolerance = 0.00005; // Tolerancia para considerarlo neutral
    
    if (emaFast > emaSlow + const_tolerance && price > emaFast)
        return 1;  // Alcista
    else if (emaFast < emaSlow - const_tolerance && price < emaFast)
        return -1; // Bajista
    else
        return 0;  // Neutral
}

//+------------------------------------------------------------------+
//| Cálculo de confirmación de tendencia                             |
//+------------------------------------------------------------------+
void CMultiTimeframeEngine::CalculateTrendConfirmation()
{
    m_confirmation.bullishVotes = 0;
    m_confirmation.bearishVotes = 0;
    m_confirmation.neutralVotes = 0;
    m_confirmation.totalTimeframes = m_timeframeCount;
    
    double totalStrength = 0;
    double weightedVotes = 0;
    
    for (int i = 0; i < m_timeframeCount; i++)
    {
        if (!m_trendData[i].isValid)
            continue;
        
        // Ponderación según importancia del timeframe
        double weight = 1.0;
        if ((int)m_trendData[i].timeframe == PERIOD_D1) weight = 3.0;
        else if ((int)m_trendData[i].timeframe == PERIOD_H4) weight = 2.0;
        else if ((int)m_trendData[i].timeframe == PERIOD_M30) weight = 1.5;
        
        // Calcular votos ponderados por dirección y fuerza
        double strength = m_trendData[i].adx / 100.0; // Normalizar ADX a 0-1
        
        if (m_trendData[i].trendDirection == 1)
        {
            m_confirmation.bullishVotes++;
            weightedVotes += weight * strength;
        }
        else if (m_trendData[i].trendDirection == -1)
        {
            m_confirmation.bearishVotes++;
            weightedVotes -= weight * strength;
        }
        else
        {
            m_confirmation.neutralVotes++;
        }
        
        totalStrength += strength * weight;
    }
    
    // Calcular fuerza general
    if (totalStrength > 0)
        m_confirmation.overallStrength = MathAbs(weightedVotes / totalStrength);
    else
        m_confirmation.overallStrength = 0;
    
    // Determinar si está confirmada
    if (m_confirmation.bullishVotes >= 3 && m_confirmation.overallStrength > 0.5)
        m_confirmation.isConfirmed = true;
    else if (m_confirmation.bearishVotes >= 3 && m_confirmation.overallStrength > 0.5)
        m_confirmation.isConfirmed = true;
    else
        m_confirmation.isConfirmed = false;
}

//+------------------------------------------------------------------+
//| Generación de resumen de tendencia                               |
//+------------------------------------------------------------------+
void CMultiTimeframeEngine::GenerateTrendSummary()
{
    if (m_confirmation.bullishVotes > m_confirmation.bearishVotes)
    {
        m_confirmation.trendSummary = "TENDENCIA ALCISTA";
        if (m_confirmation.overallStrength > 0.7)
            m_confirmation.trendSummary += " FUERTE";
        else if (m_confirmation.overallStrength > 0.4)
            m_confirmation.trendSummary += " MODERADA";
        else
            m_confirmation.trendSummary += " DÉBIL";
    }
    else if (m_confirmation.bearishVotes > m_confirmation.bullishVotes)
    {
        m_confirmation.trendSummary = "TENDENCIA BAJISTA";
        if (m_confirmation.overallStrength > 0.7)
            m_confirmation.trendSummary += " FUERTE";
        else if (m_confirmation.overallStrength > 0.4)
            m_confirmation.trendSummary += " MODERADA";
        else
            m_confirmation.trendSummary += " DÉBIL";
    }
    else
    {
        m_confirmation.trendSummary = "TENDENCIA NEUTRAL/SIN DIRECCIÓN";
    }
}

//+------------------------------------------------------------------+
//| Verificación de tendencia alcista                                |
//+------------------------------------------------------------------+
bool CMultiTimeframeEngine::IsBullishTrend()
{
    return (m_confirmation.bullishVotes > m_confirmation.bearishVotes && 
            m_confirmation.isConfirmed);
}

//+------------------------------------------------------------------+
//| Verificación de tendencia bajista                                |
//+------------------------------------------------------------------+
bool CMultiTimeframeEngine::IsBearishTrend()
{
    return (m_confirmation.bearishVotes > m_confirmation.bullishVotes && 
            m_confirmation.isConfirmed);
}

//+------------------------------------------------------------------+
//| Verificación de tendencia fuerte                                 |
//+------------------------------------------------------------------+
bool CMultiTimeframeEngine::IsStrongTrend()
{
    return (m_confirmation.overallStrength > 0.6 && m_confirmation.isConfirmed);
}

//+------------------------------------------------------------------+
//| Obtención de fuerza de tendencia                                 |
//+------------------------------------------------------------------+
double CMultiTimeframeEngine::GetTrendStrength()
{
    return m_confirmation.overallStrength;
}

//+------------------------------------------------------------------+
//| Obtención de resumen de tendencia                                |
//+------------------------------------------------------------------+
string CMultiTimeframeEngine::GetTrendSummary()
{
    return m_confirmation.trendSummary;
}

//+------------------------------------------------------------------+
//| Actualización de niveles clave                                   |
//+------------------------------------------------------------------+
bool CMultiTimeframeEngine::UpdateKeyLevels()
{
    // Daily levels
    double dailyHigh[], dailyLow[];
    if (CopyHigh(m_symbol, PERIOD_D1, 0, 1, dailyHigh) > 0 &&
        CopyLow(m_symbol, PERIOD_D1, 0, 1, dailyLow) > 0)
    {
        m_keyLevels.dailyHigh = dailyHigh[0];
        m_keyLevels.dailyLow = dailyLow[0];
    }
    
    // Weekly levels
    double weeklyHigh[], weeklyLow[];
    if (CopyHigh(m_symbol, PERIOD_W1, 0, 1, weeklyHigh) > 0 &&
        CopyLow(m_symbol, PERIOD_W1, 0, 1, weeklyLow) > 0)
    {
        m_keyLevels.weeklyHigh = weeklyHigh[0];
        m_keyLevels.weeklyLow = weeklyLow[0];
    }
    
    // Monthly levels
    double monthlyHigh[], monthlyLow[];
    if (CopyHigh(m_symbol, PERIOD_MN1, 0, 1, monthlyHigh) > 0 &&
        CopyLow(m_symbol, PERIOD_MN1, 0, 1, monthlyLow) > 0)
    {
        m_keyLevels.monthlyHigh = monthlyHigh[0];
        m_keyLevels.monthlyLow = monthlyLow[0];
    }
    
    // Pivot points (usar datos del día anterior)
    double prevHigh[], prevLow[], prevClose[];
    if (CopyHigh(m_symbol, PERIOD_D1, 1, 1, prevHigh) > 0 &&
        CopyLow(m_symbol, PERIOD_D1, 1, 1, prevLow) > 0 &&
        CopyClose(m_symbol, PERIOD_D1, 1, 1, prevClose) > 0)
    {
        double pp = (prevHigh[0] + prevLow[0] + prevClose[0]) / 3.0;
        m_keyLevels.pivotPoint = pp;
        
        double range = prevHigh[0] - prevLow[0];
        m_keyLevels.r1 = pp + (range * 0.382);
        m_keyLevels.r2 = pp + (range * 0.618);
        m_keyLevels.r3 = pp + range;
        m_keyLevels.s1 = pp - (range * 0.382);
        m_keyLevels.s2 = pp - (range * 0.618);
        m_keyLevels.s3 = pp - range;
    }
    
    return true;
}

//+------------------------------------------------------------------+
//| Verificación de proximidad a soporte                             |
//+------------------------------------------------------------------+
bool CMultiTimeframeEngine::NearSupportLevel(double price, double tolerance = 0.001)
{
    if (MathAbs(price - m_keyLevels.dailyLow) <= tolerance * price) return true;
    if (MathAbs(price - m_keyLevels.weeklyLow) <= tolerance * price) return true;
    if (MathAbs(price - m_keyLevels.monthlyLow) <= tolerance * price) return true;
    if (MathAbs(price - m_keyLevels.s1) <= tolerance * price) return true;
    if (MathAbs(price - m_keyLevels.s2) <= tolerance * price) return true;
    
    return false;
}

//+------------------------------------------------------------------+
//| Verificación de proximidad a resistencia                         |
//+------------------------------------------------------------------+
bool CMultiTimeframeEngine::NearResistanceLevel(double price, double tolerance = 0.001)
{
    if (MathAbs(price - m_keyLevels.dailyHigh) <= tolerance * price) return true;
    if (MathAbs(price - m_keyLevels.weeklyHigh) <= tolerance * price) return true;
    if (MathAbs(price - m_keyLevels.monthlyHigh) <= tolerance * price) return true;
    if (MathAbs(price - m_keyLevels.r1) <= tolerance * price) return true;
    if (MathAbs(price - m_keyLevels.r2) <= tolerance * price) return true;
    
    return false;
}

//+------------------------------------------------------------------+
//| Obtención de soporte más cercano                                 |
//+------------------------------------------------------------------+
double CMultiTimeframeEngine::GetNearestSupport(double price)
{
    double supports[] = {
        m_keyLevels.dailyLow,
        m_keyLevels.weeklyLow,
        m_keyLevels.monthlyLow,
        m_keyLevels.s1,
        m_keyLevels.s2,
        m_keyLevels.s3
    };
    
    double nearest = 0;
    double minDistance = DBL_MAX;
    
    for (int i = 0; i < ArraySize(supports); i++)
    {
        if (supports[i] > 0 && supports[i] < price)
        {
            double distance = price - supports[i];
            if (distance < minDistance)
            {
                minDistance = distance;
                nearest = supports[i];
            }
        }
    }
    
    return nearest;
}

//+------------------------------------------------------------------+
//| Obtención de resistencia más cercana                              |
//+------------------------------------------------------------------+
double CMultiTimeframeEngine::GetNearestResistance(double price)
{
    double resistances[] = {
        m_keyLevels.dailyHigh,
        m_keyLevels.weeklyHigh,
        m_keyLevels.monthlyHigh,
        m_keyLevels.r1,
        m_keyLevels.r2,
        m_keyLevels.r3
    };
    
    double nearest = 0;
    double minDistance = DBL_MAX;
    
    for (int i = 0; i < ArraySize(resistances); i++)
    {
        if (resistances[i] > 0 && resistances[i] > price)
        {
            double distance = resistances[i] - price;
            if (distance < minDistance)
            {
                minDistance = distance;
                nearest = resistances[i];
            }
        }
    }
    
    return nearest;
}

//+------------------------------------------------------------------+
//| Verificación de momentum alcista                                 |
//+------------------------------------------------------------------+
bool CMultiTimeframeEngine::IsMomentumBullish()
{
    int bullishTimeframes = 0;
    
    for (int i = 0; i < m_timeframeCount; i++)
    {
        if (!m_trendData[i].isValid)
            continue;
            
        // RSI bull zone
        bool rsiBullish = (m_trendData[i].rsi > 45 && m_trendData[i].rsi < 70);
        // Volume confirmation
        bool volumeConfirm = (m_trendData[i].volume > 0);
        // ADX strength
        bool adxStrength = (m_trendData[i].adx > 20);
        
        if (rsiBullish && volumeConfirm && adxStrength && 
            m_trendData[i].trendDirection >= 0)
        {
            bullishTimeframes++;
        }
    }
    
    return (bullishTimeframes >= m_timeframeCount / 2);
}

//+------------------------------------------------------------------+
//| Verificación de momentum bajista                                |
//+------------------------------------------------------------------+
bool CMultiTimeframeEngine::IsMomentumBearish()
{
    int bearishTimeframes = 0;
    
    for (int i = 0; i < m_timeframeCount; i++)
    {
        if (!m_trendData[i].isValid)
            continue;
            
        // RSI bear zone
        bool rsiBearish = (m_trendData[i].rsi < 55 && m_trendData[i].rsi > 30);
        // Volume confirmation
        bool volumeConfirm = (m_trendData[i].volume > 0);
        // ADX strength
        bool adxStrength = (m_trendData[i].adx > 20);
        
        if (rsiBearish && volumeConfirm && adxStrength && 
            m_trendData[i].trendDirection <= 0)
        {
            bearishTimeframes++;
        }
    }
    
    return (bearishTimeframes >= m_timeframeCount / 2);
}

//+------------------------------------------------------------------+
//| Obtención de score de momentum                                   |
//+------------------------------------------------------------------+
double CMultiTimeframeEngine::GetMomentumScore()
{
    double totalScore = 0;
    int validTimeframes = 0;
    
    for (int i = 0; i < m_timeframeCount; i++)
    {
        if (!m_trendData[i].isValid)
            continue;
            
        double score = 0;
        
        // RSI contribution
        if (m_trendData[i].rsi > 50)
            score += (m_trendData[i].rsi - 50) / 50.0; // 0 to 1
        else
            score -= (50 - m_trendData[i].rsi) / 50.0; // 0 to -1
            
        // ADX contribution
        score += (m_trendData[i].adx / 100.0) * m_trendData[i].trendDirection;
        
        // Volume contribution (normalized)
        double avgVolume = 1000; // Adjust based on typical volume
        double volumeScore = (m_trendData[i].volume / avgVolume - 1.0) * 0.1;
        if (m_trendData[i].trendDirection > 0) score += volumeScore;
        else if (m_trendData[i].trendDirection < 0) score -= volumeScore;
        
        totalScore += score;
        validTimeframes++;
    }
    
    return (validTimeframes > 0) ? (totalScore / validTimeframes) : 0;
}

//+------------------------------------------------------------------+
//| Generación de reporte multi-timeframe                           |
//+------------------------------------------------------------------+
string CMultiTimeframeEngine::GetMultiTimeframeReport()
{
    string report = "";
    report += "📊 ANÁLISIS MULTI-TIMEFRAME\n";
    report += "━━━━━━━━━━━━━━━━━━━━━━━━━━\n";
    report += "Confirmación: " + m_confirmation.trendSummary + "\n";
    report += "Fuerza: " + DoubleToString(m_confirmation.overallStrength * 100, 1) + "%\n";
    report += "Votos Alcistas: " + IntegerToString(m_confirmation.bullishVotes) + "\n";
    report += "Votos Bajistas: " + IntegerToString(m_confirmation.bearishVotes) + "\n";
    report += "Neutrales: " + IntegerToString(m_confirmation.neutralVotes) + "\n";
    report += "\n";
    
    for (int i = 0; i < m_timeframeCount; i++)
    {
        if (!m_trendData[i].isValid)
            continue;
            
        string tfName = GetTimeframeName(m_trendData[i].timeframe);
        string trend = (m_trendData[i].trendDirection == 1) ? "ALCISTA" : 
                      (m_trendData[i].trendDirection == -1) ? "BAJISTA" : "NEUTRAL";
        
        report += tfName + ": " + trend + "\n";
        report += "  EMA Fast: " + DoubleToString(m_trendData[i].emaFast, 5) + "\n";
        report += "  EMA Slow: " + DoubleToString(m_trendData[i].emaSlow, 5) + "\n";
        report += "  ADX: " + DoubleToString(m_trendData[i].adx, 1) + "\n";
        report += "  RSI: " + DoubleToString(m_trendData[i].rsi, 1) + "\n";
        report += "  ATR: " + DoubleToString(m_trendData[i].atr, 5) + "\n";
        report += "\n";
    }
    
    report += "NIVELES CLAVE:\n";
    report += "Daily High: " + DoubleToString(m_keyLevels.dailyHigh, 5) + "\n";
    report += "Daily Low: " + DoubleToString(m_keyLevels.dailyLow, 5) + "\n";
    report += "Pivot Point: " + DoubleToString(m_keyLevels.pivotPoint, 5) + "\n";
    report += "━━━━━━━━━━━━━━━━━━━━━━━━━━\n";
    
    return report;
}

//+------------------------------------------------------------------+
//| Logging del análisis                                             |
//+------------------------------------------------------------------+
void CMultiTimeframeEngine::LogMultiTimeframeAnalysis()
{
    Print(GetMultiTimeframeReport());
}

//+------------------------------------------------------------------+
//| Obtención de nombre de timeframe                                |
//+------------------------------------------------------------------+
string CMultiTimeframeEngine::GetTimeframeName(ENUM_TIMEFRAMES tf)
{
    switch(tf)
    {
        case PERIOD_M15: return "M15";
        case PERIOD_M30: return "M30";
        case PERIOD_H1:  return "H1";
        case PERIOD_H4:  return "H4";
        case PERIOD_D1:  return "D1";
        default:         return IntegerToString(tf);
    }
}

//+------------------------------------------------------------------+
//| Deinitialización                                                  |
//+------------------------------------------------------------------+
void CMultiTimeframeEngine::Deinit()
{
    // 1. Extraemos el tamaño real del arreglo en memoria, no el teórico
    int actualSize = ArraySize(m_emaFastHandles);
    
    // 2. Iteramos basándonos en lo que realmente existe
    for (int i = 0; i < actualSize; i++)
    {
        // 3. Añadimos una doble barrera de seguridad por cada indicador
        if (i < ArraySize(m_emaFastHandles) && m_emaFastHandles[i] != INVALID_HANDLE)
            IndicatorRelease(m_emaFastHandles[i]);
            
        if (i < ArraySize(m_emaSlowHandles) && m_emaSlowHandles[i] != INVALID_HANDLE)
            IndicatorRelease(m_emaSlowHandles[i]);
            
        if (i < ArraySize(m_adxHandles) && m_adxHandles[i] != INVALID_HANDLE)
            IndicatorRelease(m_adxHandles[i]);
            
        if (i < ArraySize(m_atrHandles) && m_atrHandles[i] != INVALID_HANDLE)
            IndicatorRelease(m_atrHandles[i]);
            
        if (i < ArraySize(m_rsiHandles) && m_rsiHandles[i] != INVALID_HANDLE)
            IndicatorRelease(m_rsiHandles[i]);
    }
    
    // 4. Vaciamos la memoria
    ArrayFree(m_trendData);
    ArrayFree(m_timeframes);
    ArrayFree(m_emaFastHandles);
    ArrayFree(m_emaSlowHandles);
    ArrayFree(m_adxHandles);
    ArrayFree(m_atrHandles);
    ArrayFree(m_rsiHandles);
    ArrayFree(m_volumeHandles);
    
    // 5. Reiniciamos el contador por seguridad
    m_timeframeCount = 0;
}

//+------------------------------------------------------------------+