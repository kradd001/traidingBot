import MetaTrader5 as mt5
import pandas as pd
import numpy as np
import talib
from newsapi import NewsApiClient
from bs4 import BeautifulSoup
import requests

# --- Indicator Parameters ---
PeriodoCorto = 20
PeriodoLargo = 50
RSI_Period = 14
MFI_Period = 14
RSI_Lower = 30.0
RSI_Upper = 70.0
MFI_Lower = 30.0
MFI_Upper = 70.0
RSI_Confirm = 50.0
MFI_Confirm = 50.0
TrendThreshold = 2
StartHour = 6
EndHour = 9
LotSize = 0.1
BB_Period = 20
BB_Deviation = 2.0
UseBBBounce = True
ResLookbackBars = 100
BreakoutLookaheadBars = 5
ResistanceTolMultiplier = 0.001
BreakoutProbThreshold = 60.0
riesgo = 0.02
Expert_MagicNumber = 1364
ADXPeriod = 14
ADXThreshold = 25.0
emaShortPeriod = 10
emaLongPeriod = 50

def calculate_indicators(df):
    """
    Calculates the required technical indicators.
    Args:
        df (pd.DataFrame): DataFrame containing OHLCV data.
    Returns:
        pd.DataFrame: DataFrame with added indicator columns.
    """
    df['RSI'] = talib.RSI(df['close'], timeperiod=RSI_Period)
    df['MFI'] = talib.MFI(df['high'], df['low'], df['close'], df['tick_volume'], timeperiod=MFI_Period)
    df['BB_upper'], df['BB_middle'], df['BB_lower'] = talib.BBANDS(df['close'], timeperiod=BB_Period, nbdevup=BB_Deviation, nbdevdn=BB_Deviation)
    df['ATR'] = talib.ATR(df['high'], df['low'], df['close'], timeperiod=14)
    df['EMA_short'] = talib.EMA(df['close'], timeperiod=emaShortPeriod)
    df['EMA_long'] = talib.EMA(df['close'], timeperiod=emaLongPeriod)
    df['ADX'] = talib.ADX(df['high'], df['low'], df['close'], timeperiod=ADXPeriod)
    return df

def cargar_preset(symbol):
    """
    Carga los parámetros preestablecidos según el símbolo.
    Args:
        symbol (str): Símbolo del par de divisas.
    """
    global PeriodoCorto, PeriodoLargo, RSI_Period, MFI_Period, RSI_Lower, RSI_Upper, MFI_Lower, MFI_Upper, RSI_Confirm, MFI_Confirm, TrendThreshold, StartHour, EndHour, LotSize, BB_Period, BB_Deviation, UseBBBounce, ResLookbackBars, BreakoutLookaheadBars, ResistanceTolMultiplier, BreakoutProbThreshold, riesgo, ADXPeriod, ADXThreshold, emaShortPeriod, emaLongPeriod

    if symbol in ("EURUSD", "USDJPY", "GBPUSD"):  # Scalping (EURUSD)
        PeriodoCorto = 9
        PeriodoLargo = 21
        RSI_Period = 7
        MFI_Period = 7
        RSI_Lower = 25.0
        RSI_Upper = 75.0
        MFI_Lower = 25.0
        MFI_Upper = 75.0
        RSI_Confirm = 50.0
        MFI_Confirm = 50.0
        TrendThreshold = 1
        StartHour = 2
        EndHour = 10
        LotSize = 0.05
        BB_Period = 14
        BB_Deviation = 2.0
        UseBBBounce = True
        ResLookbackBars = 50
        BreakoutLookaheadBars = 3
        ResistanceTolMultiplier = 0.001
        BreakoutProbThreshold = 70.0
        riesgo = 0.01
        ADXPeriod = 14
        ADXThreshold = 20.0
        emaShortPeriod = 5
        emaLongPeriod = 21
    elif symbol in ("GBPJPY", "EURJPY", "USDCAD"):  # Intradía (GBPJPY
        PeriodoCorto = 20
        PeriodoLargo = 50
        RSI_Period = 14
        MFI_Period = 14
        RSI_Lower = 30.0
        RSI_Upper = 70.0
        MFI_Lower = 30.0
        MFI_Upper = 70.0
        RSI_Confirm = 50.0
        MFI_Confirm = 50.0
        TrendThreshold = 2
        StartHour = 6
        EndHour = 18
        LotSize = 0.10
        BB_Period = 20
        BB_Deviation = 2.0
        UseBBBounce = True
        ResLookbackBars = 100
        BreakoutLookaheadBars = 5
        ResistanceTolMultiplier = 0.001
        BreakoutProbThreshold = 60.0
        riesgo = 0.02
        ADXPeriod = 14
        ADXThreshold = 25.0
        emaShortPeriod = 10
        emaLongPeriod = 50
    elif symbol in ("XAUUSD", "BTCUSD", "NAS100"):  # Swing Trading (XAUUSD
        PeriodoCorto = 20
        PeriodoLargo = 100
        RSI_Period = 14
        MFI_Period = 14
        RSI_Lower = 35.0
        RSI_Upper = 65.0
        MFI_Lower = 35.0
        MFI_Upper = 65.0
        RSI_Confirm = 50.0
        MFI_Confirm = 50.0
        TrendThreshold = 3
        StartHour = 0
        EndHour = 23
        LotSize = 0.20
        BB_Period = 20
        BB_Deviation = 2.5
        UseBBBounce = True
        ResLookbackBars = 200
        BreakoutLookaheadBars = 7
        ResistanceTolMultiplier = 0.002
        BreakoutProbThreshold = 55.0
        riesgo = 0.03
        ADXPeriod = 14
        ADXThreshold = 30.0
        emaShortPeriod = 10
        emaLongPeriod = 50
    else:
        print("⚠️ Símbolo no reconocido:", symbol)

