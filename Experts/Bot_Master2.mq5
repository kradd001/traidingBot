//+------------------------------------------------------------------+
//|                                                   Bot_Master.mq5 |
//+------------------------------------------------------------------+
#property copyright "Miguel Angel Vargas Cruz"
#property strict

// --- Inclusión del Framework Modular ---
#include <EAUtils.mqh>
#include <Trade\Trade.mqh> // REQUERIDO para CerrarTodasLasPosiciones
#include <Utils_Risk.mqh>
#include <Utils_Indicators.mqh>

//+------------------------------------------------------------------+
//| RECURSOS E INDICADORES (De los 5 modelos)                        |
//+------------------------------------------------------------------+
#define PATH_ASF "AtrSlFinder.ex5"
//#resource "\\" + PATH_ASF
#define PATH_NWE "NadarayaWatsonEnvelope.ex5"
//#resource "\\" + PATH_NWE
#define PATH_HA  "Examples\\Heiken_Ashi.ex5"
//#resource "\\" + PATH_HA
#define PATH_CE  "ChandelierExit.ex5"
//#resource "\\" + PATH_CE
#define PATH_ZL  "ZLSMA.ex5"
//#resource "\\" + PATH_ZL
#define PATH_AOS "AndeanOscillator.ex5"
//#resource "\\" + PATH_AOS
#define PATH_DHL "DailyHighLow.ex5"
//#resource "\\" + PATH_DHL

//+------------------------------------------------------------------+
//| INPUTS DEL USUARIO                                               |
//+------------------------------------------------------------------+
input group "=== Configuración de Confluencia ==="
input int    VotosRequeridos = 1; // Mínimo de estrategias que deben coincidir para entrar

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
input group "=== Tu Estrategia Base (Modelo 0) ==="
input int Inp_RSIPeriod = 14;
input int Inp_MFIPeriod = 14;
input double Inp_LowerZone = 20.0;
input double Inp_UpperZone = 80.0;

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
input group "=== Control de Ejecución (Tus Banderas) ==="
input bool UsarRiesgoPropio = true; // true = Tu CRiskManager; false = EAUtils
input bool UsarFiltroHorario = false;
input int  HoraInicio = 14;
input int  HoraFin = 18;

// (Nota: Para mantener el código limpio, he dejado los parámetros de los
// 5 modelos fijos en el código. Si deseas optimizarlos después, los volvemos inputs).

// --- Instancias Globales ---
GerEA ea;
CRiskManager rm;
CIndicatorEngine ie;
CTrade trade; // Instancia de trading para los cierres

datetime lastCandle;

// --- Buffers y Handles de los 5 Modelos ---
int BuffSize = 5, BuffSize_AOS = 352;
// M1: NWE
int h_NWE, h_ASF;
double NWE_Up[], NWE_Dn[], ASF_Up[], ASF_Dn[];
// M2: CE + ZL
int h_HA, h_CE, h_ZL;
double HA_C[], CE_B[], CE_S[], ZL_Val[];
// M3: AOS + DHL
int h_AOS, h_DHL;
double AOS_Bull[], AOS_Bear[], AOS_Signal[], DHL_H[], DHL_L[];
// M4: MACD + STO
int h_M1, h_M2, h_STO;
double M1_Val[], M2_Val[], STO_M[], STO_S[];
// M5: BB + RSI
int h_BB, h_RSI5;
double BB_U[], BB_L[], BB_M[], RSI5_Val[];

//+------------------------------------------------------------------+
//| Función de Log Externo                                           |
//+------------------------------------------------------------------+
void EscribirLog(string mensaje)
  {
   string nombreArchivo = "MasterBot_" + TimeToString(TimeCurrent(), TIME_DATE) + ".txt";
   StringReplace(nombreArchivo, ".", "_");
   int handle = FileOpen(nombreArchivo, FILE_TXT | FILE_READ | FILE_WRITE | FILE_SHARE_READ | FILE_COMMON);
   if(handle != INVALID_HANDLE)
     {
      FileSeek(handle, 0, SEEK_END);
      string linea = TimeToString(TimeCurrent(), TIME_SECONDS) + " | " + mensaje + "\n";
      FileWrite(handle, linea);
      FileClose(handle);
     }
  }

