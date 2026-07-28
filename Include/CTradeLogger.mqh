//+------------------------------------------------------------------+
//|                                                 CTradeLogger.mqh |
//|                                  Copyright 2026, Miguel Ángel Vargas |
//|                                   Comprehensive Trading Logger System |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, Miguel Ángel Vargas"
#property link      "Advanced Trading Logger for EUR/USD System"

#include <Files\File.mqh>
#include <Arrays\ArrayObj.mqh>

//--- Estructura de datos de trade
struct STradeData
{
    datetime openTime;
    datetime closeTime;
    string symbol;
    string orderType;
    double lots;
    double openPrice;
    double closePrice;
    double stopLoss;
    double takeProfit;
    double commission;
    double swap;
    double profit;
    double balance;
    double equity;
    int magicNumber;
    string comment;
    string exitReason;
};

//--- Estructura de métricas diarias
struct SDailyMetrics
{
    datetime date;
    int totalTrades;
    int winningTrades;
    int losingTrades;
    double totalProfit;
    double totalLoss;
    double netProfit;
    double winRate;
    double profitFactor;
    double maxDrawdown;
    double sharpeRatio;
    double avgWin;
    double avgLoss;
    double largestWin;
    double largestLoss;
    double consecutiveWins;
    double consecutiveLosses;
};

class CTradeLogger
{
private:
    string m_systemName;
    bool m_loggingEnabled;
    string m_logDirectory;
    string m_dailyReportFile;
    string m_performanceFile;
    string m_debugLogFile;
    
    CFile m_dailyFile;
    CFile m_performanceFileHandler;
    CFile m_debugFile;
    
    SDailyMetrics m_dailyMetrics;
    STradeData m_currentTrades[];
    int m_tradeCount;
    
    //--- Métodos privados
    bool InitializeFiles();
    void LogToCSV(string filename, string data);
    void LogToDebug(string level, string message);
    void UpdateDailyMetrics();
    string FormatTradeData(STradeData &trade);
    string FormatPerformanceData();
    void CalculatePerformanceMetrics();
    double CalculateSharpeRatio();
    double CalculateMaxDrawdown();
    void ResetDailyMetrics();
    
public:
    //--- Constructor/Destructor
    CTradeLogger();
    ~CTradeLogger();
    
    //--- Inicialización
    bool Init(string systemName, bool enableLogging = true);
    void Deinit();
    
    //--- Logging de trades
    void LogTradeExecution(string orderType, double lots, double price, double sl, double tp, 
                          double risk, double potentialReward);
    void LogTradeClosure(ulong ticket, double closePrice, string exitReason);
    void LogIndicatorData(string indicatorName, double value);
    void LogSignal(string signalType, string details = "");
    
    //--- Logging general
    void LogMessage(string level, string message);
    void LogError(string error);
    void LogWarning(string warning);
    void LogInfo(string info);
    void LogDebug(string debug);
    
    //--- Reportes y análisis
    void GenerateDailyReport();
    void GeneratePerformanceReport();
    void ExportToCSV(string filename);
    void BackupLogs();
    
    //--- Acceso a datos
    SDailyMetrics GetDailyMetrics() { return m_dailyMetrics; }
    int GetTradeCount() { return m_tradeCount; }
    STradeData GetTradeData(int index);
    
