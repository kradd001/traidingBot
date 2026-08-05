//+------------------------------------------------------------------+
//|                                           CDynamicAnalysisEngine.mqh |
//|                                  Copyright 2026, Miguel Ángel Vargas |
//|                             Dynamic Analysis Engine for EUR/USD System |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, Miguel Ángel Vargas"
#property link      "Dynamic Analysis Engine - Cycles & Breakouts"

//--- Estructura de datos por ciclo
struct SCycleData
{
    datetime startTime;                     // Inicio del ciclo
    datetime endTime;                       // Fin del ciclo
    double priceSamples[];                  // Muestras de precios del ciclo
    double maxPrice;                        // Máximo del ciclo
    double minPrice;                        // Mínimo del ciclo
    double medianPrice;                     // Mediana del ciclo
    double percentile80;                    // Límite 80%
    double percentile20;                    // Límite 20%
    double percentile70;                    // Límite 70%
    double percentile30;                    // Límite 30%
    double cycleRange;                      // Rango total (max - min)
    double volatilityScore;                 // Score de volatilidad
    int sampleCount;                        // Contador de muestras válidas
    bool isValid;                           // Ciclo tiene datos suficientes
    int cycleIndex;                         // Índice del ciclo (0, 1, 2)
};

//--- Estructura de configuración del análisis dinámico
struct SDynamicConfig
{
    int priceSampleInterval;                // Muestrear cada N velas
    int breakoutConfirmationBars;           // Velas de confirmación
    double breakoutThresholdPercent;         // Umbral de rompimiento (%)
    int minCycleHours;                      // Mínimo horas para análisis funcional
    int extremeValuesToDiscard;             // Máximos/mínimos extremos a descartar
    bool enableDynamicBands;                // Activar bandas dinámicas
    string logDirectory;                    // Directorio de logs
    bool enableDetailedLogging;             // Activar logging detallado
};

//--- Tipos de bandas dinámicas
enum ENUM_BAND_TYPE
{
    BANDS_NORMAL,                           // 80-20 (mercado normal)
    BANDS_TIGHT                             // 70-30 (alta volatilidad)
};

class CDynamicAnalysisEngine
{
private:
    // 3 ciclos del día actual
    SCycleData m_todayCycles[3];
    // 3 ciclos del día anterior  
    SCycleData m_yesterdayCycles[3];
    // Ciclo actual en ejecución
    int m_currentCycleIndex;
    datetime m_lastSampleTime;
    datetime m_lastUpdateTime;
    
    // Configuración del análisis
    SDynamicConfig m_config;
    
    // Variables de estado
    bool m_initialized;
    ENUM_BAND_TYPE m_currentBandType;
    int m_consecutiveBreakouts;
    double m_breakoutHistory[];
    
    // Métodos privados - Gestión de Ciclos
    int GetCurrentCycleIndex();
    bool ShouldUpdateCycle();
    void InitializeCycle(int cycleIndex);
    void CleanupYesterdayCycles();
    
    // Métodos privados - Muestreo y Cálculos
    bool ShouldTakeSample();
    void AddPriceSample(double price);
    void CalculateCycleStatistics(SCycleData &cycle);
    double CalculateMedian(double &array[]);
    double CalculatePercentile(double &array[], double percentile);
    double CalculateFilteredPercentile(double &array[], double percentile);
    double CalculateVolatilityScore(SCycleData &cycle);
    
    // Métodos privados - Detección de Rompimientos
    bool DetectBreakout(double currentPrice, SCycleData &cycle);
    double CalculateBreakoutStrength(double currentPrice, SCycleData &cycle);
    bool ConfirmBreakout(int signalType);
    ENUM_BAND_TYPE DetermineBandType(SCycleData &cycle);
    
    // Métodos privados - Logging Detallado
    void LogCalculationDetails(string phase, double value, double comparison, string context);
    void LogCycleAnalysis(int cycleIndex);
    void LogPercentiles(int cycleIndex);
    void LogBreakoutAnalysis();
    void LogPriceSample(double price, int cycleIndex);
    void LogSampleIntervalCheck(bool shouldSample, double timeSinceLastSample);
    void LogFinalDecision(int signalType);
    void LogToFile(string filename, string data);
    
    // Métodos privados - Utilidades
    SCycleData GetPreviousDayCycle(int cycleIndex);
    double CalculatePositionInBands();
    void ResetWeeklyData();
    bool IsValidTradingTime();
    
public:
    //--- Constructor/Destructor
    CDynamicAnalysisEngine();
    ~CDynamicAnalysisEngine();
    
    //--- Inicialización
    bool Init(SDynamicConfig &config);
    void Deinit();
    
    //--- Métodos principales
    void Update();
    int GetDynamicSignal();                  // 1=BUY, -1=SELL, 0=NEUTRAL
    
    //--- Acceso a datos
    SCycleData GetCurrentCycle();
    SCycleData GetTodayCycle(int index);
    SCycleData GetYesterdayCycle(int index);
    SDynamicConfig GetConfig() { return m_config; }
    
    //--- Información y reportes
    string GetDynamicReport();
    string GetCycleReport(int cycleIndex);
    ENUM_BAND_TYPE GetCurrentBandType() { return m_currentBandType; }
    double GetBreakoutHistoryAverage();
    
    //--- Estado del sistema
    bool IsInitialized() { return m_initialized; }
    bool HasMinimumData();
    string GetSystemStatus();
    