# --- MT5 Connection and Data Retrieval ---
def initialize_mt5():
    """
    Initializes the MetaTrader 5 connection.
    Returns:
        bool: True if initialization was successful, False otherwise.
    """
    account = "592434575"
    password = "!BldEYC440"
    server = "FxPro-MT5 Demo"

    if not mt5.initialize():
        print("initialize() failed, error code =", mt5.last_error())
        return False

    authorized = mt5.login(int(account), password, server)
    if authorized:
        print("Conectado a la cuenta de MetaTrader 5")
    else:
        print("Error al conectar a la cuenta, código de error =", mt5.last_error())
        return False
    return True

def get_historical_data(symbol, timeframe, num_bars):
    """
    Retrieves historical data from MetaTrader 5.
    Args:
        symbol (str): Symbol of the currency pair.
        timeframe (int): Timeframe for the data.
        num_bars (int): Number of bars to retrieve.
    Returns:
        pd.DataFrame: DataFrame containing historical data.
    """
    tick = mt5.symbol_info_tick(symbol)
    print("Tick object:", tick)
    df = pd.DataFrame([{'time': pd.to_datetime(tick.time, unit='s'), 'open': tick.bid, 'high': tick.bid, 'low': tick.bid, 'close': tick.bid, 'tick_volume': 1, 'spread': tick.ask - tick.bid, 'real_volume': 1}])
    print("Column names:", df.columns)
    return df

# --- Trend Calculation ---
def get_ema(symbol, timeframe, period):
    """
    Calculates the EMA for a given symbol and timeframe.
    Args:
        symbol (str): Symbol of the currency pair.
        timeframe (int): Timeframe for the EMA.
        period (int): Period for the EMA.
    Returns:
        float: EMA value.
    """
    rates = mt5.copy_rates_from_pos(symbol, timeframe, 0, 1)
    if rates is None or len(rates) == 0:
        return None
    df = pd.DataFrame(rates)
    df['time'] = pd.to_datetime(df['time'], unit='s')
    df['EMA'] = talib.EMA(df['close'], timeperiod=period)
    return df['EMA'].iloc[-1]

