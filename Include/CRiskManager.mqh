//+------------------------------------------------------------------+
//|                                                 CRiskManager.mqh |
//|                                  Copyright 2026, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MetaQuotes Ltd."
#property link      "https://www.mql5.com"

#include <Trade\Trade.mqh>
CTrade trade; // Instancia para ejecutar operaciones

void CerrarTodasLasPosiciones()
{
    // Recorrer de atrás hacia adelante para no alterar los índices
    for(int i = PositionsTotal() - 1; i >= 0; i--)
    {
        // Obtener el ticket de la posición
        ulong ticket = PositionGetTicket(i);
        
        if(ticket > 0)
        {
            // Opcional: Validar que la posición sea del símbolo en el que está el bot
            if(PositionGetString(POSITION_SYMBOL) == _Symbol)
            {
                trade.PositionClose(ticket);
            }
        }
    }
}