    //--- Sincronización de ciclos
    bool IsNewSamplingCycle();
};

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CDynamicAnalysisEngine::CDynamicAnalysisEngine()
{
    m_initialized = false;
    m_currentCycleIndex = 0;
    m_lastSampleTime = 0;
    m_lastUpdateTime = 0;
    m_currentBandType = BANDS_NORMAL;
    m_consecutiveBreakouts = 0;
    
    // Inicializar arrays
    ArrayResize(m_breakoutHistory, 0);
    
    // Usar ZeroMemory en lugar de ArrayInitialize para arrays de estructuras
    for(int i = 0; i < 3; i++)
    {
        ZeroMemory(m_todayCycles[i]);
        ZeroMemory(m_yesterdayCycles[i]);
    }
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CDynamicAnalysisEngine::~CDynamicAnalysisEngine()
{
    Deinit();
}

//+------------------------------------------------------------------+
//| Inicialización                                                    |
//+------------------------------------------------------------------+
bool CDynamicAnalysisEngine::Init(SDynamicConfig &config)
{
    m_config = config;
    
    // Validar configuración
    if (m_config.priceSampleInterval < 1 || m_config.priceSampleInterval > 10)
        m_config.priceSampleInterval = 2;
        
    if (m_config.breakoutConfirmationBars < 0 || m_config.breakoutConfirmationBars > 5)
        m_config.breakoutConfirmationBars = 2;
        
    if (m_config.breakoutThresholdPercent <= 0 || m_config.breakoutThresholdPercent > 20)
        m_config.breakoutThresholdPercent = 5.0;
        
    if (m_config.minCycleHours < 1 || m_config.minCycleHours > 8)
        m_config.minCycleHours = 2;
        
    if (m_config.extremeValuesToDiscard < 0 || m_config.extremeValuesToDiscard > 10)
        m_config.extremeValuesToDiscard = 3;
    
    // Inicializar ciclos del día actual
    datetime currentTime = TimeCurrent();
    MqlDateTime dt;
    TimeToStruct(currentTime, dt);
    
    for (int i = 0; i < 3; i++)
    {
        InitializeCycle(i);
    }
    
    // Determinar ciclo actual
    m_currentCycleIndex = GetCurrentCycleIndex();
    
    // Crear directorio de logs si no existe
    if (m_config.enableDetailedLogging && m_config.logDirectory != "")
    {
        FolderCreate(m_config.logDirectory);
    }
    
    m_initialized = true;
    
    if (m_config.enableDetailedLogging)
    {
        LogToFile("SystemInit.csv", TimeToString(TimeCurrent(), TIME_SECONDS) + "|DynamicAnalysisEngine|INIT|Config:Carga_Exitosa");
    }
    
    return true;
}

//+------------------------------------------------------------------+
//| Deinitialización                                                  |
//+------------------------------------------------------------------+
void CDynamicAnalysisEngine::Deinit()
{
    if (!m_initialized)
        return;
    
    // Limpiar arrays
    for (int i = 0; i < 3; i++)
    {
        ArrayFree(m_todayCycles[i].priceSamples);
        ArrayFree(m_yesterdayCycles[i].priceSamples);
    }
    
    ArrayFree(m_breakoutHistory);
    
    if (m_config.enableDetailedLogging)
    {
        LogToFile("SystemDeinit.csv", TimeToString(TimeCurrent(), TIME_SECONDS) + "|DynamicAnalysisEngine|DEINIT|Sistema_Detenido");
    }
    
    m_initialized = false;
}

//+------------------------------------------------------------------+
//| Actualización principal                                           |
//+------------------------------------------------------------------+
void CDynamicAnalysisEngine::Update()
{
    if (!m_initialized)
        return;
    
    // 1. Verificar cambio de ciclo
    if (ShouldUpdateCycle())
    {
        // Mover ciclos actuales a ayer y reiniciar
        CleanupYesterdayCycles();
        for (int i = 0; i < 3; i++)
        {
            InitializeCycle(i);
        }
    }
    
    // 2. Verificar si es momento de tomar muestra
    if (ShouldTakeSample())
    {
        double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);
        AddPriceSample(currentPrice);
        CalculateCycleStatistics(m_todayCycles[m_currentCycleIndex]);
        
        // Logging de muestras
        if (m_config.enableDetailedLogging)
        {
            LogPriceSample(currentPrice, m_currentCycleIndex);
        }
    }
    
    // 3. Logging de análisis del ciclo
    if (m_config.enableDetailedLogging && m_lastUpdateTime < TimeCurrent() - 300) // Cada 5 minutos
    {
        LogCycleAnalysis(m_currentCycleIndex);
        LogPercentiles(m_currentCycleIndex);
        LogBreakoutAnalysis();
        m_lastUpdateTime = TimeCurrent();
    }
}

//+------------------------------------------------------------------+
//| Obtener ciclo actual                                             |
//+------------------------------------------------------------------+
int CDynamicAnalysisEngine::GetCurrentCycleIndex()
{
    MqlDateTime dt;
    TimeToStruct(TimeCurrent(), dt);
    int currentHour = dt.hour;
    
    // Ciclo 1: 00:00 - 08:00
    if (currentHour >= 0 && currentHour < 8) return 0;
    // Ciclo 2: 08:00 - 16:00  
    if (currentHour >= 8 && currentHour < 16) return 1;
    // Ciclo 3: 16:00 - 24:00
    return 2;
}

