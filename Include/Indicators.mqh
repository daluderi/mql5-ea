//+------------------------------------------------------------------+
//|                                                   Indicators.mqh |
//|                                    Multi-Indicator Scoring EA    |
//+------------------------------------------------------------------+
#ifndef INDICATORS_MQH
#define INDICATORS_MQH

#include "Constants.mqh"
#include "InputParameters.mqh"
#include "Utils.mqh"

//+------------------------------------------------------------------+
//| Indicator handle storage                                          |
//+------------------------------------------------------------------+
struct IndicatorHandles
{
    int hMA_Fast;
    int hMA_Slow;
    int hRSI;
    int hMACD;
    int hBB;
    int hATR;
};

//+------------------------------------------------------------------+
//| Latest indicator values (read from completed bars)                |
//+------------------------------------------------------------------+
struct IndicatorValues
{
    double maFastCurrent;      // Fast MA at bar [1]
    double maFastPrevious;     // Fast MA at bar [2]
    double maSlowCurrent;      // Slow MA at bar [1]
    double maSlowPrevious;     // Slow MA at bar [2]
    double rsiValue;           // RSI at bar [1]
    double macdMain;           // MACD main at bar [1]
    double macdSignal;         // MACD signal at bar [1]
    double macdMainPrev;       // MACD main at bar [2]
    double macdSignalPrev;     // MACD signal at bar [2]
    double bbUpper;            // BB upper at bar [1]
    double bbLower;            // BB lower at bar [1]
    double bbMiddle;           // BB middle at bar [1]
    double atrValue;           // ATR at bar [1]
    double closeCurrent;       // Close at bar [1]
    double closePrevious;      // Close at bar [2]
};

//+------------------------------------------------------------------+
//| Create all indicator handles                                      |
//| Returns false if any required handle creation fails               |
//+------------------------------------------------------------------+
bool InitIndicators(string symbol, ENUM_TIMEFRAMES timeframe, IndicatorHandles &handles)
{
    //--- Initialize all to invalid
    handles.hMA_Fast  = INVALID_HANDLE;
    handles.hMA_Slow  = INVALID_HANDLE;
    handles.hRSI      = INVALID_HANDLE;
    handles.hMACD     = INVALID_HANDLE;
    handles.hBB       = INVALID_HANDLE;
    handles.hATR      = INVALID_HANDLE;

    //--- ATR is always created (needed for SL/TP even if ATR signal is off)
    handles.hATR = iATR(symbol, timeframe, InpATR_Period);
    if(handles.hATR == INVALID_HANDLE)
    {
        LogError("Failed to create ATR handle");
        return false;
    }

    //--- Moving Averages
    if(InpMA_Enabled == INDICATOR_ENABLED)
    {
        handles.hMA_Fast = iMA(symbol, timeframe, InpMA_FastPeriod, 0, InpMA_Method, InpMA_AppliedPrice);
        handles.hMA_Slow = iMA(symbol, timeframe, InpMA_SlowPeriod, 0, InpMA_Method, InpMA_AppliedPrice);
        if(handles.hMA_Fast == INVALID_HANDLE || handles.hMA_Slow == INVALID_HANDLE)
        {
            LogError("Failed to create MA handles");
            return false;
        }
    }

    //--- RSI
    if(InpRSI_Enabled == INDICATOR_ENABLED)
    {
        handles.hRSI = iRSI(symbol, timeframe, InpRSI_Period, InpRSI_AppliedPrice);
        if(handles.hRSI == INVALID_HANDLE)
        {
            LogError("Failed to create RSI handle");
            return false;
        }
    }

    //--- MACD
    if(InpMACD_Enabled == INDICATOR_ENABLED)
    {
        handles.hMACD = iMACD(symbol, timeframe, InpMACD_FastEMA, InpMACD_SlowEMA, InpMACD_SignalSMA, InpMACD_AppliedPrice);
        if(handles.hMACD == INVALID_HANDLE)
        {
            LogError("Failed to create MACD handle");
            return false;
        }
    }

    //--- Bollinger Bands
    if(InpBB_Enabled == INDICATOR_ENABLED)
    {
        handles.hBB = iBands(symbol, timeframe, InpBB_Period, 0, InpBB_Deviation, InpBB_AppliedPrice);
        if(handles.hBB == INVALID_HANDLE)
        {
            LogError("Failed to create Bollinger Bands handle");
            return false;
        }
    }

    LogInfo("All indicator handles created successfully");
    return true;
}

