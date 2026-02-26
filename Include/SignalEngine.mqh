//+------------------------------------------------------------------+
//|                                                 SignalEngine.mqh |
//|                                    Multi-Indicator Scoring EA    |
//+------------------------------------------------------------------+
#ifndef SIGNAL_ENGINE_MQH
#define SIGNAL_ENGINE_MQH

#include "Constants.mqh"
#include "InputParameters.mqh"
#include "Indicators.mqh"
#include "Utils.mqh"

#define MAX_INDICATORS 5

//+------------------------------------------------------------------+
//| Individual indicator score                                        |
//+------------------------------------------------------------------+
struct IndicatorScore
{
    string name;
    int    score;     // +1 buy, -1 sell, 0 neutral
    string reason;
};

//+------------------------------------------------------------------+
//| Combined signal result                                            |
//+------------------------------------------------------------------+
struct SignalResult
{
    ENUM_SIGNAL_TYPE direction;
    int              totalScore;
    int              numActive;
    IndicatorScore   scores[MAX_INDICATORS];
};

//+------------------------------------------------------------------+
//| MA trend scoring                                                  |
//| +1 if fast MA is above slow MA (uptrend)                         |
//| -1 if fast MA is below slow MA (downtrend)                       |
//| Scores continuously based on position, not just on crossover bar  |
//+------------------------------------------------------------------+
int ScoreMA(const IndicatorValues &v, string &reason)
{
    if(v.maFastCurrent > v.maSlowCurrent)
    {
        //--- Detect fresh crossover for richer logging
        bool freshCross = (v.maFastPrevious <= v.maSlowPrevious);
        reason = freshCross ? "Fast MA crossed above Slow MA (fresh)"
                            : "Fast MA above Slow MA (uptrend)";
        return 1;
    }
    if(v.maFastCurrent < v.maSlowCurrent)
    {
        bool freshCross = (v.maFastPrevious >= v.maSlowPrevious);
        reason = freshCross ? "Fast MA crossed below Slow MA (fresh)"
                            : "Fast MA below Slow MA (downtrend)";
        return -1;
    }

    reason = "Fast MA equals Slow MA";
    return 0;
}

//+------------------------------------------------------------------+
//| RSI scoring - two modes                                           |
//| TREND_FOLLOWING : +1 if RSI > 50, -1 if RSI < 50               |
//|   Aligns with MA/MACD: strong uptrend → RSI high → BUY          |
//| MEAN_REVERSION  : +1 if oversold, -1 if overbought              |
//|   Counter-trend: fights MA/MACD, use when threshold = 1          |
//+------------------------------------------------------------------+
int ScoreRSI(const IndicatorValues &v, string &reason)
{
    if(InpRSI_Mode == MODE_TREND_FOLLOWING)
    {
        if(v.rsiValue > InpRSI_MidLevel)
        {
            reason = "RSI bullish (" + DoubleToString(v.rsiValue, 1) + " > " + DoubleToString(InpRSI_MidLevel, 0) + ")";
            return 1;
        }
        if(v.rsiValue < InpRSI_MidLevel)
        {
            reason = "RSI bearish (" + DoubleToString(v.rsiValue, 1) + " < " + DoubleToString(InpRSI_MidLevel, 0) + ")";
            return -1;
        }
        reason = "RSI at midpoint (" + DoubleToString(v.rsiValue, 1) + ")";
        return 0;
    }

    //--- Mean-reversion mode
    if(v.rsiValue < InpRSI_OversoldLevel)
    {
        reason = "RSI oversold (" + DoubleToString(v.rsiValue, 1) + ")";
        return 1;
    }
    if(v.rsiValue > InpRSI_OverboughtLevel)
    {
        reason = "RSI overbought (" + DoubleToString(v.rsiValue, 1) + ")";
        return -1;
    }
    reason = "RSI neutral (" + DoubleToString(v.rsiValue, 1) + ")";
    return 0;
}

//+------------------------------------------------------------------+
//| MACD momentum scoring                                             |
//| +1 if MACD main is above signal line (bullish momentum)          |
//| -1 if MACD main is below signal line (bearish momentum)          |
//| Scores continuously based on position, not just on crossover bar  |
//+------------------------------------------------------------------+
int ScoreMACD(const IndicatorValues &v, string &reason)
{
    if(v.macdMain > v.macdSignal)
    {
        bool freshCross = (v.macdMainPrev <= v.macdSignalPrev);
        reason = freshCross ? "MACD bullish crossover (fresh)"
                            : "MACD above signal (bullish momentum)";
        return 1;
    }
    if(v.macdMain < v.macdSignal)
    {
        bool freshCross = (v.macdMainPrev >= v.macdSignalPrev);
        reason = freshCross ? "MACD bearish crossover (fresh)"
                            : "MACD below signal (bearish momentum)";
        return -1;
    }

    reason = "MACD equals signal";
    return 0;
}