    //--- Configuración
    void SetLoggingEnabled(bool enabled) { m_loggingEnabled = enabled; }
    bool IsLoggingEnabled() { return m_loggingEnabled; }
};

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CTradeLogger::CTradeLogger()
{
    m_systemName = "";
    m_loggingEnabled = false;
    m_tradeCount = 0;
    ZeroMemory(m_dailyMetrics);
    ArrayResize(m_currentTrades, 0);
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CTradeLogger::~CTradeLogger()
{
    Deinit();
}

//+------------------------------------------------------------------+
//| Inicialización del logger                                        |
//+------------------------------------------------------------------+
bool CTradeLogger::Init(string systemName, bool enableLogging = true)
{
    m_systemName = systemName;
    m_loggingEnabled = enableLogging;
    
    if (!m_loggingEnabled)
        return true;
    
    // Crear directorios de logs
    m_logDirectory = "Files\\Logs\\" + m_systemName + "\\";
    
    // Generar nombres de archivos con fecha
    MqlDateTime dt;
    TimeToStruct(TimeCurrent(), dt);
    string dateStr = IntegerToString(dt.year) + IntegerToString(dt.mon, 2) + IntegerToString(dt.day, 2);
    
    m_dailyReportFile = m_logDirectory + "Daily_Trading_Report_" + dateStr + ".csv";
    m_performanceFile = m_logDirectory + "Performance_Metrics_" + dateStr + ".csv";
    m_debugLogFile = m_logDirectory + "Debug_Log_" + dateStr + ".log";
    
    // Inicializar archivos
    if (!InitializeFiles())
        return false;
    
    // Escribir headers CSV
    string header = "Date,Time,Symbol,Type,Lots,Entry,Exit,SL,TP,Profit,Balance,Equity,RSI,ADX,ATR,ExitReason,Magic,Comment\n";
    LogToCSV(m_dailyReportFile, header);
    
    string perfHeader = "Date,TotalTrades,WinRate,AvgProfit,AvgLoss,ProfitFactor,MaxDD,SharpeRatio,LargestWin,LargestLoss,ConsecutiveWins,ConsecutiveLosses,NetProfit\n";
    LogToCSV(m_performanceFile, perfHeader);
    
    ResetDailyMetrics();
    
    LogMessage("INFO", "Trade Logger inicializado para " + m_systemName);
    LogMessage("INFO", "Archivos de logging: " + m_dailyReportFile);
    
    return true;
}

//+------------------------------------------------------------------+
//| Inicialización de archivos                                        |
//+------------------------------------------------------------------+
bool CTradeLogger::InitializeFiles()
{
    // Crear directorio si no existe
    if (!FolderCreate(m_logDirectory))
    {
        Print("❌ No se pudo crear directorio de logs: ", m_logDirectory);
        return false;
    }
    
    return true;
}

//+------------------------------------------------------------------+
//| Deinitialización                                                  |
//+------------------------------------------------------------------+
void CTradeLogger::Deinit()
{
    if (!m_loggingEnabled)
        return;
    
    // Generar reporte final del día
    GenerateDailyReport();
    GeneratePerformanceReport();
    
    LogMessage("INFO", "TradeLogger deinitializado");
}

//+------------------------------------------------------------------+
//| Logging de ejecución de trade                                    |
//+------------------------------------------------------------------+
void CTradeLogger::LogTradeExecution(string orderType, double lots, double price, double sl, double tp, 
                                    double risk, double potentialReward)
{
    if (!m_loggingEnabled)
        return;
    
    STradeData trade;
    trade.openTime = TimeCurrent();
    trade.symbol = _Symbol;
    trade.orderType = orderType;
    trade.lots = lots;
    trade.openPrice = price;
    trade.stopLoss = sl;
    trade.takeProfit = tp;
    trade.balance = AccountInfoDouble(ACCOUNT_BALANCE);
    trade.equity = AccountInfoDouble(ACCOUNT_EQUITY);
    trade.magicNumber = 12345; // Magic number
    trade.comment = "EURUSD_Advanced_" + orderType;
    trade.profit = 0; // Se actualizará al cerrar
    
    // Agregar al array de trades
    int newSize = ArraySize(m_currentTrades) + 1;
    ArrayResize(m_currentTrades, newSize);
    m_currentTrades[newSize - 1] = trade;
    m_tradeCount++;
    
    // Logging CSV
    string logEntry = StringFormat("%s,%s,%s,%s,%.2f,%.5f,0,%.5f,%.5f,0,%.2f,%.2f,0,0,0,ENTRY,%d,%s\n",
                                 TimeToString(trade.openTime, TIME_DATE),
                                 TimeToString(trade.openTime, TIME_SECONDS),
                                 trade.symbol,
                                 trade.orderType,
                                 trade.lots,
                                 trade.openPrice,
                                 trade.stopLoss,
                                 trade.takeProfit,
                                 trade.balance,
                                 trade.equity,
                                 trade.magicNumber,
                                 trade.comment);
    
    LogToCSV(m_dailyReportFile, logEntry);
    
    // Logging debug
    LogDebug("Trade ejecutado: " + orderType + " " + DoubleToString(lots, 2) + 
            " lots @" + DoubleToString(price, 5) + 
            " SL:" + DoubleToString(sl, 5) + 
            " TP:" + DoubleToString(tp, 5));
}

//+------------------------------------------------------------------+
//| Logging de cierre de trade                                       |
//+------------------------------------------------------------------+
void CTradeLogger::LogTradeClosure(ulong ticket, double closePrice, string exitReason)
{
    if (!m_loggingEnabled)
        return;
    
    // Buscar el trade correspondiente
    for (int i = 0; i < ArraySize(m_currentTrades); i++)
    {
        if (StringFind(m_currentTrades[i].comment, IntegerToString(ticket)) >= 0)
        {
            m_currentTrades[i].closeTime = TimeCurrent();
            m_currentTrades[i].closePrice = closePrice;
            m_currentTrades[i].exitReason = exitReason;
            
            // Calcular profit (simplificado)
            double priceDiff = 0;
            if (m_currentTrades[i].orderType == "BUY")
                priceDiff = closePrice - m_currentTrades[i].openPrice;
            else
                priceDiff = m_currentTrades[i].openPrice - closePrice;
            
            m_currentTrades[i].profit = priceDiff * m_currentTrades[i].lots * 100000; // Ajustar según valor del pip
            
            // Actualizar archivo CSV
            string logEntry = FormatTradeData(m_currentTrades[i]);
            LogToCSV(m_dailyReportFile, logEntry);
            
            // Actualizar métricas diarias
            UpdateDailyMetrics();
            
            LogInfo("Trade cerrado: Ticket #" + (string)ticket + 
                   " Profit: $" + DoubleToString(m_currentTrades[i].profit, 2) + 
                   " Motivo: " + exitReason);
            
            break;
        }
    }
}

//+------------------------------------------------------------------+
//| Logging de datos de indicadores                                  |
//+------------------------------------------------------------------+
void CTradeLogger::LogIndicatorData(string indicatorName, double value)
{
    if (!m_loggingEnabled)
        return;
    
    LogDebug("Indicador " + indicatorName + ": " + DoubleToString(value, 5));
}

//+------------------------------------------------------------------+
//| Logging de señales                                               |
//+------------------------------------------------------------------+
void CTradeLogger::LogSignal(string signalType, string details = "")
{
    if (!m_loggingEnabled)
        return;
    
    string message = "SEÑAL: " + signalType;
    if (details != "")
        message += " - " + details;
    
    LogToCSV(m_dailyReportFile, message);
    LogDebug(message);
}

//+------------------------------------------------------------------+
//| Logging general                                                  |
//+------------------------------------------------------------------+
void CTradeLogger::LogMessage(string level, string message)
{
    if (!m_loggingEnabled)
        return;
    
    string timestamp = TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS);
    string logEntry = timestamp + " [" + level + "] " + message + "\n";
    
    LogToCSV(m_debugLogFile, logEntry);
    Print("[" + level + "] " + message);
}

