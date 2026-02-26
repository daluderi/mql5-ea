//+------------------------------------------------------------------+
//|                                            MultiIndicatorEA.mq5  |
//|                                    Multi-Indicator Scoring EA    |
//|                                                                  |
//| Fully automatic Expert Advisor using a multi-indicator scoring   |
//| system. Combines MA crossover, RSI, MACD, Bollinger Bands, and  |
//| ATR volatility filter to generate buy/sell signals.              |
//|                                                                  |
//| Features:                                                        |
//|   - Configurable indicator parameters and enable/disable toggles |
//|   - Threshold-based or unanimity signal mode                     |
//|   - ATR-based or fixed-pip Stop Loss / Take Profit               |
//|   - Trailing stop with configurable distance and step            |
//|   - Risk % lot sizing with daily loss limit                      |
//|   - Max spread filter and trading hours filter                   |
//|   - Major forex pairs validation                                 |
//+------------------------------------------------------------------+
#property copyright   "MultiIndicatorEA"
#property version     "1.00"
#property description "Multi-indicator scoring system for major forex pairs"
#property strict

//+------------------------------------------------------------------+
//| Include modules                                                   |
//+------------------------------------------------------------------+
#include "Include/Constants.mqh"
#include "Include/InputParameters.mqh"
#include "Include/Utils.mqh"
#include "Include/Indicators.mqh"
#include "Include/SignalEngine.mqh"
#include "Include/RiskManager.mqh"
#include "Include/TradeExecution.mqh"

//+------------------------------------------------------------------+
//| Global state                                                      |
//+------------------------------------------------------------------+
IndicatorHandles g_handles;
IndicatorValues  g_values;

