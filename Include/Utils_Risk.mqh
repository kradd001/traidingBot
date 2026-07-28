//+------------------------------------------------------------------+
//|                                                   Utils_Risk.mqh |
//+------------------------------------------------------------------+
#property copyright "Miguel Angel Vargas Cruz"
#property strict

#include <Trade\Trade.mqh>

class CRiskManager {
public:
    double riesgo;
    ulong  Expert_MagicNumber;
    double balanceBaseFijo; // --- NUEVO: Balance hipotético ---

    // Constructor: Inicializa tus variables base
    CRiskManager() {
        riesgo = 0.02; // Tu riesgo del 2%
        Expert_MagicNumber = 1364; // Tu Magic Number
        balanceBaseFijo = 1000.0; // --- NUEVO: Base de cálculo fija ---
    }

    //+------------------------------------------------------------------+
    //| EjecutarOperacion                                                |
    //+------------------------------------------------------------------+
     void EjecutarOperacion(int tipoOperacion) {
     double volumenMin = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
     double volumenMax = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
     double volumenStep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
     double pip = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);

     // --- CÓDIGO NUEVO SEGURO PARA EXTRAER EL PRECIO ---
     MqlTick tick;
     SymbolInfoTick(_Symbol, tick);
     double precioActual = (tipoOperacion == ORDER_TYPE_BUY) ? tick.ask : tick.bid;

     // Seguro de vida: Si MT5 lanza un 0 por error de carga, abortamos
     if (precioActual <= 0.0) {
         Print("⚠️ Error: El probador devolvió un precio de 0.0. Operación abortada.");
         return; 
     }
     // --------------------------------------------------

     double stoploss = 0.0, takeprofit = 0.0, volumen = 0.0;

     // Calcular stop loss y take profit (0.2% y 0.5%)
     if(tipoOperacion == ORDER_TYPE_BUY) {
         stoploss = NormalizeDouble(precioActual - (precioActual * 0.002), _Digits); 
         takeprofit = NormalizeDouble(precioActual + (precioActual * 0.005), _Digits); 
     } else if(tipoOperacion == ORDER_TYPE_SELL) {
         stoploss = NormalizeDouble(precioActual + (precioActual * 0.002), _Digits); 
         takeprofit = NormalizeDouble(precioActual - (precioActual * 0.005), _Digits); 
     }

     // Calcular pérdida por lote
     double dif4dec = (MathAbs(stoploss - precioActual)) * 10000; 
     double perdidaLote = dif4dec * pip; 
     
     if (perdidaLote == 0) perdidaLote = 0.00001; 
     
     double balanceReal = AccountInfoDouble(ACCOUNT_BALANCE); 
     
     // --- CAMBIO CLAVE: Cálculo de Riesgo Fijo ---
     // Si el balance real es menor al base (1000), usamos el real para protegernos.
     // Si el balance real es mayor (ej. 1500), usamos el base (1000) para no sobre-arriesgar.
     double balanceParaCalcular = MathMin(balanceReal, balanceBaseFijo);
     double aArriesgar = balanceParaCalcular * riesgo; 
     
     volumen = aArriesgar / perdidaLote; 

     // --- BLOQUE DE SEGURIDAD PARA EL MARGEN DEL BROKER ---
     double margenRequeridoPorUnLote;
     if (OrderCalcMargin((ENUM_ORDER_TYPE)tipoOperacion, Symbol(), 1.0, precioActual, margenRequeridoPorUnLote)) {
         if (margenRequeridoPorUnLote > 0) {
             double margenTotalDeLaOperacion = volumen * margenRequeridoPorUnLote;
             double margenLibreDisponible = AccountInfoDouble(ACCOUNT_MARGIN_FREE) * 0.95;
             if(margenTotalDeLaOperacion > margenLibreDisponible) {
                 volumen = margenLibreDisponible / margenRequeridoPorUnLote;
                 Print("⚠️ Límite de broker alcanzado. Volumen reducido a: ", volumen);
             }
         }
     }
     
     // Ajustar el volumen
     volumen = MathMax(volumenMin, MathMin(volumen, volumenMax)); 
     volumen = MathRound(volumen / volumenStep) * volumenStep; 

     MqlTradeRequest request;
     MqlTradeResult result;

     ZeroMemory(request);
     ZeroMemory(result);

     request.action = TRADE_ACTION_DEAL;
     request.symbol = Symbol();
     request.volume = volumen;
     request.price = precioActual;
     request.sl = stoploss;
     request.tp = takeprofit;
     request.deviation = 3;
     request.magic = Expert_MagicNumber;
     request.type_filling = ORDER_FILLING_IOC;
     request.type = (ENUM_ORDER_TYPE)tipoOperacion;  
     request.comment = (tipoOperacion == ORDER_TYPE_BUY) ? "Compra automática" : "Venta automática";

     if(!OrderSend(request, result)) {
         Print("Error al enviar la orden: ", GetLastError());
     } else {
         Print("Orden ejecutada: ", ((tipoOperacion == ORDER_TYPE_BUY) ? "Compra" : "Venta"), " en ", Symbol(), " Lotes: ", volumen);
     }
 }
};