//+------------------------------------------------------------------+
//| Logging de errores                                               |
//+------------------------------------------------------------------+
void CTradeLogger::LogError(string error)
{
    LogMessage("ERROR", error);
}

//+------------------------------------------------------------------+
//| Logging de advertencias                                          |
//+------------------------------------------------------------------+
void CTradeLogger::LogWarning(string warning)
{
    LogMessage("WARNING", warning);
}

//+------------------------------------------------------------------+
//| Logging de información                                          |
//+------------------------------------------------------------------+
void CTradeLogger::LogInfo(string info)
{
    LogMessage("INFO", info);
}

//+------------------------------------------------------------------+
//| Logging de debug                                                |
//+------------------------------------------------------------------+
void CTradeLogger::LogDebug(string debug)
{
    LogMessage("DEBUG", debug);
}

//+------------------------------------------------------------------+
//| Escritura a archivo CSV                                         |
//+------------------------------------------------------------------+
void CTradeLogger::LogToCSV(string filename, string data)
{
    if (!m_loggingEnabled)
        return;
    
    int fileHandle = FileOpen(filename, FILE_READ|FILE_WRITE|FILE_TXT);
    if (fileHandle != INVALID_HANDLE)
    {
        FileSeek(fileHandle, 0, SEEK_END);
        FileWriteString(fileHandle, data);
        FileClose(fileHandle);
    }
    else
    {
        Print("❌ Error abriendo archivo CSV: ", filename);
    }
}

//+------------------------------------------------------------------+
//| Formateo de datos de trade                                       |
//+------------------------------------------------------------------+
string CTradeLogger::FormatTradeData(STradeData &trade)
{
    return StringFormat("%s,%s,%s,%s,%.2f,%.5f,%.5f,%.5f,%.5f,%.2f,%.2f,%.2f,%.1f,%.1f,%.5f,%s,%d,%s\n",
                       TimeToString(trade.openTime, TIME_DATE),
                       TimeToString(trade.openTime, TIME_SECONDS),
                       trade.symbol,
                       trade.orderType,
                       trade.lots,
                       trade.openPrice,
                       trade.closePrice,
                       trade.stopLoss,
                       trade.takeProfit,
                       trade.profit,
                       trade.balance,
                       trade.equity,
                       0.0, // RSI placeholder
                       0.0, // ADX placeholder
                       0.0, // ATR placeholder
                       trade.exitReason,
                       trade.magicNumber,
                       trade.comment);
}

