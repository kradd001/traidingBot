//+------------------------------------------------------------------+
//|                                            SwingSR_Database.mqh  |
//|  Capa SQLite nativa de MQL5 (DatabaseOpen / DatabasePrepare /    |
//|  DatabaseRead) para ExpertoSwingSR.                              |
//|                                                                  |
//|  Reemplaza logs y CSV. Tres tablas (esquema v1.2):               |
//|   - decision_inputs: TODO lo que el bot considero en cada        |
//|     evaluacion de vela H1 cerrada (auditoria de la decision).    |
//|     v1.1: filtros estructurados (f_horario, f_atr, f_spread,     |
//|     f_tendencia, f_distancia_nivel, f_posicion_abierta),         |
//|     atr_h1 poblado, dist_nivel_pips, tick_volume, vol_ratio,     |
//|     rsi_h1 y levels_json con antiguedad y ultimo toque.          |
//|     v1.2: f_posicion_abierta=0 SOLO cuando el cupo de            |
//|     posiciones esta lleno (razon 'posiciones llenas (2/2)');     |
//|     el bloqueo por zona ocupada se audita en rejected_signals.   |
//|   - trades: operaciones abiertas y cerradas con toda la          |
//|     informacion auditable. v1.1: mfe_pips / mae_pips.            |
//|     v1.2: be_aplicado / trail_aplicado (0/1) para auditar        |
//|     breakeven y trailing por operacion.                          |
//|   - rejected_signals (v1.1): senales que casi se formaron pero   |
//|     fueron bloqueadas. v1.2: razones diferenciadas               |
//|     'posiciones llenas (2/2)' vs 'zona ya ocupada por            |
//|     posicion abierta'.                                           |
//|   - news_events (v1.3): noticias detectadas via calendario       |
//|     economico de MT5 (CalendarValueHistory/CalendarEventById).   |
//|     En el Strategy Tester queda vacia (el calendario no esta     |
//|     disponible); en demo/live se puebla sola.                    |
//|                                                                  |
//|  NOVEDADES v1.3 (solo registro, NO filtran nada todavia):        |
//|   - decision_inputs: news_event (1 = habia noticia relevante en  |
//|     la ventana de bloqueo, independientemente de si el filtro    |
//|     esta activo).                                                |
//|   - trades: tick_volume, vol_ratio y news_event de la vela de    |
//|     entrada (para validar la hipotesis de volumen despues).      |
//|                                                                  |
//|  NOVEDADES v1.4 (REVERTIDAS en v1.5 - consenso multi-TF):        |
//|   - Las columnas trend_m1..trend_m30, cuenta_alcistas,           |
//|     cuenta_bajistas y direccion_consenso se eliminan del         |
//|     esquema: el consenso demostró ser dañino en backtest y       |
//|     v1.5 lo reemplaza por el filtro de pendiente H1.             |
//|                                                                  |
//|  NOVEDADES v1.5 (filtro pendiente H1 anti-chasing):              |
//|   - decision_inputs: slope_h1_pips (pendiente H1 por regresion   |
//|     lineal de 12 velas cerradas, en pips/vela; valor ALINEADO    |
//|     con la direccion cuando hubo senal, crudo si no).            |
//|   - rejected_signals: razon 'chasing: pendiente H1 +X.XX         |
//|     pips/vela > 2.3' cuando el filtro rechaza la senal.          |
//|                                                                  |
//|  MIGRACION v1.4 -> v1.5: si la DB existente tiene trend_m1 en    |
//|  decision_inputs (esquema v1.4), se renombra a <archivo>.db.v14  |
//|  y se crea una nueva (la data v1.4 es de backtest, no se pierde  |
//|  nada critico). Las migraciones anteriores se conservan.         |
//|                                                                  |
//|  LIMITACION CONOCIDA (frontera con Python):                      |
//|   - MQL5 no expone triggers ni consultas agregadas complejas     |
//|     desde el EA; los reportes (win rate, PF, drawdown) se hacen  |
//|     leyendo la tabla trades desde Python/DB Browser for SQLite.  |
//|   - En el Strategy Tester el calendario economico integrado no   |
//|     esta disponible; el filtro de noticias no filtra en backtest |
//|     (queda registrado en decision_inputs).                       |
//|  Analisis y codigo educativos; no es asesoria financiera.        |
//+------------------------------------------------------------------+
#ifndef __SWINGSR_DATABASE_MQH__
#define __SWINGSR_DATABASE_MQH__