//+------------------------------------------------------------------+
//| Verificar si se debe actualizar ciclo                            |
//+------------------------------------------------------------------+
bool CDynamicAnalysisEngine::ShouldUpdateCycle()
{
    int newCycleIndex = GetCurrentCycleIndex();
    
    // Si cambio el índice del ciclo, necesitamos actualizar
    if (newCycleIndex != m_currentCycleIndex)
    {
        // Verificar si es realmente un nuevo día (medianoche)
        MqlDateTime dt;
        TimeToStruct(TimeCurrent(), dt);
        
        if (dt.hour == 0 && dt.min < 5) // Ventana de 5 minutos después de medianoche
        {
            return true;
        }
        
        m_currentCycleIndex = newCycleIndex;
    }
    
    return false;
}

//+------------------------------------------------------------------+
//| Inicializar un ciclo específico                                   |
//+------------------------------------------------------------------+
void CDynamicAnalysisEngine::InitializeCycle(int cycleIndex)
{
    datetime currentTime = TimeCurrent();
    MqlDateTime dt;
    TimeToStruct(currentTime, dt);
    
    // Ajustar al inicio del ciclo correspondiente
    switch(cycleIndex)
    {
        case 0: // Ciclo 1: 00:00 - 08:00
            dt.hour = 0;
            dt.min = 0;
            dt.sec = 0;
            break;
        case 1: // Ciclo 2: 08:00 - 16:00
            dt.hour = 8;
            dt.min = 0;
            dt.sec = 0;
            break;
        case 2: // Ciclo 3: 16:00 - 24:00
            dt.hour = 16;
            dt.min = 0;
            dt.sec = 0;
            break;
    }
    
    m_todayCycles[cycleIndex].startTime = StructToTime(dt);
    m_todayCycles[cycleIndex].endTime = m_todayCycles[cycleIndex].startTime + 8 * 3600;
    m_todayCycles[cycleIndex].cycleIndex = cycleIndex;
    
    // Inicializar arrays y valores
    ArrayResize(m_todayCycles[cycleIndex].priceSamples, 0);
    m_todayCycles[cycleIndex].sampleCount = 0;
    m_todayCycles[cycleIndex].isValid = false;
    
    m_todayCycles[cycleIndex].maxPrice = 0;
    m_todayCycles[cycleIndex].minPrice = DBL_MAX;
    m_todayCycles[cycleIndex].medianPrice = 0;
    m_todayCycles[cycleIndex].cycleRange = 0;
    m_todayCycles[cycleIndex].volatilityScore = 0;
}

//+------------------------------------------------------------------+
//| Verificar si se debe tomar muestra                               |
//+------------------------------------------------------------------+
bool CDynamicAnalysisEngine::ShouldTakeSample()
{
    if (m_lastSampleTime == 0)
    {
        m_lastSampleTime = TimeCurrent();
        return true;
    }
    
    // Calcular tiempo transcurrido en segundos (Casting explícito a double)
    double timeSinceLastSample = (double)(TimeCurrent() - m_lastSampleTime);
    int periodSeconds = PeriodSeconds(); // Período actual en segundos (M5 = 300 segundos)
    double sampleInterval = periodSeconds * m_config.priceSampleInterval;
    
    bool shouldSample = (timeSinceLastSample >= sampleInterval);
    
    if (m_config.enableDetailedLogging)
    {
        LogSampleIntervalCheck(shouldSample, timeSinceLastSample);
    }
    
    if (shouldSample)
    {
        m_lastSampleTime = TimeCurrent();
    }
    
    return shouldSample;
}

//+------------------------------------------------------------------+
//| Agregar muestra de precio                                        |
//+------------------------------------------------------------------+
void CDynamicAnalysisEngine::AddPriceSample(double price)
{
    int size = ArraySize(m_todayCycles[m_currentCycleIndex].priceSamples);
    ArrayResize(m_todayCycles[m_currentCycleIndex].priceSamples, size + 1);
    m_todayCycles[m_currentCycleIndex].priceSamples[size] = price;
    m_todayCycles[m_currentCycleIndex].sampleCount++;
    
    // Actualizar máximo y mínimo
    if (price > m_todayCycles[m_currentCycleIndex].maxPrice)
        m_todayCycles[m_currentCycleIndex].maxPrice = price;
        
    if (price < m_todayCycles[m_currentCycleIndex].minPrice)
        m_todayCycles[m_currentCycleIndex].minPrice = price;
}

//+------------------------------------------------------------------+
//| Calcular estadísticas del ciclo                                   |
//+------------------------------------------------------------------+
void CDynamicAnalysisEngine::CalculateCycleStatistics(SCycleData &cycle)
{
    if (cycle.sampleCount < m_config.minCycleHours * 12) // 12 muestras por hora en M5
    {
        cycle.isValid = false;
        return;
    }
    
    // Calcular rango
    cycle.cycleRange = cycle.maxPrice - cycle.minPrice;
    
    // Calcular mediana
    cycle.medianPrice = CalculateMedian(cycle.priceSamples);
    
    // Calcular percentiles filtrados
    cycle.percentile80 = CalculateFilteredPercentile(cycle.priceSamples, 80);
    cycle.percentile20 = CalculateFilteredPercentile(cycle.priceSamples, 20);
    cycle.percentile70 = CalculateFilteredPercentile(cycle.priceSamples, 70);
    cycle.percentile30 = CalculateFilteredPercentile(cycle.priceSamples, 30);
    
    // Calcular score de volatilidad
    cycle.volatilityScore = CalculateVolatilityScore(cycle);
    
    // Determinar tipo de bandas
    m_currentBandType = DetermineBandType(cycle);
    
    cycle.isValid = true;
}

