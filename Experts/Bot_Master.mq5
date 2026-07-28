//+------------------------------------------------------------------+
//|                                                   Bot_Master.mq5 |
//+------------------------------------------------------------------+
#property copyright "Miguel Angel Vargas Cruz"
#property strict
// --- Inclusión del Framework Modular ---¿
#include <EAUtils.mqh>
#include <Utils_Risk.mqh>
#include <Utils_Indicators.mqh>
#include <CRiskManager.mqh>
// --- Inputs del Usuario ---
input group "Estrategia Base"
input int Inp_RSIPeriod = 14;
input int Inp_MFIPeriod = 14;
input double Inp_LowerZone = 20.0;
input double Inp_UpperZone = 80.0;
input group "Control de Ejecución"
input bool UsarRiesgoPropio = false; // true = Tu modelo %; false = EAUtils Nativo
input group "Filtro de Horario (Hora Servidor)"
input bool   UsarFiltroHorario = false; // Activar o desactivar filtro
input int    HoraInicio = 14; // 14:00 Servidor (~06:00 AM Colombia en FxPro GMT+3)
input int    HoraFin = 18;    // 18:00 Servidor (~10:00 AM Colombia)
// --- Instancias Globales ---
GerEA ea; // La clase del repositorio
CRiskManager rm; // Tu clase de riesgo
CIndicatorEngine ie; // Tu motor de indicadores
datetime lastCandle;
//+------------------------------------------------------------------+
//| Función de Log Externo                                           |
//+------------------------------------------------------------------+
void EscribirLog(string mensaje)
  {
   string nombreArchivo = "MasterBot_" + TimeToString(TimeCurrent(), TIME_DATE) + ".txt";
   StringReplace(nombreArchivo, ".", "_");
// AÑADIDO: FILE_COMMON para que lo guarde en la carpeta global
   int handle = FileOpen(nombreArchivo, FILE_TXT | FILE_READ | FILE_WRITE | FILE_SHARE_READ | FILE_COMMON);
   if(handle != INVALID_HANDLE)
     {
      FileSeek(handle, 0, SEEK_END);
      string linea = TimeToString(TimeCurrent(), TIME_SECONDS) + " | " + mensaje + "\n";
      FileWrite(handle, linea);
      FileClose(handle);
     }
   else
     {
      Print("Error Log: ", GetLastError());
     }
  }
//+------------------------------------------------------------------+
//| OnInit                                                           |
//+------------------------------------------------------------------+
int OnInit()
  {
   ea.Init();
   ea.SetMagic(9999);
   ea.grid = false;
   ea.riskMode = RISK_BALANCE;
   if(!ie.Init(Inp_RSIPeriod, Inp_MFIPeriod))
     {
      Print("Error inicializando indicadores.");
      return INIT_FAILED;
     }
   EscribirLog("=== INICIO DEL BOT ===");
   EscribirLog("Balance Inicial: " + DoubleToString(AccountInfoDouble(ACCOUNT_BALANCE), 2));
   return INIT_SUCCEEDED;
  }
void OnDeinit(const int reason)
  {
   ie.Release();
   EscribirLog("=== FIN DEL BOT (Razón: " + IntegerToString(reason) + ") ===");
  }
//+------------------------------------------------------------------+
//| OnTick                                                           |
//+------------------------------------------------------------------+
void OnTick()
  {
   MqlDateTime horaActual;
   TimeCurrent(horaActual);
   if(horaActual.hour >= HoraFin)
     {
      // 1. Cerramos todo lo que esté abierto
      if(PositionsTotal() > 0)
        {
         CerrarTodasLasPosiciones();
         Print("Operaciones cerradas por límite de horario.");
        }
      // 2. Usamos 'return' para evitar que el bot siga ejecutando la lógica de entrada hoy
      return;
     }
   datetime currentTime = iTime(Symbol(), PERIOD_CURRENT, 0);
   if(lastCandle != currentTime)
     {
      lastCandle = currentTime;
      // 1. Regla de 1 Bala
      if(PositionsTotal() > 0)
         return;
      // 2. Filtro Horario
      if(UsarFiltroHorario)
        {
         MqlDateTime dt;
         TimeToStruct(TimeCurrent(), dt);
         if(dt.hour < HoraInicio || dt.hour >= HoraFin)
           {
            return; // Fuera de horario, no evaluamos mercado
           }
        }
      // 3. Actualizar Indicadores
      if(!ie.UpdateBuffers())
         return;
         
      // 4. Lógica de Entrada
      if(SeñalCompra())
        {
         EscribirLog("SEÑAL COMPRA DETECTADA. RSI: " + DoubleToString(ie.GetClosedRSI(), 2) + " MFI: " + DoubleToString(ie.GetClosedMFI(),2));
         ProcesarEntrada(ORDER_TYPE_BUY);
        }
      else
         if(SeñalVenta())
           {
            EscribirLog("SEÑAL VENTA DETECTADA. RSI: " + DoubleToString(ie.GetClosedRSI(), 2) + " MFI: " + DoubleToString(ie.GetClosedMFI(),2));
            ProcesarEntrada(ORDER_TYPE_SELL);
           }
     }
  }
// -------------------------------------------------------------------------
// LÓGICA DE SEÑALES
// -------------------------------------------------------------------------
bool SeñalCompra()
  {
   return (ie.GetPrevClosedRSI() < Inp_LowerZone &&
           ie.GetClosedRSI() > Inp_LowerZone &&
           ie.GetClosedMFI() < 50);
  }
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool SeñalVenta()
  {
   return (ie.GetPrevClosedRSI() > Inp_UpperZone &&
           ie.GetClosedRSI() < Inp_UpperZone &&
           ie.GetClosedMFI() > 50);
  }

// -------------------------------------------------------------------------
// EJECUTOR HÍBRIDO (La Bandera en Acción)
// -------------------------------------------------------------------------
void ProcesarEntrada(int tipoOperacion)
  {

   if(UsarRiesgoPropio)
     {
      // --- TU MODELO ---
      rm.EjecutarOperacion(tipoOperacion);
     }
   else
     {
      // --- EL MODELO EAUtils ---
      double in = (tipoOperacion == ORDER_TYPE_BUY) ? Ask() : Bid();
      double sl = 0;
      double tp = 0;
      
      if(tipoOperacion == ORDER_TYPE_BUY)
        {
         ea.BuyOpen(in, sl, tp, true, true);
         EscribirLog("Orden de COMPRA enviada via EAUtils.");
        }
      else
        {
         ea.SellOpen(in, sl, tp, true, true);
         EscribirLog("Orden de VENTA enviada via EAUtils.");
        }
     }
  }
//+------------------------------------------------------------------+