//+------------------------------------------------------------------+
//| Ejecuta una sentencia preparada (INSERT/UPDATE).                 |
//| OJO: DatabaseRead sobre INSERT/UPDATE devuelve false porque no   |
//| hay filas de resultado; la sentencia SI se ejecuta. Al agotarse  |
//| las filas, DatabaseRead fija el error 5126 (ERR_DATABASE_STEP,   |
//| "no more rows"), que es el final NORMAL de la sentencia, no un   |
//| fallo. Solo 5126 se considera exito; cualquier otro codigo es    |
//| un error real (p.ej. 5123 constraint, 5125 disco lleno).         |
//+------------------------------------------------------------------+
bool DB_Exec(const int stmt)
  {
   ResetLastError();
   bool hasRow = DatabaseRead(stmt);   // un paso ejecuta la sentencia completa
   uint err = GetLastError();
   DatabaseFinalize(stmt);
   //--- Exito: hay fila (no deberia pasar en INSERT/UPDATE) o fin de
   //--- filas normal (5126 = ERR_DATABASE_STEP "no more rows")
   if(hasRow || err == 0 || err == 5126)
      return true;
   Print("SwingSR-DB: exec fallo, codigo=", err);
   return false;
  }

//+------------------------------------------------------------------+
//| Detecta si la DB abierta tiene el esquema viejo v1.0             |
//| (decision_inputs con columna 'filters' de texto libre).          |
//+------------------------------------------------------------------+
bool DB_HasOldSchema(const int db)
  {
   int stmt = DatabasePrepare(db,
      "SELECT COUNT(*) FROM pragma_table_info('decision_inputs') WHERE name='filters'");
   if(stmt == INVALID_HANDLE) return false;   // tabla no existe -> esquema nuevo
   bool old = false;
   if(DatabaseRead(stmt))
     {
      double v = 0.0;
      if(DatabaseColumnDouble(stmt, 0, v))
         old = ((int)v > 0);
     }
   DatabaseFinalize(stmt);
   return old;
  }

//+------------------------------------------------------------------+
//| v1.2: detecta si la DB tiene esquema v1.1 (trades sin la columna |
//| be_aplicado).                                                    |
//+------------------------------------------------------------------+
bool DB_HasV11Schema(const int db)
  {
   int stmt = DatabasePrepare(db,
      "SELECT COUNT(*) FROM pragma_table_info('trades') WHERE name='be_aplicado'");
   if(stmt == INVALID_HANDLE) return false;
   bool has = false;
   if(DatabaseRead(stmt))
     {
      double v = 0.0;
      if(DatabaseColumnDouble(stmt, 0, v))
         has = ((int)v > 0);
     }
   DatabaseFinalize(stmt);
   return has;
  }

//+------------------------------------------------------------------+
//| v1.3: detecta si la DB tiene esquema v1.2 (trades sin la columna |
//| tick_volume).                                                    |
//+------------------------------------------------------------------+
bool DB_HasV12Schema(const int db)
  {
   int stmt = DatabasePrepare(db,
      "SELECT COUNT(*) FROM pragma_table_info('trades') WHERE name='tick_volume'");
   if(stmt == INVALID_HANDLE) return false;
   bool has = false;
   if(DatabaseRead(stmt))
     {
      double v = 0.0;
      if(DatabaseColumnDouble(stmt, 0, v))
         has = ((int)v > 0);
     }
   DatabaseFinalize(stmt);
   return has;
  }

//+------------------------------------------------------------------+
//| v1.5: detecta si la DB tiene esquema v1.4 (decision_inputs con   |
//| la columna trend_m1 del consenso multi-TF, eliminado en v1.5).   |
//+------------------------------------------------------------------+
bool DB_HasV14Schema(const int db)
  {
   int stmt = DatabasePrepare(db,
      "SELECT COUNT(*) FROM pragma_table_info('decision_inputs') WHERE name='trend_m1'");
   if(stmt == INVALID_HANDLE) return false;
   bool has = false;
   if(DatabaseRead(stmt))
     {
      double v = 0.0;
      if(DatabaseColumnDouble(stmt, 0, v))
         has = ((int)v > 0);
     }
   DatabaseFinalize(stmt);
   return has;
  }

