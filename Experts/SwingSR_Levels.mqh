//+------------------------------------------------------------------+
//|                                              SwingSR_Levels.mqh  |
//|  Deteccion de niveles S/R por swing points para ExpertoSwingSR   |
//|                                                                  |
//|  Corrige el error de los bots viejos (2.0/3.0): la "resistencia" |
//|  NO es el maximo movil de N barras. Aqui:                        |
//|   1. Swing points reales (high/low mayor que K vecinos a cada    |
//|      lado), nunca mirando barras futuras.                        |
//|   2. Zona, no linea: se agrupan swing points cercanos y la zona  |
//|      tiene un semiancho (por defecto 0.25 x ATR D1, min 10 pips).|
//|   3. Toques minimos: nivel operable solo con >= MinTouches       |
//|      barras cuya mecha entra en la zona.                         |
//|   4. Frescura: el ultimo toque no puede ser mas viejo que        |
//|      MaxLevelAgeDays.                                            |
//|  Analisis y codigo educativos; no es asesoria financiera.        |
//+------------------------------------------------------------------+
#ifndef __SWINGSR_LEVELS_MQH__
#define __SWINGSR_LEVELS_MQH__

//--- Un nivel S/R es una ZONA con historial de toques
struct SLevel
  {
   double            price;      // precio medio de la zona
   double            halfWidth;  // semiancho de la zona (mismo para todos)
   int               touches;    // barras cuya mecha entro en la zona
   datetime          lastTouch;  // hora del ultimo toque
   bool              isHigh;     // true = construida con swing highs (resistencia tipica)
   datetime          firstSwing; // hora del primer swing del grupo (antiguedad)
   int               ageBars;    // velas del TF desde el primer swing
   int               groupSize;  // swings agrupados (para promedio real)
  };

//+------------------------------------------------------------------+
//| Construye el mapa de niveles sobre un TF (H4 recomendado)        |
//| Devuelve el numero de niveles operables encontrados.             |
//+------------------------------------------------------------------+
int BuildLevels(const string symbol, const ENUM_TIMEFRAMES timeframe,
                const int lookback, const int swingK, const double zoneHalf,
                const int minTouches, const int maxAgeDays, SLevel &levels[])
  {
   ArrayFree(levels);
   if(lookback <= swingK*2 + 2 || zoneHalf <= 0.0)
      return 0;

   int bars = lookback + swingK + 2;
   double high[], low[];
   datetime time[];
   ArraySetAsSeries(high, true);
   ArraySetAsSeries(low,  true);
   ArraySetAsSeries(time, true);
   //--- v1.1: copiar desde la barra 1 (ultima vela CERRADA). La barra 0 esta
   //--- en formacion: incluirla hacia los toques y lastTouch inestables
   //--- intra-vela (bug 1 de la auditoria).
   if(CopyHigh(symbol, timeframe, 1, bars, high)  < bars) return 0;
   if(CopyLow(symbol, timeframe, 1, bars, low)    < bars) return 0;
   if(CopyTime(symbol, timeframe, 1, bars, time)  < bars) return 0;

   //--- 1) Swing points: estrictamente mayores/menores que K vecinos a cada lado
   double    spPrice[];
   datetime  spTime[];
   bool      spIsHigh[];
   int       spCount = 0;
   for(int i = swingK; i < lookback; i++)          // i+swingK < bars siempre
     {
      bool isSwingHigh = true, isSwingLow = true;
      for(int k = 1; k <= swingK; k++)
        {
         if(high[i] <= high[i-k] || high[i] <= high[i+k]) isSwingHigh = false;
         if(low[i]  >= low[i-k]  || low[i]  >= low[i+k])  isSwingLow  = false;
         if(!isSwingHigh && !isSwingLow) break;
        }
      if(isSwingHigh || isSwingLow)
        {
         ArrayResize(spPrice,  spCount+1);
         ArrayResize(spTime,   spCount+1);
         ArrayResize(spIsHigh, spCount+1);
         spPrice[spCount]  = isSwingHigh ? high[i] : low[i];
         spTime[spCount]   = time[i];
         spIsHigh[spCount] = isSwingHigh;
         spCount++;
        }
     }

   //--- 2) Agrupar swing points cercanos en zonas (mismo tipo)
   //--- v1.1: ordenar los swings por precio ANTES de agrupar. El promedio
   //--- corrido anterior dependia del orden de deteccion y desplazaba las
   //--- zonas hasta ~20 pips (bug 2 de la auditoria). Con los swings
   //--- ordenados, cada grupo es un intervalo contiguo y el precio de la
   //--- zona es el promedio real de sus miembros, independiente del orden.
   if(spCount > 1)
      SortSwingsByPrice(spPrice, spTime, spIsHigh, spCount);

   SLevel raw[];
   int rawCount = 0;
   for(int s = 0; s < spCount; s++)
     {
      int found = -1;
      for(int r = 0; r < rawCount; r++)
        {
         if(raw[r].isHigh == spIsHigh[s] &&
            MathAbs(raw[r].price - spPrice[s]) <= 2.0*zoneHalf)
           {
            found = r;
            break;
           }
        }
      if(found >= 0) // promedio real del grupo (todos los miembros)
        {
         raw[found].price = (raw[found].price * raw[found].groupSize + spPrice[s]) / (raw[found].groupSize + 1.0);
         raw[found].groupSize++;
         if(spTime[s] < raw[found].firstSwing) raw[found].firstSwing = spTime[s];
        }
      else
        {
         ArrayResize(raw, rawCount+1);
         raw[rawCount].price      = spPrice[s];
         raw[rawCount].halfWidth  = zoneHalf;
         raw[rawCount].touches    = 0;
         raw[rawCount].lastTouch  = 0;
         raw[rawCount].isHigh     = spIsHigh[s];
         raw[rawCount].firstSwing = spTime[s];
         raw[rawCount].ageBars    = 0;
         raw[rawCount].groupSize  = 1;
         rawCount++;
        }
     }

   //--- 3) Contar toques (barras cuya mecha entra en la zona) y filtrar
   datetime now = TimeCurrent();
   int result = 0;
   for(int r = 0; r < rawCount; r++)
     {
      int touches = 0;
      datetime lastTouch = 0;
      for(int j = 0; j < lookback; j++)
        {
         if(low[j] <= raw[r].price + zoneHalf && high[j] >= raw[r].price - zoneHalf)
           {
            touches++;
            if(time[j] > lastTouch) lastTouch = time[j];
           }
        }
      raw[r].touches   = touches;
      raw[r].lastTouch = lastTouch;
      //--- v1.1: antiguedad del nivel en velas del TF (desde el primer swing)
      raw[r].ageBars   = (raw[r].firstSwing > 0)
                         ? (int)((time[0] - raw[r].firstSwing) / PeriodSeconds(timeframe))
                         : 0;

      bool enoughTouches = (touches >= minTouches);
      bool fresh         = (lastTouch > 0 && (now - lastTouch) <= (datetime)(maxAgeDays*86400));
      if(enoughTouches && fresh)
        {
         ArrayResize(levels, result+1);
         levels[result] = raw[r];
         result++;
        }
     }
   return result;
  }