//+------------------------------------------------------------------+
//| Cierre por Horario (Tu requisito original)                       |
//+------------------------------------------------------------------+
void CerrarTodasLasPosiciones()
  {
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket > 0 && PositionGetString(POSITION_SYMBOL) == _Symbol)
        {
         trade.PositionClose(ticket);
        }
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

// 1. Iniciar tu motor base
   if(!ie.Init(Inp_RSIPeriod, Inp_MFIPeriod))
      return INIT_FAILED;

// 2. Iniciar handles de los 5 Modelos de Geraked
   h_NWE  = iCustom(_Symbol, 0, PATH_NWE, 8.0, 3.0, 500);
   h_ASF  = iCustom(_Symbol, 0, PATH_ASF, 14, 0.75);
   h_HA   = iCustom(_Symbol, 0, PATH_HA);
   h_CE   = iCustom(_Symbol, 0, PATH_CE, 1, 0.75);
   h_ZL   = iCustom(_Symbol, 0, PATH_ZL, 50, true);
   h_AOS  = iCustom(_Symbol, 0, PATH_AOS, 50, 9);
   h_DHL  = iCustom(_Symbol, 0, PATH_DHL);
   h_M1   = iMACD(_Symbol, 0, 13, 21, 1, PRICE_CLOSE);
   h_M2   = iMACD(_Symbol, 0, 34, 144, 1, PRICE_CLOSE);
   h_STO  = iStochastic(_Symbol, 0, 7, 3, 3, MODE_SMA, STO_LOWHIGH);
   h_BB   = iBands(_Symbol, 0, 500, 0, 2.0, PRICE_CLOSE);
   h_RSI5 = iRSI(_Symbol, 0, 7, PRICE_CLOSE);
   EscribirLog("=== INICIO DEL BOT HÍBRIDO ===");
   return INIT_SUCCEEDED;
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   ie.Release();
   EscribirLog("=== FIN DEL BOT (Razón: " + IntegerToString(reason) + ") ===");
  }

//+------------------------------------------------------------------+
//| Actualizar TODA la data                                          |
//+------------------------------------------------------------------+
bool ActualizarTodosLosBuffers()
  {
   if(!ie.UpdateBuffers())
      return false; // Tu motor base

// M1
   if(CopyBuffer(h_NWE,0,0,BuffSize,NWE_Up)<=0 || CopyBuffer(h_NWE,1,0,BuffSize,NWE_Dn)<=0)
      return false;
   ArraySetAsSeries(NWE_Up,true);
   ArraySetAsSeries(NWE_Dn,true);

// M2
   if(CopyBuffer(h_HA,3,0,BuffSize,HA_C)<=0 || CopyBuffer(h_CE,0,0,BuffSize,CE_B)<=0 || CopyBuffer(h_ZL,0,0,BuffSize,ZL_Val)<=0)
      return false;
   ArraySetAsSeries(HA_C,true);
   ArraySetAsSeries(CE_B,true);
   ArraySetAsSeries(ZL_Val,true);

// M4
   if(CopyBuffer(h_M1,0,0,BuffSize,M1_Val)<=0 || CopyBuffer(h_M2,0,0,BuffSize,M2_Val)<=0 || CopyBuffer(h_STO,0,0,BuffSize,STO_M)<=0)
      return false;
   ArraySetAsSeries(M1_Val,true);
   ArraySetAsSeries(M2_Val,true);
   ArraySetAsSeries(STO_M,true);

// M5
   if(CopyBuffer(h_BB,0,0,BuffSize,BB_M)<=0 || CopyBuffer(h_BB,2,0,BuffSize,BB_L)<=0 || CopyBuffer(h_RSI5,0,0,BuffSize,RSI5_Val)<=0)
      return false;
   ArraySetAsSeries(BB_M,true);
   ArraySetAsSeries(BB_L,true);
   ArraySetAsSeries(RSI5_Val,true);

   return true;
  }