//+------------------------------------------------------------------+
//| Abre (o crea) la base y las tablas. Devuelve handle o INVALID_HANDLE |
//| v1.1: si detecta esquema v1.0, renombra el archivo a .db.v1      |
//| (data de prueba del sandbox) y crea una DB nueva con el esquema  |
//| nuevo.                                                           |
//| v1.2: si detecta esquema v1.1 (sin be_aplicado), renombra a      |
//| .db.v11 y crea una DB nueva con be_aplicado/trail_aplicado.      |
//| v1.3: si detecta esquema v1.2 (sin tick_volume en trades),       |
//| renombra a .db.v12 y crea una DB nueva con volumen + noticias.   |
//| v1.5: si detecta esquema v1.4 (con trend_m1 en decision_inputs), |
//| renombra a .db.v14 y crea una DB nueva con slope_h1_pips.        |
//+------------------------------------------------------------------+
int DB_Open(const string fileName)
  {
   int db = DatabaseOpen(fileName, DATABASE_OPEN_READWRITE | DATABASE_OPEN_CREATE);
   if(db == INVALID_HANDLE)
     {
      Print("SwingSR-DB: error abriendo ", fileName, " codigo=", GetLastError());
      return INVALID_HANDLE;
     }

   //--- Migracion: esquema v1.0 detectado -> renombrar y recrear
   if(DB_HasOldSchema(db))
     {
      DatabaseClose(db);
      string renamed = fileName + ".v1";
      if(FileMove(fileName, 0, renamed, FILE_REWRITE))
         Print("SwingSR-DB: esquema v1.0 detectado, DB renombrada a ", renamed,
               " (data de prueba). Se crea DB nueva v1.1.");
      else
         Print("SwingSR-DB: esquema v1.0 detectado pero no se pudo renombrar ",
               fileName, " (codigo=", GetLastError(), "). Se BORRA la DB vieja.");
      DatabaseOpen(fileName, DATABASE_OPEN_READWRITE | DATABASE_OPEN_CREATE);
      db = DatabaseOpen(fileName, DATABASE_OPEN_READWRITE | DATABASE_OPEN_CREATE);
      if(db == INVALID_HANDLE)
        {
         Print("SwingSR-DB: error reabriendo ", fileName, " codigo=", GetLastError());
         return INVALID_HANDLE;
        }
     }

   //--- Migracion v1.2: esquema v1.1 detectado -> renombrar y recrear
   if(DB_HasV11Schema(db))
     {
      DatabaseClose(db);
      string renamed = fileName + ".v11";
      if(FileMove(fileName, 0, renamed, FILE_REWRITE))
         Print("SwingSR-DB: esquema v1.1 detectado, DB renombrada a ", renamed,
               " (backtest anterior). Se crea DB nueva v1.2.");
      else
         Print("SwingSR-DB: esquema v1.1 detectado pero no se pudo renombrar ",
               fileName, " (codigo=", GetLastError(), "). Se BORRA la DB vieja.");
      db = DatabaseOpen(fileName, DATABASE_OPEN_READWRITE | DATABASE_OPEN_CREATE);
      if(db == INVALID_HANDLE)
        {
         Print("SwingSR-DB: error reabriendo ", fileName, " codigo=", GetLastError());
         return INVALID_HANDLE;
        }
     }

   //--- Migracion v1.3: esquema v1.2 detectado -> renombrar y recrear
   if(DB_HasV12Schema(db))
     {
      DatabaseClose(db);
      string renamed = fileName + ".v12";
      if(FileMove(fileName, 0, renamed, FILE_REWRITE))
         Print("SwingSR-DB: esquema v1.2 detectado, DB renombrada a ", renamed,
               " (backtest anterior). Se crea DB nueva v1.3.");
      else
         Print("SwingSR-DB: esquema v1.2 detectado pero no se pudo renombrar ",
               fileName, " (codigo=", GetLastError(), "). Se BORRA la DB vieja.");
      db = DatabaseOpen(fileName, DATABASE_OPEN_READWRITE | DATABASE_OPEN_CREATE);
      if(db == INVALID_HANDLE)
        {
         Print("SwingSR-DB: error reabriendo ", fileName, " codigo=", GetLastError());
         return INVALID_HANDLE;
        }
     }

   //--- Migracion v1.5: esquema v1.4 detectado -> renombrar y recrear
   if(DB_HasV14Schema(db))
     {
      DatabaseClose(db);
      string renamed = fileName + ".v14";
      if(FileMove(fileName, 0, renamed, FILE_REWRITE))
         Print("SwingSR-DB: esquema v1.4 detectado, DB renombrada a ", renamed,
               " (backtest anterior). Se crea DB nueva v1.5.");
      else
         Print("SwingSR-DB: esquema v1.4 detectado pero no se pudo renombrar ",
               fileName, " (codigo=", GetLastError(), "). Se BORRA la DB vieja.");
      db = DatabaseOpen(fileName, DATABASE_OPEN_READWRITE | DATABASE_OPEN_CREATE);
      if(db == INVALID_HANDLE)
        {
         Print("SwingSR-DB: error reabriendo ", fileName, " codigo=", GetLastError());
         return INVALID_HANDLE;
        }
     }

   //--- Tabla 1: decision_inputs (auditoria de cada decision, esquema v1.1)
   if(!DatabaseExecute(db,
      "CREATE TABLE IF NOT EXISTS decision_inputs ("
      " id INTEGER PRIMARY KEY AUTOINCREMENT,"
      " ts TEXT NOT NULL,"                 // timestamp de la evaluacion
      " symbol TEXT NOT NULL,"
      " timeframe TEXT NOT NULL,"
      " price REAL,"
      " bid REAL, ask REAL, spread_pips REAL,"
      " trend TEXT,"                       // ALCISTA / BAJISTA / SIN_TENDENCIA
      " ema50_d1 REAL, ema200_d1 REAL,"
      " atr_h1 REAL, atr_pips REAL,"       // atr_h1 en precio, atr_pips en pips
      " dist_nivel_pips REAL,"             // v1.1: distancia al nivel mas cercano
      " tick_volume INTEGER,"              // v1.1: volumen de la vela 1
      " vol_ratio REAL,"                   // v1.1: volumen vela 1 / promedio 20
      " rsi_h1 REAL,"                      // v1.1: RSI 14 H1 (auditoria futura)
      " levels_json TEXT,"                 // niveles: precio|tipo|toques|antiguedad|ultimo toque
      " signal TEXT,"                      // REBOTE_ALCISTA / FAKEOUT_BAJISTA / NINGUNA ...
      " f_horario INTEGER,"                // v1.1: 1 = filtro PASO, 0 = bloqueo
      " f_atr INTEGER,"
      " f_spread INTEGER,"
      " f_tendencia INTEGER,"
      " f_distancia_nivel INTEGER,"
      " f_posicion_abierta INTEGER,"
      " news_event INTEGER,"               // v1.3: 1 = noticia relevante en ventana de bloqueo
      " slope_h1_pips REAL,"               // v1.5: pendiente H1 (pips/vela; alineada si hubo senal)
      " decision TEXT,"                    // ABRIR_COMPRA / ABRIR_VENTA / ESPERAR
      " reason TEXT);"                     // por que, en texto legible
      ))
     {
      Print("SwingSR-DB: error creando decision_inputs: ", GetLastError());
      DatabaseClose(db);
      return INVALID_HANDLE;
     }

   //--- Tabla 2: trades (auditoria completa de operaciones, esquema v1.1)
   if(!DatabaseExecute(db,
      "CREATE TABLE IF NOT EXISTS trades ("
      " id INTEGER PRIMARY KEY AUTOINCREMENT,"
      " ticket INTEGER,"
      " symbol TEXT,"
      " direction TEXT,"                   // BUY / SELL
      " setup TEXT,"                       // REBOTE / FAKEOUT
      " lots REAL,"
      " entry_price REAL, exit_price REAL,"
      " sl REAL, tp REAL,"
      " sl_pips REAL, tp_pips REAL, rr REAL,"
      " mfe_pips REAL,"                    // v1.1: excursion maxima a favor (pips)
      " mae_pips REAL,"                    // v1.1: excursion maxima en contra (pips)
      " be_aplicado INTEGER DEFAULT 0,"    // v1.2: breakeven aplicado (0/1)
      " trail_aplicado INTEGER DEFAULT 0," // v1.2: trailing aplicado (0/1)
      " tick_volume INTEGER,"              // v1.3: volumen de la vela de entrada
      " vol_ratio REAL,"                   // v1.3: volumen vela entrada / promedio 20
      " news_event INTEGER,"               // v1.3: 1 = noticia relevante en ventana de bloqueo
      " commission REAL, swap REAL, profit REAL,"
      " close_reason TEXT,"                // TP / SL / BREAKEVEN / MANUAL / EA_TIEMPO
      " open_time TEXT, close_time TEXT,"
      " balance_after REAL);"
      ))
     {
      Print("SwingSR-DB: error creando trades: ", GetLastError());
      DatabaseClose(db);
      return INVALID_HANDLE;
     }

   //--- Tabla 3 (v1.1): senales que casi se formaron pero fueron bloqueadas
   if(!DatabaseExecute(db,
      "CREATE TABLE IF NOT EXISTS rejected_signals ("
      " id INTEGER PRIMARY KEY AUTOINCREMENT,"
      " ts TEXT NOT NULL,"
      " signal TEXT,"                      // senal detectada antes del bloqueo
      " level_price REAL,"                 // nivel involucrado
      " dist_pips REAL,"                   // distancia al nivel en pips
      " reason TEXT,"                      // por que se bloqueo
      " would_have_profit REAL);"          // opcional (NULL: requiere simular)
      ))
     {
      Print("SwingSR-DB: error creando rejected_signals: ", GetLastError());
      DatabaseClose(db);
      return INVALID_HANDLE;
     }

   //--- Tabla 4 (v1.3): noticias detectadas via calendario economico de MT5.
   //--- En el Strategy Tester queda vacia (calendario no disponible);
   //--- en demo/live se puebla sola con los eventos que el EA consulta.
   if(!DatabaseExecute(db,
      "CREATE TABLE IF NOT EXISTS news_events ("
      " id INTEGER PRIMARY KEY AUTOINCREMENT,"
      " time TEXT NOT NULL,"               // hora del evento (hora del servidor)
      " currency TEXT,"                    // USD, EUR, ...
      " impact TEXT,"                      // CALENDAR_IMPORTANCE_HIGH / MODERATE / LOW / NONE
      " title TEXT,"                       // nombre del evento
      " description TEXT);"                // texto descriptivo del evento
      ))
     {
      Print("SwingSR-DB: error creando news_events: ", GetLastError());
      DatabaseClose(db);
      return INVALID_HANDLE;
     }

   return db;
  }