def calculate_trend(symbol, timeframe, ps, pl):
    """
    Calculates the trend based on EMA values.
    Args:
        symbol (str): Symbol of the currency pair.
        timeframe (int): Timeframe for the trend calculation.
        ps (int): Short EMA period.
        pl (int): Long EMA period.
    Returns:
        int: +1 for uptrend, -1 for downtrend, 0 for no trend.
    """
    s = get_ema(symbol, timeframe, ps)
    l = get_ema(symbol, timeframe, pl)
    if s is None or l is None:
        return 0
    price = mt5.symbol_info_tick(symbol).bid
    if s > l and price > s:
        return +1
    if s < l and price < s:
        return -1
    return 0

# --- Resistance Level Calculation ---
def get_resistance_level(symbol, timeframe, lookback):
    """
    Calculates the resistance level based on the highest high in the last N bars.
    Args:
        symbol (str): Symbol of the currency pair.
        timeframe (int): Timeframe for the resistance calculation.
        lookback (int): Number of bars to look back.
    Returns:
        float: Resistance level.
    """
    rates = mt5.copy_rates_from_pos(symbol, timeframe, 0, lookback)
    if rates is None or len(rates) == 0:
        return None
    df = pd.DataFrame(rates)
    df['time'] = pd.to_datetime(df['time'], unit='s')
    high = df['high'].max()
    return high

def calculate_breakout_prob(symbol, timeframe, res_level, lookback, ahead):
    """
    Calculates the breakout probability.
    Args:
        symbol (str): Symbol of the currency pair.
        timeframe (int): Timeframe for the breakout calculation.
        res_level (float): Resistance level.
        lookback (int): Number of bars to look back.
        ahead (int): Number of bars to look ahead.
    Returns:
        float: Breakout probability.
    """
    touches = 0
    breakouts = 0
    rates = mt5.copy_rates_from_pos(symbol, timeframe, 0, lookback + ahead)
    if rates is None or len(rates) == 0:
        return 0.0
    df = pd.DataFrame(rates)
    df['time'] = pd.to_datetime(df['time'], unit='s')
    for i in range(1, lookback + 1):
        h = df['high'].iloc[-i]
        if abs(h - res_level) <= res_level * ResistanceTolMultiplier:
            touches += 1
            for j in range(1, ahead + 1):
                if df['high'].iloc[-i - j] > res_level:
                    breakouts += 1
                    break
    return (breakouts / touches * 100.0) if touches > 0 else 0.0

def check_bb_bounce(df):
    """
    Checks for Bollinger Band bounces.
    Args:
        df (pd.DataFrame): DataFrame containing OHLCV data and Bollinger Bands.
    Returns:
        tuple: (buy_bounce, sell_bounce)
    """
    buy_bounce = False
    sell_bounce = False

    lower_prev = df['BB_lower'].iloc[-2]
    upper_prev = df['BB_upper'].iloc[-2]
    lower_curr = df['BB_lower'].iloc[-1]
    upper_curr = df['BB_upper'].iloc[-1]

    high_prev = df['high'].iloc[-2]
    low_prev = df['low'].iloc[-2]
    high_curr = df['high'].iloc[-1]
    low_curr = df['low'].iloc[-1]

    buy_bounce = (low_prev < lower_prev and low_curr > lower_curr)
    sell_bounce = (high_prev > upper_prev and high_curr < upper_curr)

    return buy_bounce, sell_bounce