//+------------------------------------------------------------------+
//| Copy buffer values into IndicatorValues struct                    |
//| Reads from bar [1] and [2] (completed bars only)                 |
//+------------------------------------------------------------------+
bool RefreshIndicatorValues(const IndicatorHandles &handles, IndicatorValues &values)
{
    double buf2[2];  // For reading 2 bars at once

    //--- Close prices
    double closes[2];
    if(CopyClose(_Symbol, InpTimeframe, 1, 2, closes) != 2)
    {
        LogWarning("Failed to copy close prices");
        return false;
    }
    values.closeCurrent  = closes[1];  // bar [1]
    values.closePrevious = closes[0];  // bar [2]

    //--- ATR (always)
    if(CopyBuffer(handles.hATR, 0, 1, 1, buf2) != 1)
    {
        LogWarning("Failed to copy ATR buffer");
        return false;
    }
    values.atrValue = buf2[0];

    //--- Moving Averages
    if(InpMA_Enabled == INDICATOR_ENABLED)
    {
        if(CopyBuffer(handles.hMA_Fast, 0, 1, 2, buf2) != 2)
        {
            LogWarning("Failed to copy fast MA buffer");
            return false;
        }
        values.maFastPrevious = buf2[0];  // bar [2]
        values.maFastCurrent  = buf2[1];  // bar [1]

        if(CopyBuffer(handles.hMA_Slow, 0, 1, 2, buf2) != 2)
        {
            LogWarning("Failed to copy slow MA buffer");
            return false;
        }
        values.maSlowPrevious = buf2[0];
        values.maSlowCurrent  = buf2[1];
    }

    //--- RSI
    if(InpRSI_Enabled == INDICATOR_ENABLED)
    {
        if(CopyBuffer(handles.hRSI, 0, 1, 1, buf2) != 1)
        {
            LogWarning("Failed to copy RSI buffer");
            return false;
        }
        values.rsiValue = buf2[0];
    }

    //--- MACD (buffer 0 = main line, buffer 1 = signal line)
    if(InpMACD_Enabled == INDICATOR_ENABLED)
    {
        if(CopyBuffer(handles.hMACD, 0, 1, 2, buf2) != 2)
        {
            LogWarning("Failed to copy MACD main buffer");
            return false;
        }
        values.macdMainPrev = buf2[0];
        values.macdMain     = buf2[1];

        if(CopyBuffer(handles.hMACD, 1, 1, 2, buf2) != 2)
        {
            LogWarning("Failed to copy MACD signal buffer");
            return false;
        }
        values.macdSignalPrev = buf2[0];
        values.macdSignal     = buf2[1];
    }

    //--- Bollinger Bands (buffer 0 = base, 1 = upper, 2 = lower)
    if(InpBB_Enabled == INDICATOR_ENABLED)
    {
        if(CopyBuffer(handles.hBB, 0, 1, 1, buf2) != 1)
        {
            LogWarning("Failed to copy BB middle buffer");
            return false;
        }
        values.bbMiddle = buf2[0];

        if(CopyBuffer(handles.hBB, 1, 1, 1, buf2) != 1)
        {
            LogWarning("Failed to copy BB upper buffer");
            return false;
        }
        values.bbUpper = buf2[0];

        if(CopyBuffer(handles.hBB, 2, 1, 1, buf2) != 1)
        {
            LogWarning("Failed to copy BB lower buffer");
            return false;
        }
        values.bbLower = buf2[0];
    }

    return true;
}

//+------------------------------------------------------------------+
//| Release all indicator handles                                     |
//+------------------------------------------------------------------+
void DeinitIndicators(IndicatorHandles &handles)
{
    if(handles.hMA_Fast  != INVALID_HANDLE) { IndicatorRelease(handles.hMA_Fast);  handles.hMA_Fast  = INVALID_HANDLE; }
    if(handles.hMA_Slow  != INVALID_HANDLE) { IndicatorRelease(handles.hMA_Slow);  handles.hMA_Slow  = INVALID_HANDLE; }
    if(handles.hRSI      != INVALID_HANDLE) { IndicatorRelease(handles.hRSI);      handles.hRSI      = INVALID_HANDLE; }
    if(handles.hMACD     != INVALID_HANDLE) { IndicatorRelease(handles.hMACD);     handles.hMACD     = INVALID_HANDLE; }
    if(handles.hBB       != INVALID_HANDLE) { IndicatorRelease(handles.hBB);       handles.hBB       = INVALID_HANDLE; }
    if(handles.hATR      != INVALID_HANDLE) { IndicatorRelease(handles.hATR);      handles.hATR      = INVALID_HANDLE; }

    LogInfo("All indicator handles released");
}

#endif