//+------------------------------------------------------------------+
//| Inserta una fila en decision_inputs (esquema v1.5)               |
//| fHorario/fAtr/fSpread/fTendencia/fDistNivel/fPosAbierta:         |
//|   1 = el filtro PASO, 0 = el filtro BLOQUEO.                     |
//| newsEvent: 1 = habia noticia relevante en la ventana de bloqueo  |
//| (se registra SIEMPRE, aunque el filtro de noticias este apagado).|
//| v1.5: slopeH1Pips = pendiente H1 en pips/vela (valor ALINEADO    |
//| con la direccion de la senal cuando hubo senal; crudo si no).    |
//+------------------------------------------------------------------+
bool DB_LogDecision(const int db, const string ts, const string symbol, const string tf,
                    const double price, const double bid, const double ask, const double spreadPips,
                    const string trend, const double ema50, const double ema200,
                    const double atrH1, const double atrPips, const double distNivelPips,
                    const long tickVolume, const double volRatio, const double rsiH1,
                    const string levelsJson, const string signal,
                    const int fHorario, const int fAtr, const int fSpread,
                    const int fTendencia, const int fDistNivel, const int fPosAbierta,
                    const int newsEvent,
                    const double slopeH1Pips,
                    const string decision, const string reason)
  {
   if(db == INVALID_HANDLE) return false;
   int stmt = DatabasePrepare(db,
      "INSERT INTO decision_inputs (ts, symbol, timeframe, price, bid, ask, spread_pips,"
      " trend, ema50_d1, ema200_d1, atr_h1, atr_pips, dist_nivel_pips,"
      " tick_volume, vol_ratio, rsi_h1, levels_json, signal,"
      " f_horario, f_atr, f_spread, f_tendencia, f_distancia_nivel, f_posicion_abierta,"
      " news_event, slope_h1_pips,"
      " decision, reason)"
      " VALUES (?1,?2,?3,?4,?5,?6,?7,?8,?9,?10,?11,?12,?13,?14,?15,?16,?17,?18,"
      "?19,?20,?21,?22,?23,?24,?25,?26,?27,?28)");
   if(stmt == INVALID_HANDLE)
     {
      Print("SwingSR-DB: prepare decision_inputs fallo: ", GetLastError());
      return false;
     }
   DatabaseBind(stmt, 0,  ts);
   DatabaseBind(stmt, 1,  symbol);
   DatabaseBind(stmt, 2,  tf);
   DatabaseBind(stmt, 3,  price);
   DatabaseBind(stmt, 4,  bid);
   DatabaseBind(stmt, 5,  ask);
   DatabaseBind(stmt, 6,  spreadPips);
   DatabaseBind(stmt, 7,  trend);
   DatabaseBind(stmt, 8,  ema50);
   DatabaseBind(stmt, 9,  ema200);
   DatabaseBind(stmt, 10, atrH1);
   DatabaseBind(stmt, 11, atrPips);
   DatabaseBind(stmt, 12, distNivelPips);
   DatabaseBind(stmt, 13, tickVolume);
   DatabaseBind(stmt, 14, volRatio);
   DatabaseBind(stmt, 15, rsiH1);
   DatabaseBind(stmt, 16, levelsJson);
   DatabaseBind(stmt, 17, signal);
   DatabaseBind(stmt, 18, fHorario);
   DatabaseBind(stmt, 19, fAtr);
   DatabaseBind(stmt, 20, fSpread);
   DatabaseBind(stmt, 21, fTendencia);
   DatabaseBind(stmt, 22, fDistNivel);
   DatabaseBind(stmt, 23, fPosAbierta);
   DatabaseBind(stmt, 24, newsEvent);
   DatabaseBind(stmt, 25, slopeH1Pips);
   DatabaseBind(stmt, 26, decision);
   DatabaseBind(stmt, 27, reason);
   return DB_Exec(stmt);
  }