# --- Trading Functions ---
def ejecutar_operacion(symbol, tipo_operacion, riesgo=0.02):
    """
    Ejecuta una operación de compra o venta.
    Args:
        symbol (str): Símbolo del par de divisas.
        tipo_operacion (int): Tipo de operación (mt5.ORDER_TYPE_BUY or mt5.ORDER_TYPE_SELL).
        riesgo (float): Porcentaje del balance a arriesgar (default: 0.02).
    """
    # 1) Definimos los montos objetivo en USD
    #riskUSD = 10.0  # Pérdida máxima
    #profitUSD = 50.0  # Ganancia deseada

    # Obtener información sobre el volumen mínimo, máximo y paso
    symbol_info = mt5.symbol_info(symbol)
    if symbol_info is None:
        print(f"No se pudo obtener información para el símbolo {symbol}")
        return

    volumen_min = symbol_info.volume_min
    volumen_max = symbol_info.volume_max
    volumen_step = symbol_info.volume_step
    digits = symbol_info.digits

    # Parámetros de la operación
    pip_value = mt5.symbol_info_tick(symbol).trade_tick_value
    precio_actual = mt5.symbol_info_tick(symbol).bid
    stoploss = 0.0
    takeprofit = 0.0
    volumen = 0.0

    # Calcular stop loss y take profit
    if tipo_operacion == mt5.ORDER_TYPE_BUY:
        stoploss = round(precio_actual - (precio_actual * 0.001), digits)  # 0.1% debajo del precio
        takeprofit = round(precio_actual + (precio_actual * 0.003), digits)  # 0.3% sobre el precio
    elif tipo_operacion == mt5.ORDER_TYPE_SELL:
        stoploss = round(precio_actual + (precio_actual * 0.001), digits)  # 0.1% sobre el precio
        takeprofit = round(precio_actual - (precio_actual * 0.003), digits)  # 0.3% debajo del precio

    # Calcular el volumen (lote) basado en el riesgo y tamaño de cuenta
    dif4dec = abs(stoploss - precio_actual) * 10000  # Diferencia en pips
    perdida_lote = dif4dec * pip_value  # Pérdida en términos monetarios por lote
    balance = mt5.account_info().balance  # Balance de la cuenta
    a_arriesgar = balance * riesgo  # Cantidad a arriesgar
    volumen = a_arriesgar / perdida_lote  # Volumen calculado

    # Ajustar el volumen al paso más cercano y asegurarse de que esté dentro del rango permitido
    volumen = max(volumen_min, min(volumen, volumen_max))  # Asegurarse de que esté dentro de los límites
    volumen = round(volumen / volumen_step) * volumen_step  # Redondear al paso más cercano

    # Imprimir el volumen ajustado
    print("Volumen ajustado:", volumen)

    request = {
        "action": mt5.TRADE_ACTION_DEAL,
        "symbol": symbol,
        "volume": volumen,
        "type": tipo_operacion,
        "price": precio_actual,
        "sl": stoploss,
        "tp": takeprofit,
        "deviation": 3,
        "magic": Expert_MagicNumber,
        "comment": "Python automatic trade",
        "type_time": mt5.ORDER_TIME_GTC,
        "type_filling": mt5.ORDER_FILLING_IOC,
    }

    # Enviar la orden y manejar el error si ocurre
    result = mt5.order_send(request)
    if result is None or result.retcode != mt5.TRADE_RETCODE_DONE:
        print("Error al enviar la orden:", result)
    else:
        print("Orden ejecutada:", "Compra" if tipo_operacion == mt5.ORDER_TYPE_BUY else "Venta", "en", symbol)

    # Imprimir el resultado de la solicitud
    print("Resultado de la solicitud:", result)