//+------------------------------------------------------------------+
//| Expert initialization                                             |
//+------------------------------------------------------------------+
int OnInit()
{
    //--- Validate symbol
    if(!ValidateSymbol(_Symbol))
    {
        LogError("Symbol " + _Symbol + " is not in the allowed major pairs list.");
        return INIT_PARAMETERS_INCORRECT;
    }

    //--- Validate MA parameters
    if(InpMA_Enabled == INDICATOR_ENABLED && InpMA_FastPeriod >= InpMA_SlowPeriod)
    {
        LogError("Fast MA period (" + IntegerToString(InpMA_FastPeriod)
                 + ") must be less than Slow MA period (" + IntegerToString(InpMA_SlowPeriod) + ")");
        return INIT_PARAMETERS_INCORRECT;
    }

    //--- Validate RSI levels
    if(InpRSI_Enabled == INDICATOR_ENABLED && InpRSI_OversoldLevel >= InpRSI_OverboughtLevel)
    {
        LogError("RSI oversold level must be less than overbought level");
        return INIT_PARAMETERS_INCORRECT;
    }

    //--- Validate thresholds
    if(InpBuyThreshold < 1 || InpSellThreshold < 1)
    {
        LogError("Signal thresholds must be at least 1");
        return INIT_PARAMETERS_INCORRECT;
    }

    //--- Validate risk
    if(InpRiskPercent <= 0 || InpRiskPercent > 10)
    {
        LogError("Risk percent must be between 0 and 10");
        return INIT_PARAMETERS_INCORRECT;
    }

    //--- Warn if threshold is unreachable
    int enabledCount = 0;
    if(InpMA_Enabled   == INDICATOR_ENABLED) enabledCount++;
    if(InpRSI_Enabled  == INDICATOR_ENABLED) enabledCount++;
    if(InpMACD_Enabled == INDICATOR_ENABLED) enabledCount++;
    if(InpBB_Enabled   == INDICATOR_ENABLED) enabledCount++;

    if(enabledCount == 0)
    {
        LogError("No directional indicators enabled. Enable at least one.");
        return INIT_PARAMETERS_INCORRECT;
    }

    if(InpBuyThreshold > enabledCount)
    {
        LogWarning("Buy threshold (" + IntegerToString(InpBuyThreshold)
                   + ") exceeds enabled indicators (" + IntegerToString(enabledCount)
                   + "). No buy signals will trigger.");
    }
    if(InpSellThreshold > enabledCount)
    {
        LogWarning("Sell threshold (" + IntegerToString(InpSellThreshold)
                   + ") exceeds enabled indicators (" + IntegerToString(enabledCount)
                   + "). No sell signals will trigger.");
    }

    //--- Initialize indicator handles
    if(!InitIndicators(_Symbol, InpTimeframe, g_handles))
    {
        LogError("Failed to initialize indicators");
        return INIT_FAILED;
    }

    //--- Initialize trade module
    if(!InitTradeModule())
    {
        LogError("Failed to initialize trade module");
        return INIT_FAILED;
    }

    //--- Initialize risk manager
    InitRiskManager();

    //--- Chart info
    Comment("MultiIndicatorEA v" + EA_VERSION + " | " + _Symbol + " | " + EnumToString(InpTimeframe)
            + " | Indicators: " + IntegerToString(enabledCount)
            + " | Risk: " + DoubleToString(InpRiskPercent, 1) + "%");

    LogInfo("=== MultiIndicatorEA v" + EA_VERSION + " initialized ===");
    LogInfo("Symbol: " + _Symbol + " | TF: " + EnumToString(InpTimeframe));
    LogInfo("Enabled indicators: " + IntegerToString(enabledCount)
            + " | Buy threshold: " + IntegerToString(InpBuyThreshold)
            + " | Sell threshold: " + IntegerToString(InpSellThreshold));
    LogInfo("SL/TP mode: " + EnumToString(InpSLTPMode)
            + " | Risk: " + DoubleToString(InpRiskPercent, 1) + "%"
            + " | Max daily loss: " + DoubleToString(InpMaxDailyLossPercent, 1) + "%");

    return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Expert tick handler                                               |
//+------------------------------------------------------------------+
void OnTick()
{
    //--- 1. Update daily loss tracking
    UpdateDailyTracking();

    //--- 2. Friday close
    if(InpCloseOnFriday && IsFridayCloseTime())
    {
        CloseAllPositions();
        return;
    }

    //--- 3. Trailing stop (runs every tick for responsiveness)
    ApplyTrailingStop();

    //--- 4. Only evaluate signals on new bar
    if(!IsNewBar(InpTimeframe))
        return;

    //--- 5. Refresh indicator values
    if(!RefreshIndicatorValues(g_handles, g_values))
    {
        LogWarning("Failed to refresh indicators, skipping bar");
        return;
    }

    //--- 6. Evaluate signals
    SignalResult signal = EvaluateSignals(g_values);

    //--- 7. Log signal breakdown and update chart comment
    string scoreLog = "Signal: score=" + IntegerToString(signal.totalScore)
                      + " dir=" + EnumToString(signal.direction)
                      + " [";
    string breakdown = "";
    for(int i = 0; i < signal.numActive; i++)
    {
        if(i > 0) { scoreLog += ", "; breakdown += "  "; }
        scoreLog   += signal.scores[i].name + "=" + IntegerToString(signal.scores[i].score);
        breakdown  += signal.scores[i].name + ":" + signal.scores[i].reason;
    }
    scoreLog += "]";
    LogInfo(scoreLog);

    //--- Live chart comment (visible at all times on the chart)
    string dirStr = (signal.direction == SIGNAL_BUY)  ? "▲ BUY"  :
                    (signal.direction == SIGNAL_SELL) ? "▼ SELL" : "─ NONE";
    Comment("MultiIndicatorEA v" + EA_VERSION + " | " + _Symbol + " | " + EnumToString(InpTimeframe)
            + "\nSignal: " + dirStr + "  Score: " + IntegerToString(signal.totalScore)
            + " / threshold ±" + IntegerToString(InpBuyThreshold)
            + "\n" + breakdown
            + "\nPositions: " + IntegerToString(CountOpenPositions()) + "/" + IntegerToString(InpMaxOpenPositions)
            + "  Balance: " + DoubleToString(AccountInfoDouble(ACCOUNT_BALANCE), 2)
            + "  Equity: "  + DoubleToString(AccountInfoDouble(ACCOUNT_EQUITY), 2));

    //--- 8. No signal
    if(signal.direction == SIGNAL_NONE)
        return;

    //--- 9. Close opposing positions
    CloseOpposingPositions(signal.direction);

    //--- 10. Pre-trade risk checks
    if(!CanOpenNewTrade())
        return;

    //--- 11. Check for duplicate position
    if(HasOpenPosition(signal.direction))
    {
        LogDebug("Already have position in signal direction");
        return;
    }

    //--- 12. Calculate SL and TP
    double sl = CalculateStopLoss(signal.direction, g_values.atrValue);
    double tp = CalculateTakeProfit(signal.direction, g_values.atrValue);

    //--- 13. Calculate SL distance for lot sizing
    double currentPrice = (signal.direction == SIGNAL_BUY)
                          ? SymbolInfoDouble(_Symbol, SYMBOL_ASK)
                          : SymbolInfoDouble(_Symbol, SYMBOL_BID);
    double slDistancePoints = MathAbs(currentPrice - sl) / SymbolInfoDouble(_Symbol, SYMBOL_POINT);

    //--- 14. Calculate lot size
    double lotSize = CalculateLotSize(slDistancePoints);

    //--- 15. Open position
    string comment = InpEAComment + "|S:" + IntegerToString(signal.totalScore);
    long ticket = OpenPosition(signal.direction, lotSize, sl, tp, comment);

    if(ticket > 0)
    {
        LogInfo(">>> TRADE OPENED: ticket=" + IntegerToString(ticket)
                + " " + (signal.direction == SIGNAL_BUY ? "BUY" : "SELL")
                + " " + DoubleToString(lotSize, 2) + " lots"
                + " SL=" + DoubleToString(sl, (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS))
                + " TP=" + DoubleToString(tp, (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS))
                + " Score=" + IntegerToString(signal.totalScore));
    }
}

//+------------------------------------------------------------------+
//| Expert deinitialization                                           |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
    //--- Release indicator handles
    DeinitIndicators(g_handles);

    //--- Clear chart comment
    Comment("");

    LogInfo("=== MultiIndicatorEA deinitialized. Reason: " + IntegerToString(reason) + " ===");
}
//+------------------------------------------------------------------+