//+------------------------------------------------------------------+
//| Calcular mediana                                                  |
//+------------------------------------------------------------------+
double CDynamicAnalysisEngine::CalculateMedian(double &array[])
{
    int size = ArraySize(array);
    if (size == 0) return 0;
    
    // Crear copia para no modificar original
    double temp[];
    ArrayCopy(temp, array);
    ArraySort(temp);
    
    if (size % 2 == 0)
        return (temp[size/2 - 1] + temp[size/2]) / 2.0;
    else
        return temp[size/2];
}

//+------------------------------------------------------------------+
//| Calcular percentil                                                |
//+------------------------------------------------------------------+
double CDynamicAnalysisEngine::CalculatePercentile(double &array[], double percentile)
{
    int size = ArraySize(array);
    if (size == 0) return 0;
    
    // Crear copia y ordenar
    double temp[];
    ArrayCopy(temp, array);
    ArraySort(temp);
    
    int index = (int)(size * percentile / 100.0);
    return (index < size) ? temp[index] : temp[size - 1];
}

//+------------------------------------------------------------------+
//| Calcular percentil filtrado (sin extremos)                        |
//+------------------------------------------------------------------+
double CDynamicAnalysisEngine::CalculateFilteredPercentile(double &array[], double percentile)
{
    int size = ArraySize(array);
    if (size <= m_config.extremeValuesToDiscard * 2)
        return CalculatePercentile(array, percentile); // Fallback si hay pocos datos
    
    // Crear array temporal y ordenar
    double temp[];
    ArrayCopy(temp, array);
    ArraySort(temp);
    
    // Calcular tamaño después de descartar extremos
    int filteredSize = size - (m_config.extremeValuesToDiscard * 2);
    if (filteredSize <= 0)
        return CalculatePercentile(array, percentile);
    
    // Crear array final sin extremos
    double finalArray[];
    ArrayResize(finalArray, filteredSize);
    
    // Copiar solo la parte central del array
    for (int i = 0; i < filteredSize; i++)
    {
        finalArray[i] = temp[i + m_config.extremeValuesToDiscard];
    }
    
    return CalculatePercentile(finalArray, percentile);
}

//+------------------------------------------------------------------+
//| Calcular score de volatilidad                                    |
//+------------------------------------------------------------------+
double CDynamicAnalysisEngine::CalculateVolatilityScore(SCycleData &cycle)
{
    if (cycle.medianPrice == 0) return 0;
    
    double normalizedRange = cycle.cycleRange / cycle.medianPrice;
    
    // Normalizar a 0-1 donde:
    // 0 = muy baja volatilidad (< 0.5%)
    // 0.5 = volatilidad normal (1%)
    // 1 = muy alta volatilidad (> 2%)
    
    if (normalizedRange < 0.005) return 0.0;
    if (normalizedRange > 0.02) return 1.0;
    
    return (normalizedRange - 0.005) / 0.015;
}

//+------------------------------------------------------------------+
//| Determinar tipo de bandas                                        |
//+------------------------------------------------------------------+
ENUM_BAND_TYPE CDynamicAnalysisEngine::DetermineBandType(SCycleData &cycle)
{
    if (cycle.volatilityScore > 0.7) // Alta volatilidad
        return BANDS_TIGHT;
    else
        return BANDS_NORMAL;
}

//+------------------------------------------------------------------+
//| Obtener señal dinámica                                           |
//+------------------------------------------------------------------+
int CDynamicAnalysisEngine::GetDynamicSignal()
{
    SCycleData currentCycle = m_todayCycles[m_currentCycleIndex];
    
    // Verificar que tenemos datos suficientes
    if (!currentCycle.isValid || currentCycle.sampleCount < 10)
    {
        if (m_config.enableDetailedLogging)
        {
            LogCalculationDetails("DATOS_INSUFICIENTES", currentCycle.sampleCount, 10, "Mueuestas_requeridas_10");
        }
        return 0;
    }
    
    double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);
    
    // Detectar rompimiento alcista
    if (currentPrice > currentCycle.percentile80)
    {
        double breakoutStrength = CalculateBreakoutStrength(currentPrice, currentCycle);
        
        if (breakoutStrength >= m_config.breakoutThresholdPercent / 100.0)
        {
            // Confirmar con ciclo del día anterior si existe
            SCycleData previousCycle = GetPreviousDayCycle(m_currentCycleIndex);
            bool confirmation = false;
            
            if (previousCycle.isValid)
            {
                confirmation = (currentPrice > previousCycle.medianPrice);
                LogCalculationDetails("CONFIRMACION_DÍA_ANTERIOR", currentPrice, previousCycle.medianPrice, 
                                     confirmation ? "Confirmado" : "No_confirmado");
            }
            else
            {
                confirmation = true; // Confirmación automática si no hay referencia
            }
            
            if (confirmation && ConfirmBreakout(1))
            {
                if (m_config.enableDetailedLogging)
                {
                    LogCalculationDetails("ROMPIMIENTO_ALCISTA", currentPrice, currentCycle.percentile80, 
                                         "Breakout_Strength:" + DoubleToString(breakoutStrength * 100, 2) + "%");
                }
                return 1; // BUY confirmado
            }
        }
    }
    
    // Detectar rompimiento bajista
    if (currentPrice < currentCycle.percentile20)
    {
        double breakoutStrength = CalculateBreakoutStrength(currentPrice, currentCycle);
        
        if (breakoutStrength >= m_config.breakoutThresholdPercent / 100.0)
        {
            // Confirmar con ciclo del día anterior si existe
            SCycleData previousCycle = GetPreviousDayCycle(m_currentCycleIndex);
            bool confirmation = false;
            
            if (previousCycle.isValid)
            {
                confirmation = (currentPrice < previousCycle.medianPrice);
                LogCalculationDetails("CONFIRMACION_DÍA_ANTERIOR", currentPrice, previousCycle.medianPrice, 
                                     confirmation ? "Confirmado" : "No_confirmado");
            }
            else
            {
                confirmation = true; // Confirmación automática si no hay referencia
            }
            
            if (confirmation && ConfirmBreakout(-1))
            {
                if (m_config.enableDetailedLogging)
                {
                    LogCalculationDetails("ROMPIMIENTO_BAJISTA", currentPrice, currentCycle.percentile20, 
                                         "Breakout_Strength:" + DoubleToString(breakoutStrength * 100, 2) + "%");
                }
                return -1; // SELL confirmado
            }
        }
    }
    
    return 0; // NEUTRAL
}