# --- Main Trading Logic ---
def process_signals(symbol):
    """
    Processes trading signals and executes trades.
    Args:
        symbol (str): Symbol of the currency pair.
    """
    # 1) Condiciones operativas
    account_info = mt5.account_info()
    if account_info is None:
        print("Failed to retrieve account information.")
        return

    sin_posiciones = (mt5.positions_total() == 0)
    balance_ok = (account_info.balance > 0)

    if sin_posiciones and balance_ok:
        # 2) Volatilidad y volumen
        df = get_historical_data(symbol, mt5.TIMEFRAME_M5, 200)
        if df is None or df.empty:
            print("No historical data available.")
            return
        df = calculate_indicators(df)
        atr = df['ATR'].iloc[-1]
        mfi_now = df['MFI'].iloc[-1]
        atr_ok = (atr != np.nan and atr <= 0.005)
        mfi_ok = (mfi_now != np.nan)

        if atr_ok and mfi_ok:
            # 3) Fuerza de tendencia
            adx = df['ADX'].iloc[-1]
            adx_ok = (adx != np.nan and adx >= ADXThreshold)

            if adx_ok:
                # 4) Dirección de tendencia
                timeframes = [mt5.TIMEFRAME_M30, mt5.TIMEFRAME_H4, mt5.TIMEFRAME_D1, mt5.TIMEFRAME_M5]
                total_trend = 0
                for timeframe in timeframes:
                    total_trend += calculate_trend(symbol, timeframe, PeriodoCorto, PeriodoLargo)

                bull_trend = total_trend >= 2
                bear_trend = total_trend <= -2

                print("total_trend:", total_trend)

                if bull_trend or bear_trend:
                    # 5) Confirmación direccional: EMAs
                    ema_s = df['EMA_short'].iloc[-1]
                    ema_l = df['EMA_long'].iloc[-1]
                    ema_ok = (ema_s != np.nan and ema_l != np.nan)
                    ema_bull = (ema_s > ema_l)

                    if ema_ok:
                        # 6) Osciladores
                        rsi = df['RSI'].iloc[-1]
                        mfi_now = df['MFI'].iloc[-1]
                        rsi_ok = (rsi != np.nan)

                        buy_signal = False
                        sell_signal = False

                        if rsi_ok:
                            if bull_trend:
                                sell_signal = (rsi >= RSI_Upper or mfi_now >= MFI_Upper)
                            elif bear_trend:
                                buy_signal = (rsi <= RSI_Lower or mfi_now <= MFI_Lower)

                            # 7) Rebote técnico
                            buy_bounce = False
                            sell_bounce = False
                            bb_ok = UseBBBounce and check_bb_bounce(df)

                            # 8) Contexto histórico
                            resistance = get_resistance_level(symbol, mt5.TIMEFRAME_M5, ResLookbackBars)
                            if resistance is None:
                                return
                            tol = resistance * ResistanceTolMultiplier
                            price = mt5.symbol_info_tick(symbol).bid
                            near_res = abs(price - resistance) <= tol
                            prob = calculate_breakout_prob(symbol, mt5.TIMEFRAME_M5, resistance, ResLookbackBars, BreakoutLookaheadBars)
                            breakout = (prob >= BreakoutProbThreshold)

                            # 9) Decisión final
                            news_sentiment = analyze_news_sentiment(symbol)
                            features = engineer_features(df)
                            ai_probability = validate_with_ai(features)

                            print(f"News Sentiment: {news_sentiment}, AI Probability: {ai_probability}")

                            if not bb_ok and not breakout:
                                if buy_signal and buy_bounce and ai_probability > 0.7:
                                    ejecutar_operacion(symbol, mt5.ORDER_TYPE_BUY)
                                elif sell_signal and sell_bounce and ai_probability > 0.7:
                                    ejecutar_operacion(symbol, mt5.ORDER_TYPE_SELL)
                            elif bb_ok:
                                if buy_signal and ai_probability > 0.7:
                                    ejecutar_operacion(symbol, mt5.ORDER_TYPE_BUY)
                                elif sell_signal and ai_probability > 0.7:
                                    ejecutar_operacion(symbol, mt5.ORDER_TYPE_SELL)
    else:
        print("No se cumplen las condiciones operativas")

# --- News Sentiment Analysis (Example) ---
news_analysis_enabled = False

def analyze_news_sentiment(symbol):
    """
    Analiza el sentimiento de las noticias relacionadas con un símbolo.
    Args:
        symbol (str): Símbolo del par de divisas.
    Returns:
        float: Sentimiento promedio de las noticias (entre -1 y 1).
    """
    if not news_analysis_enabled:
        return 0.0

    # Replace with your News API key
    newsapi = NewsApiClient(api_key='YOUR_NEWS_API_KEY')
    try:
        top_headlines = newsapi.get_top_headlines(q=symbol, language='en')
        articles = top_headlines['articles']
        if not articles:
            return 0.0

        total_sentiment = 0.0
        for article in articles:
            try:
                response = requests.get(article['url'])
                soup = BeautifulSoup(response.content, 'html.parser')
                text = soup.get_text()
                # Implement your sentiment analysis logic here (e.g., using NLTK or TextBlob)
                sentiment = 0.0  # Placeholder
                total_sentiment += sentiment
            except:
                pass

        return total_sentiment / len(articles) if articles else 0.0
    except Exception as e:
        print(f"Error fetching news: {e}")
        return 0.0