//+------------------------------------------------------------------+
//| Inserta una operacion recien abierta. Devuelve el id de la fila. |
//| v1.3: registra tick_volume, vol_ratio y news_event de la vela de |
//| entrada (solo auditoria; el volumen NO filtra todavia).          |
//+------------------------------------------------------------------+
long DB_LogTradeOpen(const int db, const ulong ticket, const string symbol, const string direction,
                     const string setup, const double lots, const double entry, const double sl,
                     const double tp, const double slPips, const double tpPips, const double rr,
                     const long tickVolume, const double volRatio, const int newsEvent,
                     const string openTime)
  {
   if(db == INVALID_HANDLE) return -1;
   int stmt = DatabasePrepare(db,
      "INSERT INTO trades (ticket, symbol, direction, setup, lots, entry_price, sl, tp,"
      " sl_pips, tp_pips, rr, mfe_pips, mae_pips, tick_volume, vol_ratio, news_event, open_time)"
      " VALUES (?1,?2,?3,?4,?5,?6,?7,?8,?9,?10,?11,0.0,0.0,?12,?13,?14,?15)");
   if(stmt == INVALID_HANDLE) return -1;
   DatabaseBind(stmt, 0,  (long)ticket);
   DatabaseBind(stmt, 1,  symbol);
   DatabaseBind(stmt, 2,  direction);
   DatabaseBind(stmt, 3,  setup);
   DatabaseBind(stmt, 4,  lots);
   DatabaseBind(stmt, 5,  entry);
   DatabaseBind(stmt, 6,  sl);
   DatabaseBind(stmt, 7,  tp);
   DatabaseBind(stmt, 8,  slPips);
   DatabaseBind(stmt, 9,  tpPips);
   DatabaseBind(stmt, 10, rr);
   DatabaseBind(stmt, 11, tickVolume);
   DatabaseBind(stmt, 12, volRatio);
   DatabaseBind(stmt, 13, newsEvent);
   DatabaseBind(stmt, 14, openTime);
   if(!DB_Exec(stmt)) return -1;
   // MQL5 no expone last_insert_rowid(); recuperamos el id con una consulta
   int stmtId = DatabasePrepare(db, "SELECT last_insert_rowid()");
   if(stmtId == INVALID_HANDLE) return -1;
   long rowId = -1;
   if(DatabaseRead(stmtId))
     {
      double v = 0.0;
      if(DatabaseColumnDouble(stmtId, 0, v))
         rowId = (long)v;
     }
   DatabaseFinalize(stmtId);
   return rowId;
  }