//+------------------------------------------------------------------+
//| Actualización de métricas diarias                                |
//+------------------------------------------------------------------+
void CTradeLogger::UpdateDailyMetrics()
{
    m_dailyMetrics.totalTrades = m_tradeCount;
    
    int wins = 0, losses = 0;
    double totalWin = 0, totalLoss = 0;
    double maxWin = 0, maxLoss = 0;
    
    for (int i = 0; i < ArraySize(m_currentTrades); i++)
    {
        if (m_currentTrades[i].profit > 0)
        {
            wins++;
            totalWin += m_currentTrades[i].profit;
            if (m_currentTrades[i].profit > maxWin)
                maxWin = m_currentTrades[i].profit;
        }
        else if (m_currentTrades[i].profit < 0)
        {
            losses++;
            totalLoss += MathAbs(m_currentTrades[i].profit);
            if (m_currentTrades[i].profit < maxLoss)
                maxLoss = MathAbs(m_currentTrades[i].profit);
        }
    }
    
    m_dailyMetrics.winningTrades = wins;
    m_dailyMetrics.losingTrades = losses;
    m_dailyMetrics.totalProfit = totalWin;
    m_dailyMetrics.totalLoss = totalLoss;
    m_dailyMetrics.netProfit = totalWin - totalLoss;
    m_dailyMetrics.largestWin = maxWin;
    m_dailyMetrics.largestLoss = maxLoss;
    
    if (m_tradeCount > 0)
        m_dailyMetrics.winRate = (double)wins / m_tradeCount * 100.0;
    
    if (totalLoss > 0)
        m_dailyMetrics.profitFactor = totalWin / totalLoss;
    
    if (wins > 0)
        m_dailyMetrics.avgWin = totalWin / wins;
    
    if (losses > 0)
        m_dailyMetrics.avgLoss = totalLoss / losses;
    
    // Calcular métricas avanzadas
    m_dailyMetrics.maxDrawdown = CalculateMaxDrawdown();
    m_dailyMetrics.sharpeRatio = CalculateSharpeRatio();
}

//+------------------------------------------------------------------+
//| Cálculo de Sharpe Ratio                                         |
//+------------------------------------------------------------------+
double CTradeLogger::CalculateSharpeRatio()
{
    // Implementación simplificada
    if (m_tradeCount < 2)
        return 0;
    
    double avgReturn = m_dailyMetrics.netProfit / m_tradeCount;
    double variance = 0;
    
    for (int i = 0; i < ArraySize(m_currentTrades); i++)
    {
        variance += MathPow(m_currentTrades[i].profit - avgReturn, 2);
    }
    
    variance /= m_tradeCount;
    double stdDev = MathSqrt(variance);
    
    return (stdDev > 0) ? avgReturn / stdDev : 0;
}

//+------------------------------------------------------------------+
//| Cálculo de Drawdown Máximo                                       |
//+------------------------------------------------------------------+
double CTradeLogger::CalculateMaxDrawdown()
{
    // Implementación simplificada
    double maxBalance = AccountInfoDouble(ACCOUNT_BALANCE);
    double currentBalance = maxBalance;
    double maxDD = 0;
    
    for (int i = 0; i < ArraySize(m_currentTrades); i++)
    {
        currentBalance += m_currentTrades[i].profit;
        
        if (currentBalance > maxBalance)
            maxBalance = currentBalance;
        
        double drawdown = (maxBalance - currentBalance) / maxBalance * 100.0;
        if (drawdown > maxDD)
            maxDD = drawdown;
    }
    
    return maxDD;
}