# --- AI-Based Validation (Placeholder) ---
def engineer_features(df):
    """
    Engineers features from the real-time data for the AI model.
    Args:
        df (pd.DataFrame): DataFrame containing OHLCV data.
    Returns:
        dict: Dictionary of features.
    """
    features = {
        'RSI': df['RSI'].iloc[-1],
        'MFI': df['MFI'].iloc[-1]
    }
    return features

import joblib

def validate_with_ai(features):
    """
    Valida la señal de trading utilizando un modelo de IA.
    Args:
        features (dict): Diccionario de características.
    Returns:
        float: Probabilidad de éxito de la operación (entre 0 y 1).
    """
    try:
        # Load the trained model
        model = joblib.load('trading_model.pkl')

        # Create a DataFrame from the features
        feature_df = pd.DataFrame([features])

        # Make a prediction
        probability = model.predict_proba(feature_df)[:, 1][0]  # Probability of class 1

        return probability
    except Exception as e:
        print(f"Error validating with AI: {e}")
        return 0.5

# --- Main Function ---
def main():
    """
    Main function to run the trading system.
    """
    symbol = "EURUSD"  # Focus on EUR/USD
    timeframe = mt5.TIMEFRAME_M5
    num_bars = 200

    # Initialize MetaTrader 5
    if not initialize_mt5():
        return

    # Cargar preset
    cargar_preset(symbol)

    # Get historical data
    df = get_historical_data(symbol, timeframe, num_bars)
    if df is None or df.empty:
        print("No historical data available.")
        mt5.shutdown()
        return

    # Calculate indicators
    df = calculate_indicators(df)

    # Process trading signals
    process_signals(symbol)

    # Shutdown MetaTrader 5
    mt5.shutdown()

def run_trading_system():
    """
    Runs the trading system in an event-driven manner.
    """
    symbol = "EURUSD"  # Focus on EUR/USD
    timeframe = mt5.TIMEFRAME_M5
    num_bars = 200

    # Initialize MetaTrader 5
    if not initialize_mt5():
        return

    # Cargar preset
    cargar_preset(symbol)

    while True:
        # Get historical data
        df = get_historical_data(symbol, timeframe, num_bars)
        if df is None or df.empty:
            print("No historical data available.")
            mt5.shutdown()
            return

        # Calculate indicators
        df = calculate_indicators(df)

        # Process trading signals
        process_signals(symbol)

        # Wait for a short period before the next iteration
        time.sleep(60)  # Check every 60 seconds

def backtest_trading_system(historical_data_file):
    """
    Backtests the trading system on historical data.
    Args:
        historical_data_file (str): Path to the CSV file containing historical data.
    """
    # Load historical data from CSV file
    try:
        df = pd.read_csv(historical_data_file)
    except FileNotFoundError:
        print(f"Error: Historical data file not found: {historical_data_file}")
        return

    # Ensure required columns are present
    required_columns = ['time', 'open', 'high', 'low', 'close', 'tick_volume']
    if not all(col in df.columns for col in required_columns):
        print(f"Error: Historical data file is missing required columns. Required: {required_columns}")
        return

    # Convert 'time' column to datetime objects
    df['time'] = pd.to_datetime(df['time'])

    # Calculate indicators
    df = calculate_indicators(df)

    # Simulate trading decisions based on historical data
    # Implement your backtesting logic here
    # This is a placeholder, replace with your backtesting logic
    print("Backtesting the trading system...")

if __name__ == "__main__":
    import time
    #run_trading_system()
    backtest_trading_system('historical_data.csv')