//+------------------------------------------------------------------+
//| Actualiza mfe/mae de la operacion abierta (se llama en cada      |
//| tick/barra mientras la posicion vive; solo escribe si crecio).   |
//+------------------------------------------------------------------+
bool DB_UpdateTradeExcursion(const int db, const long rowId,
                             const double mfePips, const double maePips)
  {
   if(db == INVALID_HANDLE || rowId < 0) return false;
   int stmt = DatabasePrepare(db,
      "UPDATE trades SET mfe_pips=?1, mae_pips=?2 WHERE id=?3"
      " AND (mfe_pips < ?1 OR mae_pips < ?2)");
   if(stmt == INVALID_HANDLE) return false;
   DatabaseBind(stmt, 0, mfePips);
   DatabaseBind(stmt, 1, maePips);
   DatabaseBind(stmt, 2, rowId);
   return DB_Exec(stmt);
  }

//+------------------------------------------------------------------+
//| v1.2: marca breakeven aplicado en la operacion                   |
//+------------------------------------------------------------------+
bool DB_MarkBreakeven(const int db, const long rowId)
  {
   if(db == INVALID_HANDLE || rowId < 0) return false;
   int stmt = DatabasePrepare(db,
      "UPDATE trades SET be_aplicado=1 WHERE id=?1");
   if(stmt == INVALID_HANDLE) return false;
   DatabaseBind(stmt, 0, rowId);
   return DB_Exec(stmt);
  }