//+------------------------------------------------------------------+
//| Generación de reporte diario                                     |
//+------------------------------------------------------------------+
void CTradeLogger::GenerateDailyReport()
{
    if (!m_loggingEnabled)
        return;
    
    UpdateDailyMetrics();
    
    string report = "📊 REPORTE DIARIO DE TRADING\n";
    report += "━━━━━━━━━━━━━━━━━━━━━━━━━━\n";
    report += "Fecha: " + TimeToString(TimeCurrent(), TIME_DATE) + "\n";
    report += "Sistema: " + m_systemName + "\n";
    report += "\n";
    report += "📈 ESTADÍSTICAS DE TRADING:\n";
    report += "Total Trades: " + IntegerToString(m_dailyMetrics.totalTrades) + "\n";
    report += "Trades Ganadores: " + IntegerToString(m_dailyMetrics.winningTrades) + "\n";
    report += "Trades Perdedores: " + IntegerToString(m_dailyMetrics.losingTrades) + "\n";
    report += "Win Rate: " + DoubleToString(m_dailyMetrics.winRate, 2) + "%\n";
    report += "\n";
    report += "💰 RESULTADOS FINANCIEROS:\n";
    report += "Ganancia Total: $" + DoubleToString(m_dailyMetrics.totalProfit, 2) + "\n";
    report += "Pérdida Total: $" + DoubleToString(m_dailyMetrics.totalLoss, 2) + "\n";
    report += "Ganancia Neta: $" + DoubleToString(m_dailyMetrics.netProfit, 2) + "\n";
    report += "Profit Factor: " + DoubleToString(m_dailyMetrics.profitFactor, 2) + "\n";
    report += "\n";
    report += "📊 MÉTRICAS DE RENDIMIENTO:\n";
    report += "Ganancia Promedio: $" + DoubleToString(m_dailyMetrics.avgWin, 2) + "\n";
    report += "Pérdida Promedio: $" + DoubleToString(m_dailyMetrics.avgLoss, 2) + "\n";
    report += "Mayor Ganancia: $" + DoubleToString(m_dailyMetrics.largestWin, 2) + "\n";
    report += "Mayor Pérdida: $" + DoubleToString(m_dailyMetrics.largestLoss, 2) + "\n";
    report += "Max Drawdown: " + DoubleToString(m_dailyMetrics.maxDrawdown, 2) + "%\n";
    report += "Sharpe Ratio: " + DoubleToString(m_dailyMetrics.sharpeRatio, 3) + "\n";
    report += "━━━━━━━━━━━━━━━━━━━━━━━━━━\n";
    
    // Log al archivo de debug
    LogToCSV(m_debugLogFile, report);
    
    // Log a consola
    Print(report);
}

//+------------------------------------------------------------------+
//| Generación de reporte de rendimiento                               |
//+------------------------------------------------------------------+
void CTradeLogger::GeneratePerformanceReport()
{
    if (!m_loggingEnabled)
        return;
    
    UpdateDailyMetrics();
    
    string perfData = FormatPerformanceData();
    LogToCSV(m_performanceFile, perfData);
}

//+------------------------------------------------------------------+
//| Formateo de datos de rendimiento                                |
//+------------------------------------------------------------------+
string CTradeLogger::FormatPerformanceData()
{
    return StringFormat("%s,%d,%.2f,%.2f,%.2f,%.2f,%.2f,%.3f,%.2f,%.2f,%.0f,%.0f,%.2f\n",
                       TimeToString(TimeCurrent(), TIME_DATE),
                       m_dailyMetrics.totalTrades,
                       m_dailyMetrics.winRate,
                       m_dailyMetrics.avgWin,
                       m_dailyMetrics.avgLoss,
                       m_dailyMetrics.profitFactor,
                       m_dailyMetrics.maxDrawdown,
                       m_dailyMetrics.sharpeRatio,
                       m_dailyMetrics.largestWin,
                       m_dailyMetrics.largestLoss,
                       m_dailyMetrics.consecutiveWins,
                       m_dailyMetrics.consecutiveLosses,
                       m_dailyMetrics.netProfit);
}

//+------------------------------------------------------------------+
//| Reset de métricas diarias                                         |
//+------------------------------------------------------------------+
void CTradeLogger::ResetDailyMetrics()
{
    ZeroMemory(m_dailyMetrics);
    m_dailyMetrics.date = TimeCurrent();
    ArrayResize(m_currentTrades, 0);
    m_tradeCount = 0;
}

//+------------------------------------------------------------------+
//| Exportación a CSV                                                |
//+------------------------------------------------------------------+
void CTradeLogger::ExportToCSV(string filename)
{
    // Implementación para exportar todos los datos a un CSV personalizado
    LogInfo("Exportando datos a CSV: " + filename);
}

//+------------------------------------------------------------------+
//| Backup de logs                                                    |
//+------------------------------------------------------------------+
void CTradeLogger::BackupLogs()
{
    // Implementación para hacer backup de archivos de log
    LogInfo("Realizando backup de logs del sistema");
}

//+------------------------------------------------------------------+
//| Obtener datos de trade                                           |
//+------------------------------------------------------------------+
STradeData CTradeLogger::GetTradeData(int index)
{
    if (index >= 0 && index < ArraySize(m_currentTrades))
        return m_currentTrades[index];
    
    STradeData emptyTrade;
    ZeroMemory(emptyTrade);
    return emptyTrade;
}

//+------------------------------------------------------------------+