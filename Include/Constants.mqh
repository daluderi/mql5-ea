//+------------------------------------------------------------------+
//|                                                    Constants.mqh |
//|                                    Multi-Indicator Scoring EA    |
//+------------------------------------------------------------------+
#ifndef CONSTANTS_MQH
#define CONSTANTS_MQH

#define EA_MAGIC_NUMBER     20260226
#define EA_VERSION          "1.0.0"
#define MAX_SYMBOLS         7

//--- Signal direction
enum ENUM_SIGNAL_TYPE
{
    SIGNAL_BUY   =  1,
    SIGNAL_SELL  = -1,
    SIGNAL_NONE  =  0
};

//--- SL/TP calculation mode
enum ENUM_SLTP_MODE
{
    SLTP_FIXED_PIPS,   // Fixed Pips
    SLTP_ATR_BASED     // ATR-Based Dynamic
};

//--- Indicator toggle
enum ENUM_INDICATOR_TOGGLE
{
    INDICATOR_ENABLED,   // Enabled
    INDICATOR_DISABLED   // Disabled
};

//--- RSI / BB scoring mode
enum ENUM_INDICATOR_MODE
{
    MODE_TREND_FOLLOWING,  // Trend-Following (aligns with MA/MACD)
    MODE_MEAN_REVERSION    // Mean-Reversion  (counter-trend entries)
};

//--- Log severity
enum ENUM_LOG_LEVEL
{
    LOG_DEBUG,
    LOG_INFO,
    LOG_WARNING,
    LOG_ERROR
};

//--- Allowed major pairs
const string AllowedSymbols[MAX_SYMBOLS] =
{
    "EURUSD", "GBPUSD", "USDJPY", "USDCHF", "AUDUSD", "NZDUSD", "USDCAD"
};

#endif