//+------------------------------------------------------------------+
//| v1.2: marca trailing aplicado en la operacion                    |
//+------------------------------------------------------------------+
bool DB_MarkTrailing(const int db, const long rowId)
  {
   if(db == INVALID_HANDLE || rowId < 0) return false;
   int stmt = DatabasePrepare(db,
      "UPDATE trades SET trail_aplicado=1 WHERE id=?1");
   if(stmt == INVALID_HANDLE) return false;
   DatabaseBind(stmt, 0, rowId);
   return DB_Exec(stmt);
  }

//+------------------------------------------------------------------+
//| Actualiza la fila al cerrar la operacion                         |
//+------------------------------------------------------------------+
bool DB_LogTradeClose(const int db, const long rowId, const double exitPrice,
                      const double commission, const double swap, const double profit,
                      const string closeReason, const string closeTime, const double balanceAfter)
  {
   if(db == INVALID_HANDLE || rowId < 0) return false;
   int stmt = DatabasePrepare(db,
      "UPDATE trades SET exit_price=?1, commission=?2, swap=?3, profit=?4,"
      " close_reason=?5, close_time=?6, balance_after=?7 WHERE id=?8");
   if(stmt == INVALID_HANDLE) return false;
   DatabaseBind(stmt, 0, exitPrice);
   DatabaseBind(stmt, 1, commission);
   DatabaseBind(stmt, 2, swap);
   DatabaseBind(stmt, 3, profit);
   DatabaseBind(stmt, 4, closeReason);
   DatabaseBind(stmt, 5, closeTime);
   DatabaseBind(stmt, 6, balanceAfter);
   DatabaseBind(stmt, 7, rowId);
   return DB_Exec(stmt);
  }

//+------------------------------------------------------------------+
//| v1.3: registra un evento de noticias detectado por el calendario |
//| economico de MT5. Se llama desde el EA cuando el calendario esta |
//| disponible (demo/live); en el tester la tabla queda vacia.       |
//+------------------------------------------------------------------+
bool DB_LogNewsEvent(const int db, const string eventTime, const string currency,
                     const string impact, const string title, const string description)
  {
   if(db == INVALID_HANDLE) return false;
   int stmt = DatabasePrepare(db,
      "INSERT INTO news_events (time, currency, impact, title, description)"
      " VALUES (?1,?2,?3,?4,?5)");
   if(stmt == INVALID_HANDLE) return false;
   DatabaseBind(stmt, 0, eventTime);
   DatabaseBind(stmt, 1, currency);
   DatabaseBind(stmt, 2, impact);
   DatabaseBind(stmt, 3, title);
   DatabaseBind(stmt, 4, description);
   return DB_Exec(stmt);
  }