//+------------------------------------------------------------------+
//| OnTick                                                           |
//+------------------------------------------------------------------+
void OnTick()
  {
   MqlDateTime horaActual;
   TimeCurrent(horaActual);

// Cierre forzado
   if(UsarFiltroHorario && horaActual.hour >= HoraFin)
     {
      if(PositionsTotal() > 0)
        {
         CerrarTodasLasPosiciones();
         EscribirLog("Operaciones cerradas por límite de horario.");
        }
      return;
     }

   datetime currentTime = iTime(Symbol(), PERIOD_CURRENT, 0);
   if(lastCandle != currentTime)
     {
      lastCandle = currentTime;

      if(PositionsTotal() > 0)
         return; // Regla de 1 Bala

      if(UsarFiltroHorario && (horaActual.hour < HoraInicio || horaActual.hour >= HoraFin))
         return;

      if(!ActualizarTodosLosBuffers())
         return;

      // EVALUACIÓN DE CONFLUENCIA
      if(SeñalCompra_Global())
        {
         EscribirLog("CONFLUENCIA ALCANZADA: SEÑAL DE COMPRA.");
         ProcesarEntrada(ORDER_TYPE_BUY);
        }
      else
         if(SeñalVenta_Global())
           {
            EscribirLog("CONFLUENCIA ALCANZADA: SEÑAL DE VENTA.");
            ProcesarEntrada(ORDER_TYPE_SELL);
           }
     }
  }

// -------------------------------------------------------------------------
// LÓGICA DE SEÑALES (SISTEMA DE VOTACIÓN)
// -------------------------------------------------------------------------
bool SeñalCompra_Global()
  {
   int votos = 0;

// Voto Modelo 0 (Tu Base)
   if(ie.GetPrevClosedRSI() < Inp_LowerZone && ie.GetClosedRSI() > Inp_LowerZone && ie.GetClosedMFI() < 50)
      votos++;

// Voto Modelo 1 (Nadaraya)
   if(Close(1) > Open(1) && Ask() < NWE_Dn[1] + 0.5 * (NWE_Up[1] - NWE_Dn[1]))
      votos++;

// Voto Modelo 2 (Chandelier)
   if(CE_B[1] != 0 && HA_C[1] > ZL_Val[1])
      votos++;

// Voto Modelo 4 (MACD)
   if(M2_Val[2] > 0 && M1_Val[2] < 0 && STO_M[2] < 20)
      votos++;

// Voto Modelo 5 (Bollinger)
   if(RSI5_Val[2] < 30 && Close(2) < BB_L[2] && RSI5_Val[1] > 30 && Close(1) > BB_L[1])
      votos++;

   return (votos >= VotosRequeridos);
  }

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool SeñalVenta_Global()
  {
// Para simplificar el ejemplo, aplicamos la inversa lógica de compras
   int votos = 0;

// Tu Base
   if(ie.GetPrevClosedRSI() > Inp_UpperZone && ie.GetClosedRSI() < Inp_UpperZone && ie.GetClosedMFI() > 50)
      votos++;

// Chandelier (M2 Inverso)
   if(CE_B[1] == 0 && HA_C[1] < ZL_Val[1])
      votos++;

// MACD (M4 Inverso)
   if(M2_Val[2] < 0 && M1_Val[2] > 0 && STO_M[2] > 80)
      votos++;

   return (votos >= VotosRequeridos);
  }

// -------------------------------------------------------------------------
// EJECUTOR HÍBRIDO (Tus banderas en Acción)
// -------------------------------------------------------------------------
void ProcesarEntrada(int tipoOperacion)
  {
   if(UsarRiesgoPropio)
     {
      rm.EjecutarOperacion(tipoOperacion);
     }
   else
     {
      double in = (tipoOperacion == ORDER_TYPE_BUY) ? Ask() : Bid();
      if(tipoOperacion == ORDER_TYPE_BUY)
        {
         ea.BuyOpen(in, 0, 0, true, true);
         EscribirLog("Orden COMPRA via EAUtils.");
        }
      else
        {
         ea.SellOpen(in, 0, 0, true, true);
         EscribirLog("Orden VENTA via EAUtils.");
        }
     }
  }
//+------------------------------------------------------------------+