//+------------------------------------------------------------------+
//| Ordena los swing points por precio (insercion, listas pequenas)  |
//| Mantiene la correspondencia con sus arrays de tiempo y tipo.     |
//+------------------------------------------------------------------+
void SortSwingsByPrice(double &spPrice[], datetime &spTime[], bool &spIsHigh[], const int count)
  {
   for(int i = 1; i < count; i++)
     {
      double   p = spPrice[i];
      datetime t = spTime[i];
      bool     h = spIsHigh[i];
      int j = i - 1;
      while(j >= 0 && spPrice[j] > p)
        {
         spPrice[j+1]  = spPrice[j];
         spTime[j+1]   = spTime[j];
         spIsHigh[j+1] = spIsHigh[j];
         j--;
        }
      spPrice[j+1]  = p;
      spTime[j+1]   = t;
      spIsHigh[j+1] = h;
     }
  }

//+------------------------------------------------------------------+
//| Nivel mas cercano POR ENCIMA de price (resistencia a considerar) |
//| Devuelve indice o -1.                                            |
//+------------------------------------------------------------------+
int NearestLevelAbove(const SLevel &levels[], const int total, const double price)
  {
   int best = -1;
   double bestDist = DBL_MAX;
   for(int i = 0; i < total; i++)
     {
      double d = levels[i].price - price;
      if(d > 0.0 && d < bestDist)
        {
         bestDist = d;
         best = i;
        }
     }
   return best;
  }

//+------------------------------------------------------------------+
//| Nivel mas cercano POR DEBAJO de price (soporte a considerar)     |
//| Devuelve indice o -1.                                            |
//+------------------------------------------------------------------+
int NearestLevelBelow(const SLevel &levels[], const int total, const double price)
  {
   int best = -1;
   double bestDist = DBL_MAX;
   for(int i = 0; i < total; i++)
     {
      double d = price - levels[i].price;
      if(d > 0.0 && d < bestDist)
        {
         bestDist = d;
         best = i;
        }
     }
   return best;
  }

#endif // __SWINGSR_LEVELS_MQH__