//+------------------------------------------------------------------+
//| Registra una senal bloqueada por filtro o posicion abierta (v1.1)|
//| Devuelve el id de la fila (para actualizar would_have_profit     |
//| despues de simular el trade hipotetico).                         |
//+------------------------------------------------------------------+
long DB_LogRejectedSignal(const int db, const string ts, const string signal,
                          const double levelPrice, const double distPips, const string reason)
  {
   if(db == INVALID_HANDLE) return -1;
   int stmt = DatabasePrepare(db,
      "INSERT INTO rejected_signals (ts, signal, level_price, dist_pips, reason)"
      " VALUES (?1,?2,?3,?4,?5)");
   if(stmt == INVALID_HANDLE) return -1;
   DatabaseBind(stmt, 0, ts);
   DatabaseBind(stmt, 1, signal);
   DatabaseBind(stmt, 2, levelPrice);
   DatabaseBind(stmt, 3, distPips);
   DatabaseBind(stmt, 4, reason);
   if(!DB_Exec(stmt)) return -1;
   //--- MQL5 no expone last_insert_rowid(); se recupera con una consulta
   int stmtId = DatabasePrepare(db, "SELECT last_insert_rowid()");
   if(stmtId == INVALID_HANDLE) return -1;
   long rowId = -1;
   if(DatabaseRead(stmtId))
     {
      double v = 0.0;
      if(DatabaseColumnDouble(stmtId, 0, v))
         rowId = (long)v;
     }
   DatabaseFinalize(stmtId);
   return rowId;
  }

//+------------------------------------------------------------------+
//| v1.5.1: escribe would_have_profit de una senal rechazada ya      |
//| resuelta (simulacion del trade hipotetico terminada).            |
//+------------------------------------------------------------------+
bool DB_UpdateRejectedProfit(const int db, const long rowId, const double wouldHaveProfit)
  {
   if(db == INVALID_HANDLE || rowId < 0) return false;
   int stmt = DatabasePrepare(db,
      "UPDATE rejected_signals SET would_have_profit = ?1 WHERE id = ?2");
   if(stmt == INVALID_HANDLE) return false;
   DatabaseBind(stmt, 0, wouldHaveProfit);
   DatabaseBind(stmt, 1, rowId);
   return DB_Exec(stmt);
  }

//+------------------------------------------------------------------+
//| Consultas auxiliares para limites configurables                  |
//+------------------------------------------------------------------+
int DB_CountTradesSince(const int db, const datetime fromTime)
  {
   if(db == INVALID_HANDLE) return 0;
   int stmt = DatabasePrepare(db,
      "SELECT COUNT(*) FROM trades WHERE open_time >= ?");
   if(stmt == INVALID_HANDLE) return 0;
   DatabaseBind(stmt, 0, TimeToString(fromTime, TIME_DATE|TIME_MINUTES|TIME_SECONDS));
   int count = 0;
   if(DatabaseRead(stmt))
     {
      double v = 0.0;
      if(DatabaseColumnDouble(stmt, 0, v))
         count = (int)v;
     }
   DatabaseFinalize(stmt);
   return count;
  }

double DB_SumProfitSince(const int db, const datetime fromTime)
  {
   if(db == INVALID_HANDLE) return 0.0;
   int stmt = DatabasePrepare(db,
      "SELECT COALESCE(SUM(profit),0) FROM trades WHERE open_time >= ? AND close_time IS NOT NULL");
   if(stmt == INVALID_HANDLE) return 0.0;
   DatabaseBind(stmt, 0, TimeToString(fromTime, TIME_DATE|TIME_MINUTES|TIME_SECONDS));
   double sum = 0.0;
   if(DatabaseRead(stmt))
     {
      double v = 0.0;
      if(DatabaseColumnDouble(stmt, 0, v))
         sum = v;
     }
   DatabaseFinalize(stmt);
   return sum;
  }

#endif // __SWINGSR_DATABASE_MQH__
