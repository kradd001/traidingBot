//+------------------------------------------------------------------+
//|                                              CDatabaseManager.mqh |
//|                                  Copyright 2026, Miguel Ángel Vargas |
//|                                   Database Manager for Self-Tuning Engine |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, Miguel Ángel Vargas"
#property link      "Database Manager - Self-Tuning Engine"

#include <Trade\Trade.mqh>

//+------------------------------------------------------------------+
//| Database Manager Class                                           |
//+------------------------------------------------------------------+
class CDatabaseManager
{
private:
    int              m_dbHandle;              // Handle de la base de datos
    string           m_modelId;               // ID del modelo actual
    string           m_dbPath;                // Ruta de la base de datos
    bool             m_initialized;           // Estado de inicialización
    
    // Métodos privados
    string GetDatabasePath();
    bool ExecuteSQL(string query);
    bool PrepareTables();
    
public:
    //--- Constructor/Destructor
    CDatabaseManager();
    ~CDatabaseManager();
    
    //--- Inicialización
    bool Init(string modelId);
    void Deinit();
    bool IsInitialized() { return m_initialized; }
    
    //--- Métodos de Model_Meta
    bool SaveModelMeta(string executionMode, double maxRiskPercent);
    bool LoadModelMeta(string &executionMode, double &maxRiskPercent);
    
    //--- Métodos de Market_Context
    bool SaveMarketContext(datetime timestamp, string symbol, double spread, double atr, int cyclePhase);
    bool LoadMarketContext(double &spread[], double &atr[], int &cyclePhase[], int maxRecords = 100);
    bool GetMarketContextStats(double &avgSpread, double &avgATR);
    
    //--- Métodos de Trade_Ledger
    bool SaveTradeToLedger(datetime time, string type, double volume, double price, 
                          double sl, double tp, double profit, string reason);
    
    // 👇 ¡AQUÍ ESTÁ LA DECLARACIÓN QUE FALTABA! 👇
    bool UpdateTradeExit(datetime exitTime, double profit, double exitPrice);
    
    //--- Métodos de mantenimiento
    bool SaveCurrentState(double &spreadBuffer[], double &atrBuffer[], int &cyclePhases[], int bufferSize);
    void ClearTestData();
    void VacuumDatabase();
    int GetRecordCount(string tableName);
    
    //--- Información
    string GetDatabaseInfo();
    string GetLastUpdateTime();
};
    