//+------------------------------------------------------------------+
//| Calcular fuerza de rompimiento                                   |
//+------------------------------------------------------------------+
double CDynamicAnalysisEngine::CalculateBreakoutStrength(double currentPrice, SCycleData &cycle)
{
    if (cycle.cycleRange == 0) return 0;
    
    if (currentPrice > cycle.percentile80)
    {
        return (currentPrice - cycle.percentile80) / cycle.cycleRange;
    }
    else if (currentPrice < cycle.percentile20)
    {
        return (cycle.percentile20 - currentPrice) / cycle.cycleRange;
    }
    
    return 0;
}

//+------------------------------------------------------------------+
//| Confirmar rompimiento                                            |
//+------------------------------------------------------------------+
bool CDynamicAnalysisEngine::ConfirmBreakout(int signalType)
{
    // Por ahora, Always true hasta que implementemos confirmación de múltiples velas
    // Se puede extender con lógica de confirmación de m_config.breakoutConfirmationBars
    return true;
}

//+------------------------------------------------------------------+
//| Obtener ciclo del día anterior                                   |
//+------------------------------------------------------------------+
SCycleData CDynamicAnalysisEngine::GetPreviousDayCycle(int cycleIndex)
{
    // Si el ciclo anterior existe y es válido
    if (cycleIndex >= 0 && cycleIndex < 3 && m_yesterdayCycles[cycleIndex].isValid)
    {
        return m_yesterdayCycles[cycleIndex];
    }
    
    // Retornar ciclo vacío si no existe
    SCycleData emptyCycle;
    ZeroMemory(emptyCycle);
    emptyCycle.isValid = false;
    return emptyCycle;
}

//+------------------------------------------------------------------+
//| Limpiar ciclos del día anterior                                   |
//+------------------------------------------------------------------+
void CDynamicAnalysisEngine::CleanupYesterdayCycles()
{
    // Mover ciclos de hoy a ayer
    for (int i = 0; i < 3; i++)
    {
        // Liberar memoria del ciclo anterior de ayer
        ArrayFree(m_yesterdayCycles[i].priceSamples);
        
        // Copiar ciclo actual a ayer
        m_yesterdayCycles[i] = m_todayCycles[i];
        
        // Reiniciar ciclo actual
        InitializeCycle(i);
    }
}

//+------------------------------------------------------------------+
//| Obtener ciclo actual                                             |
//+------------------------------------------------------------------+
SCycleData CDynamicAnalysisEngine::GetCurrentCycle()
{
    return m_todayCycles[m_currentCycleIndex];
}

//+------------------------------------------------------------------+
//| Obtener ciclo específico del día actual                           |
//+------------------------------------------------------------------+
SCycleData CDynamicAnalysisEngine::GetTodayCycle(int index)
{
    if (index >= 0 && index < 3)
        return m_todayCycles[index];
    
    SCycleData emptyCycle;
    ZeroMemory(emptyCycle);
    emptyCycle.isValid = false;
    return emptyCycle;
}

//+------------------------------------------------------------------+
//| Obtener ciclo específico del día anterior                         |
//+------------------------------------------------------------------+
SCycleData CDynamicAnalysisEngine::GetYesterdayCycle(int index)
{
    return GetPreviousDayCycle(index);
}

//+------------------------------------------------------------------+
//| Calcular posición en bandas                                        |
//+------------------------------------------------------------------+
double CDynamicAnalysisEngine::CalculatePositionInBands()
{
    SCycleData currentCycle = m_todayCycles[m_currentCycleIndex];
    if (!currentCycle.isValid) return 50.0;
    
    double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);
    double range = currentCycle.cycleRange;
    
    if (range == 0) return 50.0;
    
    return ((currentPrice - currentCycle.minPrice) / range) * 100.0;
}

//+------------------------------------------------------------------+
//| Verificar si hay datos mínimos                                   |
//+------------------------------------------------------------------+
bool CDynamicAnalysisEngine::HasMinimumData()
{
    SCycleData currentCycle = m_todayCycles[m_currentCycleIndex];
    return (currentCycle.isValid && currentCycle.sampleCount >= 10);
}

