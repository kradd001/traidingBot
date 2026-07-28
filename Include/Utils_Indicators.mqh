//+------------------------------------------------------------------+
//|                                             Utils_Indicators.mqh |
//+------------------------------------------------------------------+
#property copyright "Tu Nombre"
#property strict

class CIndicatorEngine {
private:
    int handleRSI;
    int handleMFI;
    double bufferRSI[];
    double bufferMFI[];

public:
    // Inicialización centralizada de indicadores
    bool Init(int periodoRSI, int periodoMFI) {
        handleRSI = iRSI(Symbol(), PERIOD_CURRENT, periodoRSI, PRICE_CLOSE);
        handleMFI = iMFI(Symbol(), PERIOD_CURRENT, periodoMFI, VOLUME_TICK);

        if(handleRSI == INVALID_HANDLE || handleMFI == INVALID_HANDLE) return false;
        
        ArraySetAsSeries(bufferRSI, true);
        ArraySetAsSeries(bufferMFI, true);
        return true;
    }

    // Libera memoria (se llama en OnDeinit)
    void Release() {
        IndicatorRelease(handleRSI);
        IndicatorRelease(handleMFI);
    }

    // Lee los últimos N valores de forma segura (0 = actual en formación, 1 = vela cerrada)
    bool UpdateBuffers(int count = 3) {
        if(CopyBuffer(handleRSI, 0, 0, count, bufferRSI) <= 0) return false;
        if(CopyBuffer(handleMFI, 0, 0, count, bufferMFI) <= 0) return false;
        return true;
    }

    // Obtener valores específicos de la vela cerrada (índice 1)
    double GetClosedRSI() { return bufferRSI[1]; }
    double GetClosedMFI() { return bufferMFI[1]; }
    // Obtener valores específicos de la vela anterior (índice 2)
    double GetPrevClosedRSI() { return bufferRSI[2]; }
    double GetPrevClosedMFI() { return bufferMFI[2]; }
};