//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CDatabaseManager::CDatabaseManager()
{
    m_dbHandle = INVALID_HANDLE;
    m_modelId = "";
    m_initialized = false;
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CDatabaseManager::~CDatabaseManager()
{
    Deinit();
}

//+------------------------------------------------------------------+
//| Inicialización                                                   |
//+------------------------------------------------------------------+
bool CDatabaseManager::Init(string modelId)
{
    if(m_initialized)
        return true;
    
    m_modelId = modelId;
    m_dbPath = GetDatabasePath();
    
    // MODO TESTER: Carpeta aislada, sin COMMON para evitar conflictos de acceso
    if(MQLInfoInteger(MQL_TESTER)) 
    {
        m_dbHandle = DatabaseOpen(m_dbPath, DATABASE_OPEN_READWRITE | DATABASE_OPEN_CREATE);
        Print("⚠️ Ejecutando en Sandbox del Tester (BD Local)");
    }
    else 
    {
        m_dbHandle = DatabaseOpen(m_dbPath, DATABASE_OPEN_READWRITE | DATABASE_OPEN_CREATE | DATABASE_OPEN_COMMON);
    }
    
    if(m_dbHandle == INVALID_HANDLE)
    {
        Print("❌ Error crítico abriendo base de datos. Código: ", GetLastError());
        return false;
    }
    
    Sleep(50);
    
    // Preparar tablas
    if(!PrepareTables())
    {
        Print("❌ Error crítico preparando tablas de la base de datos");
        DatabaseClose(m_dbHandle);
        m_dbHandle = INVALID_HANDLE;
        return false;
    }
    
    m_initialized = true;
    Print("✅ Database Manager inicializado - Modelo: ", m_modelId);
    Print("📁 Ruta BD: ", m_dbPath);
    
    return true;
}

//+------------------------------------------------------------------+
//| Desinicialización                                                |
//+------------------------------------------------------------------+
void CDatabaseManager::Deinit()
{
    if(m_dbHandle != INVALID_HANDLE)
    {
        DatabaseClose(m_dbHandle);
        m_dbHandle = INVALID_HANDLE;
    }
    
    m_initialized = false;
    Print("📁 Database Manager desinicializado");
}

//+------------------------------------------------------------------+
//| Obtener ruta de la base de datos                                 |
//+------------------------------------------------------------------+
string CDatabaseManager::GetDatabasePath()
{
    return "SelfTuningEngine.sqlite"; 
}

//+------------------------------------------------------------------+
//| Ejecutar consulta SQL de escritura DIRECTA                       |
//+------------------------------------------------------------------+
bool CDatabaseManager::ExecuteSQL(string query)
{
    if(m_dbHandle == INVALID_HANDLE) 
        return false;
    
    // 🛡️ CORRECCIÓN DEFINITIVA DE SINTAXIS (SIN DATABASE_PREPARE)
    // Directo al motor para evitar el bug "131073" de MQL5
    bool result = DatabaseExecute(m_dbHandle, query);
    
    if(!result)
    {
        Print("❌ SQL ERROR EJECUTANDO: ", GetLastError(), " -> ", query);
    }
    
    return result; 
}

//+------------------------------------------------------------------+
//| Preparar tablas de la base de datos                              |
//+------------------------------------------------------------------+
bool CDatabaseManager::PrepareTables()
{
    // String ininterrumpido
    string createModelMeta = "CREATE TABLE IF NOT EXISTS Model_Meta (Model_ID TEXT PRIMARY KEY, Execution_Mode TEXT, Max_Risk_Percent REAL, Created_Date INTEGER, Last_Updated INTEGER);";
    if(!ExecuteSQL(createModelMeta)) return false;
    
    string createMarketContext = "CREATE TABLE IF NOT EXISTS Market_Context (Timestamp INTEGER PRIMARY KEY, Symbol TEXT, Spread REAL, ATR REAL, Cycle_Phase INTEGER, Model_ID TEXT);";
    if(!ExecuteSQL(createMarketContext)) return false;
    
    string createTradeLedger = "CREATE TABLE IF NOT EXISTS Trade_Ledger (ID INTEGER PRIMARY KEY AUTOINCREMENT, Timestamp INTEGER, Model_ID TEXT, Type TEXT, Volume REAL, Entry_Price REAL, Stop_Loss REAL, Take_Profit REAL, Exit_Price REAL, Profit REAL, Reason TEXT, Duration_Minutes INTEGER);";
    if(!ExecuteSQL(createTradeLedger)) return false;
    
    return true;
}

//+------------------------------------------------------------------+
//| Guardar metadatos del modelo                                     |
//+------------------------------------------------------------------+
bool CDatabaseManager::SaveModelMeta(string executionMode, double maxRiskPercent)
{
    if(!m_initialized) return false;
    
    datetime now = TimeCurrent();
    
    string query = StringFormat(
        "INSERT OR REPLACE INTO Model_Meta (Model_ID, Execution_Mode, Max_Risk_Percent, Created_Date, Last_Updated) "
        "VALUES ('%s', '%s', %.6f, %I64d, %I64d);",
        m_modelId,
        executionMode,
        maxRiskPercent,
        (long)now,
        (long)now
    );
    
    return ExecuteSQL(query);
}

//+------------------------------------------------------------------+
//| Cargar metadatos del modelo                                      |
//+------------------------------------------------------------------+
bool CDatabaseManager::LoadModelMeta(string &executionMode, double &maxRiskPercent)
{
    if(!m_initialized) return false;
    
    string query = StringFormat("SELECT Execution_Mode, Max_Risk_Percent FROM Model_Meta WHERE Model_ID = '%s';", m_modelId);
    
    int request = DatabasePrepare(m_dbHandle, query);
    if(request == INVALID_HANDLE) return false;
    
    if(DatabaseRead(request))
    {
        DatabaseColumnText(request, 0, executionMode);
        DatabaseColumnDouble(request, 1, maxRiskPercent);
        DatabaseFinalize(request);
        return true;
    }
    
    DatabaseFinalize(request);
    return false;
}

//+------------------------------------------------------------------+
//| Guardar contexto de mercado                                      |
//+------------------------------------------------------------------+
bool CDatabaseManager::SaveMarketContext(datetime timestamp, string symbol, double spread, double atr, int cyclePhase)
{
    if(!m_initialized || m_dbHandle == INVALID_HANDLE) return false;
    
    string spreadStr = DoubleToString(spread, 1);
    string atrStr = DoubleToString(atr, 6);
    StringReplace(spreadStr, ",", ".");
    StringReplace(atrStr, ",", ".");
    
    string query = StringFormat(
        "INSERT OR REPLACE INTO Market_Context (Timestamp, Symbol, Spread, ATR, Cycle_Phase, Model_ID) "
        "VALUES (%I64d, '%s', %s, %s, %d, '%s');",
        (long)timestamp,
        symbol,
        spreadStr,
        atrStr,
        cyclePhase,
        m_modelId
    );
    
    return ExecuteSQL(query);
}

//+------------------------------------------------------------------+
//| Guardar trade en el ledger                                      |
//+------------------------------------------------------------------+
bool CDatabaseManager::SaveTradeToLedger(datetime time, string type, double volume, double price, 
                                        double sl, double tp, double profit, string reason)
{
    if(!m_initialized) return false;
    
    string query = StringFormat(
        "INSERT INTO Trade_Ledger (Timestamp, Model_ID, Type, Volume, Entry_Price, Stop_Loss, Take_Profit, Profit, Reason) "
        "VALUES (%I64d, '%s', '%s', %.6f, %.6f, %.6f, %.6f, %.6f, '%s');",
        (long)time,
        m_modelId,
        type,
        volume,
        price,
        sl,
        tp,
        profit,
        reason
    );
    
    return ExecuteSQL(query);
}

//+------------------------------------------------------------------+
//| Actualizar trade al cerrar (Take Profit o Stop Loss)             |
//+------------------------------------------------------------------+
bool CDatabaseManager::UpdateTradeExit(datetime exitTime, double profit, double exitPrice)
{
    if(!m_initialized || m_dbHandle == INVALID_HANDLE) return false;
        
    string profitStr = DoubleToString(profit, 2);
    string priceStr = DoubleToString(exitPrice, 5);
    StringReplace(profitStr, ",", ".");
    StringReplace(priceStr, ",", ".");
    
    string query = StringFormat(
        "UPDATE Trade_Ledger "
        "SET Exit_Price = %s, Profit = %s, Duration_Minutes = (%I64d - Timestamp)/60 "
        "WHERE Model_ID = '%s' AND Exit_Price IS NULL "
        "AND ID = (SELECT MAX(ID) FROM Trade_Ledger WHERE Model_ID = '%s' AND Exit_Price IS NULL);",
        priceStr,
        profitStr,
        (long)exitTime,
        m_modelId,
        m_modelId
    );
    
    bool success = ExecuteSQL(query);
    if(success) Print("💾 Trade cerrado y actualizado en BD | Profit: $", profitStr);
    
    return success;
}

//+------------------------------------------------------------------+
//| Cargar contexto de mercado                                       |
//+------------------------------------------------------------------+
bool CDatabaseManager::LoadMarketContext(double &spread[], double &atr[], int &cyclePhase[], int maxRecords = 100)
{
    if(!m_initialized) return false;
    
    string query = StringFormat(
        "SELECT Spread, ATR, Cycle_Phase FROM Market_Context "
        "WHERE Model_ID = '%s' ORDER BY Timestamp DESC LIMIT %d;",
        m_modelId,
        maxRecords
    );
    
    int request = DatabasePrepare(m_dbHandle, query);
    if(request == INVALID_HANDLE) return false;
    
    double tempSpread[];
    double tempATR[];
    int tempPhase[];
    int count = 0;
    
    while(DatabaseRead(request))
    {
        ArrayResize(tempSpread, count + 1);
        ArrayResize(tempATR, count + 1);
        ArrayResize(tempPhase, count + 1);
        
        DatabaseColumnDouble(request, 0, tempSpread[count]);
        DatabaseColumnDouble(request, 1, tempATR[count]);
        DatabaseColumnInteger(request, 2, tempPhase[count]);
        
        count++;
    }
    
    DatabaseFinalize(request);
    
    if(count == 0) return false;
    
    ArrayResize(spread, count);
    ArrayResize(atr, count);
    ArrayResize(cyclePhase, count);
    
    for(int i = 0; i < count; i++)
    {
        spread[i] = tempSpread[count - 1 - i];
        atr[i] = tempATR[count - 1 - i];
        cyclePhase[i] = tempPhase[count - 1 - i];
    }
    
    return true;
}

//+------------------------------------------------------------------+
//| Obtener estadísticas del contexto de mercado                     |
//+------------------------------------------------------------------+
bool CDatabaseManager::GetMarketContextStats(double &avgSpread, double &avgATR)
{
    if(!m_initialized) return false;
    
    string query = StringFormat(
        "SELECT AVG(Spread), AVG(ATR) FROM Market_Context "
        "WHERE Model_ID = '%s' AND Timestamp > %I64d;",
        m_modelId,
        (long)(TimeCurrent() - 7 * 24 * 3600)
    );
    
    int request = DatabasePrepare(m_dbHandle, query);
    if(request == INVALID_HANDLE) return false;
    
    if(DatabaseRead(request))
    {
        DatabaseColumnDouble(request, 0, avgSpread);
        DatabaseColumnDouble(request, 1, avgATR);
        DatabaseFinalize(request);
        return true;
    }
    
    DatabaseFinalize(request);
    return false;
}

//+------------------------------------------------------------------+
//| Guardar estado actual en buffers                                 |
//+------------------------------------------------------------------+
bool CDatabaseManager::SaveCurrentState(double &spreadBuffer[], double &atrBuffer[], int &cyclePhases[], int bufferSize)
{
    if(!m_initialized) return false;
    
    datetime currentTimestamp = TimeCurrent();
    int lastIndex = bufferSize - 1;
    
    return SaveMarketContext(currentTimestamp, _Symbol, spreadBuffer[lastIndex], atrBuffer[lastIndex], cyclePhases[lastIndex]);
}

//+------------------------------------------------------------------+
//| Limpiar datos de testing                                        |
//+------------------------------------------------------------------+
void CDatabaseManager::ClearTestData()
{
    if(!m_initialized) return;
    ExecuteSQL(StringFormat("DELETE FROM Market_Context WHERE Model_ID = '%s';", m_modelId));
    ExecuteSQL(StringFormat("DELETE FROM Trade_Ledger WHERE Model_ID = '%s';", m_modelId));
    ExecuteSQL("DELETE FROM sqlite_sequence WHERE name = 'Trade_Ledger';");
}

//+------------------------------------------------------------------+
//| Optimizar base de datos                                         |
//+------------------------------------------------------------------+
void CDatabaseManager::VacuumDatabase()
{
    if(!m_initialized) return;
    ExecuteSQL("VACUUM;");
}

//+------------------------------------------------------------------+
//| Obtener conteo de registros                                     |
//+------------------------------------------------------------------+
int CDatabaseManager::GetRecordCount(string tableName)
{
    if(!m_initialized) return 0;
    
    string query = StringFormat("SELECT COUNT(*) FROM %s;", tableName);
    
    int request = DatabasePrepare(m_dbHandle, query);
    if(request == INVALID_HANDLE) return 0;
    
    int count = 0;
    if(DatabaseRead(request))
    {
        DatabaseColumnInteger(request, 0, count);
    }
    
    DatabaseFinalize(request);
    return count;
}

//+------------------------------------------------------------------+
//| Obtener información de la base de datos                         |
//+------------------------------------------------------------------+
string CDatabaseManager::GetDatabaseInfo()
{
    if(!m_initialized) return "Base de datos no inicializada";
    
    string info = "";
    info += "📊 INFORMACIÓN DE BASE DE DATOS\n";
    info += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n";
    info += "Modelo ID: " + m_modelId + "\n";
    info += "Ruta: " + m_dbPath + "\n";
    info += "Registros Market_Context: " + IntegerToString(GetRecordCount("Market_Context")) + "\n";
    info += "Registros Trade_Ledger: " + IntegerToString(GetRecordCount("Trade_Ledger")) + "\n";
    info += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n";
    
    return info;
}

//+------------------------------------------------------------------+
//| Obtener última actualización                                     |
//+------------------------------------------------------------------+
string CDatabaseManager::GetLastUpdateTime()
{
    if(!m_initialized) return "N/A";
    
    string query = StringFormat("SELECT MAX(Timestamp) FROM Market_Context WHERE Model_ID = '%s';", m_modelId);
    
    int request = DatabasePrepare(m_dbHandle, query);
    if(request == INVALID_HANDLE) return "Error";
    
    string lastUpdate = "N/A";
    if(DatabaseRead(request))
    {
        long timestamp;
        DatabaseColumnLong(request, 0, timestamp);
        if(timestamp > 0)
            lastUpdate = TimeToString((datetime)timestamp, TIME_SECONDS);
    }
    
    DatabaseFinalize(request);
    return lastUpdate;
}
//+------------------------------------------------------------------+