//+------------------------------------------------------------------+
//| Generar reporte dinámico                                         |
//+------------------------------------------------------------------+
string CDynamicAnalysisEngine::GetDynamicReport()
{
    SCycleData currentCycle = m_todayCycles[m_currentCycleIndex];
    
    string report = "";
    report += "🔄 ANÁLISIS DINÁMICO POR CICLOS\n";
    report += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n";
    report += "Ciclo Actual: " + IntegerToString(m_currentCycleIndex + 1) + "/3\n";
    report += "Muestreo: Cada " + IntegerToString(m_config.priceSampleInterval) + " velas\n";
    report += "Bandas: " + (m_currentBandType == BANDS_NORMAL ? "80-20" : "70-30") + "\n";
    report += "\n";
    
    if (currentCycle.isValid)
    {
        report += "📊 CICLO ACTUAL\n";
        report += "Muestras: " + IntegerToString(currentCycle.sampleCount) + "\n";
        report += "Rango: " + DoubleToString(currentCycle.cycleRange, 5) + "\n";
        report += "Mediana: " + DoubleToString(currentCycle.medianPrice, 5) + "\n";
        report += "Volatilidad: " + DoubleToString(currentCycle.volatilityScore * 100, 1) + "%\n";
        report += "\n";
        
        report += "📈 LÍMITES ACTUALES\n";
        report += "Percentil 80: " + DoubleToString(currentCycle.percentile80, 5) + "\n";
        report += "Percentil 70: " + DoubleToString(currentCycle.percentile70, 5) + "\n";
        report += "Precio Actual: " + DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_BID), 5) + "\n";
        report += "Percentil 30: " + DoubleToString(currentCycle.percentile30, 5) + "\n";
        report += "Percentil 20: " + DoubleToString(currentCycle.percentile20, 5) + "\n";
        report += "\n";
        
        double position = CalculatePositionInBands();
        report += "🎯 POSICIÓN EN BANDAS: " + DoubleToString(position, 1) + "%\n";
        
        SCycleData previousCycle = GetPreviousDayCycle(m_currentCycleIndex);
        if (previousCycle.isValid)
        {
            report += "Mediana Día Anterior: " + DoubleToString(previousCycle.medianPrice, 5) + "\n";
            double medianTrend = currentCycle.medianPrice - previousCycle.medianPrice;
            report += "Tendencia Medianas: " + DoubleToString(medianTrend, 5) + "\n";
        }
    }
    else
    {
        report += "⚠️ Ciclo actual sin datos suficientes\n";
    }
    
    report += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n";
    
    return report;
}

//+------------------------------------------------------------------+
//| Generar reporte de ciclo específico                              |
//+------------------------------------------------------------------+
string CDynamicAnalysisEngine::GetCycleReport(int cycleIndex)
{
    if (cycleIndex < 0 || cycleIndex >= 3)
        return "Ciclo inválido";
    
    SCycleData cycle = m_todayCycles[cycleIndex];
    
    string report = "CICLO " + IntegerToString(cycleIndex + 1) + ": ";
    
    if (!cycle.isValid)
    {
        report += "No válido (" + IntegerToString(cycle.sampleCount) + " muestras)";
        return report;
    }
    
    report += "Valido | ";
    report += "Rango: " + DoubleToString(cycle.cycleRange, 5) + " | ";
    report += "Med: " + DoubleToString(cycle.medianPrice, 5) + " | ";
    report += "Vol: " + DoubleToString(cycle.volatilityScore * 100, 1) + "%";
    
    return report;
}

//+------------------------------------------------------------------+
//| Obtener estado del sistema                                       |
//+------------------------------------------------------------------+
string CDynamicAnalysisEngine::GetSystemStatus()
{
    SCycleData currentCycle = m_todayCycles[m_currentCycleIndex];
    
    string status = "🔄 DYNAMIC ENGINE: ";
    
    if (!m_initialized)
        status += "❌ NO INICIALIZADO";
    else if (!currentCycle.isValid)
        status += "⚠️ ESPERANDO DATOS";
    else
        status += "✅ ACTIVO";
    
    status += " | Ciclo: " + IntegerToString(m_currentCycleIndex + 1) + "/3";
    status += " | Muestras: " + IntegerToString(currentCycle.sampleCount);
    
    return status;
}

//+------------------------------------------------------------------+
//| Métodos de Logging Detallado                                     |
//+------------------------------------------------------------------+
void CDynamicAnalysisEngine::LogCalculationDetails(string phase, double value, double comparison, string context)
{
    if (!m_config.enableDetailedLogging) return;
    
    string logEntry = StringFormat("%s|%s|Valor:%.5f|Comparación:%.5f|Diferencia:%.5f|%s",
                                  TimeToString(TimeCurrent(), TIME_SECONDS),
                                  phase,
                                  value,
                                  comparison,
                                  value - comparison,
                                  context);
    
    LogToFile("DynamicCalculations.csv", logEntry);
}

void CDynamicAnalysisEngine::LogCycleAnalysis(int cycleIndex)
{
    if (!m_config.enableDetailedLogging) return;
    
    SCycleData cycle = m_todayCycles[cycleIndex];
    
    string cycleInfo = StringFormat(
        "CICLO_%d|Horas:%.1f|Muestras:%d|Max:%.5f|Min:%.5f|Mediana:%.5f|Rango:%.5f|Volatilidad:%.4f",
        cycleIndex,
        (cycle.endTime - cycle.startTime) / 3600.0,
        cycle.sampleCount,
        cycle.maxPrice,
        cycle.minPrice,
        cycle.medianPrice,
        cycle.cycleRange,
        cycle.volatilityScore
    );
    
    LogToFile("CycleAnalysis.csv", cycleInfo);
}