//+------------------------------------------------------------------+
//| Bollinger Bands scoring - two modes                               |
//| TREND_FOLLOWING : +1 if price > BB middle, -1 if price < middle  |
//|   Aligns with MA/MACD: price above basis = uptrend → BUY         |
//| MEAN_REVERSION  : +1 if below lower band, -1 if above upper band |
//|   Counter-trend: fights MA/MACD, use when threshold = 1          |
//+------------------------------------------------------------------+
int ScoreBB(const IndicatorValues &v, string &reason)
{
    if(InpBB_Mode == MODE_TREND_FOLLOWING)
    {
        if(v.closeCurrent > v.bbMiddle)
        {
            reason = "Price above BB middle (bullish)";
            return 1;
        }
        if(v.closeCurrent < v.bbMiddle)
        {
            reason = "Price below BB middle (bearish)";
            return -1;
        }
        reason = "Price at BB middle";
        return 0;
    }

    //--- Mean-reversion mode
    if(v.closeCurrent < v.bbLower)
    {
        reason = "Price below lower BB (oversold)";
        return 1;
    }
    if(v.closeCurrent > v.bbUpper)
    {
        reason = "Price above upper BB (overbought)";
        return -1;
    }
    reason = "Price within BB";
    return 0;
}

//+------------------------------------------------------------------+
//| Evaluate all enabled indicators and produce combined signal       |
//+------------------------------------------------------------------+
SignalResult EvaluateSignals(const IndicatorValues &values)
{
    SignalResult result;
    result.totalScore = 0;
    result.numActive  = 0;
    result.direction  = SIGNAL_NONE;

    int idx = 0;

    //--- Score each enabled indicator
    if(InpMA_Enabled == INDICATOR_ENABLED)
    {
        result.scores[idx].name  = "MA_Cross";
        result.scores[idx].score = ScoreMA(values, result.scores[idx].reason);
        result.totalScore += result.scores[idx].score;
        result.numActive++;
        idx++;
    }

    if(InpRSI_Enabled == INDICATOR_ENABLED)
    {
        result.scores[idx].name  = "RSI";
        result.scores[idx].score = ScoreRSI(values, result.scores[idx].reason);
        result.totalScore += result.scores[idx].score;
        result.numActive++;
        idx++;
    }

    if(InpMACD_Enabled == INDICATOR_ENABLED)
    {
        result.scores[idx].name  = "MACD";
        result.scores[idx].score = ScoreMACD(values, result.scores[idx].reason);
        result.totalScore += result.scores[idx].score;
        result.numActive++;
        idx++;
    }

    if(InpBB_Enabled == INDICATOR_ENABLED)
    {
        result.scores[idx].name  = "BB";
        result.scores[idx].score = ScoreBB(values, result.scores[idx].reason);
        result.totalScore += result.scores[idx].score;
        result.numActive++;
        idx++;
    }

    //--- ATR volatility veto (blocks all trading if volatility too high)
    if(InpATR_Enabled == INDICATOR_ENABLED && values.atrValue > InpATR_HighVolThreshold)
    {
        LogInfo("ATR volatility veto: ATR=" + DoubleToString(values.atrValue, 5));
        result.direction = SIGNAL_NONE;
        return result;
    }

    //--- No enabled indicators
    if(result.numActive == 0)
    {
        result.direction = SIGNAL_NONE;
        return result;
    }

    //--- Unanimity mode: all enabled indicators must agree
    if(InpRequireAllAgree)
    {
        bool allBuy  = true;
        bool allSell = true;
        for(int i = 0; i < idx; i++)
        {
            if(result.scores[i].score <= 0) allBuy  = false;
            if(result.scores[i].score >= 0) allSell = false;
        }
        if(allBuy)       result.direction = SIGNAL_BUY;
        else if(allSell) result.direction = SIGNAL_SELL;
        else             result.direction = SIGNAL_NONE;
        return result;
    }

    //--- Threshold-based decision
    if(result.totalScore >= InpBuyThreshold)
        result.direction = SIGNAL_BUY;
    else if(result.totalScore <= -InpSellThreshold)
        result.direction = SIGNAL_SELL;
    else
        result.direction = SIGNAL_NONE;

    return result;
}

#endif