void CDynamicAnalysisEngine::LogPercentiles(int cycleIndex)
{
    if (!m_config.enableDetailedLogging) return;
    
    SCycleData cycle = m_todayCycles[cycleIndex];
    
    string percentilesInfo = StringFormat(
        "PERCENTILES_Ciclo%d|80%%:%.5f|70%%:%.5f|50%%(Mediana):%.5f|30%%:%.5f|20%%:%.5f|PrecioActual:%.5f",
        cycleIndex,
        cycle.percentile80,
        cycle.percentile70,
        cycle.medianPrice,
        cycle.percentile30,
        cycle.percentile20,
        SymbolInfoDouble(_Symbol, SYMBOL_BID)
    );
    
    LogToFile("Percentiles.csv", percentilesInfo);
}

void CDynamicAnalysisEngine::LogBreakoutAnalysis()
{
    if (!m_config.enableDetailedLogging) return;
    
    double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);
    SCycleData currentCycle = m_todayCycles[m_currentCycleIndex];
    SCycleData previousCycle = GetPreviousDayCycle(m_currentCycleIndex);
    
    // Análisis de rompimiento
    double breakoutUp = currentPrice - currentCycle.percentile80;
    double breakoutUpPercent = (currentCycle.cycleRange > 0) ? (breakoutUp / currentCycle.cycleRange) * 100.0 : 0;
    
    double breakoutDown = currentCycle.percentile20 - currentPrice;
    double breakoutDownPercent = (currentCycle.cycleRange > 0) ? (breakoutDown / currentCycle.cycleRange) * 100.0 : 0;
    
    string breakoutInfo = StringFormat(
        "ROMPIMIENTO_Analysis|Precio:%.5f|Up_Break:%.5f(%.2f%%)|Down_Break:%.5f(%.2f%%)|Umbral:%.2f%%",
        currentPrice,
        breakoutUp, breakoutUpPercent,
        breakoutDown, breakoutDownPercent,
        m_config.breakoutThresholdPercent
    );
    
    LogToFile("BreakoutAnalysis.csv", breakoutInfo);
    
    // Comparación con día anterior
    if (previousCycle.isValid)
    {
        string comparisonInfo = StringFormat(
            "COMPARACION_DíaAnterior|Precio_Actual:%.5f|Mediana_Anterior:%.5f|Diferencia:%.5f|Tendencia_Medianas:%.5f",
            currentPrice,
            previousCycle.medianPrice,
            currentPrice - previousCycle.medianPrice,
            currentCycle.medianPrice - previousCycle.medianPrice
        );
        
        LogToFile("DayComparison.csv", comparisonInfo);
    }
}

void CDynamicAnalysisEngine::LogPriceSample(double price, int cycleIndex)
{
    if (!m_config.enableDetailedLogging) return;
    
    string sampleInfo = StringFormat(
        "MUESTRA|Ciclo:%d|Precio:%.5f|Hora:%s|Velas_Ciclo:%d",
        cycleIndex,
        price,
        TimeToString(TimeCurrent(), TIME_SECONDS),
        m_todayCycles[cycleIndex].sampleCount
    );
    
    LogToFile("PriceSamples.csv", sampleInfo);
}

void CDynamicAnalysisEngine::LogSampleIntervalCheck(bool shouldSample, double timeSinceLastSample)
{
    if (!m_config.enableDetailedLogging) return;
    
    string intervalInfo = StringFormat(
        "INTERVALO_Check|TomarMuestra:%s|TiempoÚltima:%.1fmin|Intervalo:%d_velas",
        shouldSample ? "SI" : "NO",
        timeSinceLastSample / 60.0,
        m_config.priceSampleInterval
    );
    
    LogToFile("Sampling.csv", intervalInfo);
}

//+------------------------------------------------------------------+
//| Logging de decisión final                                        |
//+------------------------------------------------------------------+
void CDynamicAnalysisEngine::LogFinalDecision(int signalType)
{
    if (!m_config.enableDetailedLogging) return;
    
    SCycleData currentCycle = m_todayCycles[m_currentCycleIndex];
    double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);
    string decisionInfo;
    
    // CORRECCIÓN: Cambiado g_yesterdayCycles a m_yesterdayCycles
    if (m_yesterdayCycles[m_currentCycleIndex].isValid)
    {
        switch(signalType)
        {
            case 1:
                decisionInfo = StringFormat(
                    "DECISIÓN_FINAL:BUY|Justificación:Rompe_80%%_%.2f|Confirma_DíaAnterior:%s|Breakout_Strength:%.3f",
                    ((currentPrice - currentCycle.percentile80) / currentCycle.cycleRange) * 100.0,
                    m_yesterdayCycles[m_currentCycleIndex].isValid ? "SI" : "NO",
                    CalculateBreakoutStrength(currentPrice, currentCycle)
                );
                break;
                
            case -1:
                decisionInfo = StringFormat(
                    "DECISIÓN_FINAL:SELL|Justificación:Rompe_20%%_%.2f|Confirma_DíaAnterior:%s|Breakout_Strength:%.3f",
                    ((currentCycle.percentile20 - currentPrice) / currentCycle.cycleRange) * 100.0,
                    m_yesterdayCycles[m_currentCycleIndex].isValid ? "SI" : "NO",
                    CalculateBreakoutStrength(currentPrice, currentCycle)
                );
                break;
                
            default:
                decisionInfo = StringFormat(
                    "DECISIÓN_FINAL:NEUTRAL|Posición_En_Bandas:%.1f%%|Sin_Rompimiento_Significativo",
                    CalculatePositionInBands()
                );
                break;
        }
    }
    else
    {
        switch(signalType)
        {
            case 1:
                decisionInfo = StringFormat(
                    "DECISIÓN_FINAL:BUY|Justificación:Rompe_80%%_%.2f|Confirma_DíaAnterior:NO|Breakout_Strength:%.3f",
                    ((currentPrice - currentCycle.percentile80) / currentCycle.cycleRange) * 100.0,
                    CalculateBreakoutStrength(currentPrice, currentCycle)
                );
                break;
                
            case -1:
                decisionInfo = StringFormat(
                    "DECISIÓN_FINAL:SELL|Justificación:Rompe_20%%_%.2f|Confirma_DíaAnterior:NO|Breakout_Strength:%.3f",
                    ((currentCycle.percentile20 - currentPrice) / currentCycle.cycleRange) * 100.0,
                    CalculateBreakoutStrength(currentPrice, currentCycle)
                );
                break;
                
            default:
                decisionInfo = StringFormat(
                    "DECISIÓN_FINAL:NEUTRAL|Posición_En_Bandas:%.1f%%|Sin_Rompimiento_Significativo",
                    CalculatePositionInBands()
                );
                break;
        }
    }
    
    LogToFile("Decisions.csv", decisionInfo);
}

void CDynamicAnalysisEngine::LogToFile(string filename, string data)
{
    if (!m_config.enableDetailedLogging) return;
    
    string fullPath = m_config.logDirectory + filename;
    
    int fileHandle = FileOpen(fullPath, FILE_READ|FILE_WRITE|FILE_TXT|FILE_CSV);
    if (fileHandle != INVALID_HANDLE)
    {
        FileSeek(fileHandle, 0, SEEK_END);
        FileWriteString(fileHandle, data + "\n");
        FileClose(fileHandle);
    }
}

double CDynamicAnalysisEngine::GetBreakoutHistoryAverage()
{
    int size = ArraySize(m_breakoutHistory);
    if (size == 0) return 0;
    
    double sum = 0;
    for (int i = 0; i < size; i++)
    {
        sum += m_breakoutHistory[i];
    }
    
    return sum / size;
}

bool CDynamicAnalysisEngine::IsValidTradingTime()
{
    // Validar que estemos en horario de trading válido
    // Puede expandirse según necesidades específicas
    return true;
}

void CDynamicAnalysisEngine::ResetWeeklyData()
{
    // Resetear datos semanales si es necesario
    // Implementación futura para mantenimiento semanal
}

//+------------------------------------------------------------------+
//| Verificar si hay un nuevo ciclo de muestreo completado           |
//+------------------------------------------------------------------+
bool CDynamicAnalysisEngine::IsNewSamplingCycle()
{
    if(!m_initialized)
        return false;
    
    // Variable estática para rastrear el estado del ciclo anterior
    static bool lastCycleComplete = false;
    
    // Obtener el ciclo actual
    SCycleData currentCycle = m_todayCycles[m_currentCycleIndex];
    
    // Determinar si el ciclo actual está completo
    bool currentCycleComplete = false;
    
    // Un ciclo se considera completo cuando:
    // 1. Tiene suficientes muestras (mínimo 2 horas de datos en M5 = 24 muestras)
    // 2. Ha terminado de tomar muestras para este período
    if(currentCycle.isValid && currentCycle.sampleCount >= m_config.minCycleHours * 12)
    {
        // Verificar si hemos llegado al final del intervalo de muestreo actual
        datetime currentTime = TimeCurrent();
        int periodSeconds = PeriodSeconds(); // Período actual en segundos (M5 = 300)
        double sampleInterval = periodSeconds * m_config.priceSampleInterval;
        
        // Calcular cuánto tiempo ha pasado desde la última muestra
        double timeSinceLastSample = (double)(currentTime - m_lastSampleTime);
        
        // Si ha pasado suficiente tiempo para una nueva muestra, el ciclo anterior está completo
        if(timeSinceLastSample >= sampleInterval)
        {
            currentCycleComplete = true;
        }
    }
    
    // Si el ciclo anterior no estaba completo pero el actual sí, tenemos un nuevo ciclo completo
    bool newCycleCompleted = (!lastCycleComplete && currentCycleComplete);
    
    // Actualizar el estado para la próxima llamada
    lastCycleComplete = currentCycleComplete;
    
    // Resetear la bandera cuando realmente se procesa el nuevo ciclo
    if(newCycleCompleted)
    {
        // Log para debugging
        if(m_config.enableDetailedLogging)
        {
            string logMsg = StringFormat("NUEVO_CICLO_COMPLETADO|Ciclo:%d|Muestras:%d|Timestamp:%s",
                                        m_currentCycleIndex,
                                        currentCycle.sampleCount,
                                        TimeToString(TimeCurrent(), TIME_SECONDS));
            LogToFile("CycleCompletion.csv", logMsg);
        }
        
        // Resetear la bandera después de detectar el nuevo ciclo
        lastCycleComplete = false;
    }
    
    return newCycleCompleted;
}
//+------------------------------------------------------------------+
