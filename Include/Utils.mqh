//+------------------------------------------------------------------+
//|                                                        Utils.mqh |
//|                                    Multi-Indicator Scoring EA    |
//+------------------------------------------------------------------+
#ifndef UTILS_MQH
#define UTILS_MQH

#include "Constants.mqh"
#include "InputParameters.mqh"

//+------------------------------------------------------------------+
//| Logging functions                                                 |
//+------------------------------------------------------------------+
void LogMessage(ENUM_LOG_LEVEL level, string message)
{
    string prefix = "";
    switch(level)
    {
        case LOG_DEBUG:   prefix = "[DEBUG] ";   break;
        case LOG_INFO:    prefix = "[INFO] ";    break;
        case LOG_WARNING: prefix = "[WARN] ";    break;
        case LOG_ERROR:   prefix = "[ERROR] ";   break;
    }
    Print(prefix + message);
}

void LogDebug(string message)   { LogMessage(LOG_DEBUG, message);   }
void LogInfo(string message)    { LogMessage(LOG_INFO, message);    }
void LogWarning(string message) { LogMessage(LOG_WARNING, message); }
void LogError(string message)   { LogMessage(LOG_ERROR, message);   }

//+------------------------------------------------------------------+
//| Symbol validation                                                 |
//| Strips broker-specific suffixes and checks against allowed list   |
//+------------------------------------------------------------------+
bool ValidateSymbol(string symbol)
{
    string baseName = symbol;
    StringToUpper(baseName);

    //--- Try stripping common broker suffixes
    string suffixes[] = {".PRO", ".ECN", ".RAW", ".M", "_M", "M", "."};
    for(int s = 0; s < ArraySize(suffixes); s++)
    {
        int suffLen = StringLen(suffixes[s]);
        if(StringLen(baseName) > 6)
        {
            string tail = StringSubstr(baseName, StringLen(baseName) - suffLen);
            if(tail == suffixes[s])
            {
                baseName = StringSubstr(baseName, 0, StringLen(baseName) - suffLen);
                break;
            }
        }
    }

    //--- Check against allowed pairs
    for(int i = 0; i < MAX_SYMBOLS; i++)
    {
        if(baseName == AllowedSymbols[i])
            return true;
    }
    return false;
}

//+------------------------------------------------------------------+
//| Pip calculation utilities                                         |
//| Handles 3/5 digit brokers and JPY pairs                          |
//+------------------------------------------------------------------+
int PipDigits()
{
    int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
    if(digits == 3 || digits == 5)
        return digits - 1;
    return digits;
}

double PipValue()
{
    double point = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
    int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
    if(digits == 3 || digits == 5)
        return point * 10.0;
    return point;
}

double PipsToPoints(double pips)
{
    int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
    if(digits == 3 || digits == 5)
        return pips * 10.0;
    return pips;
}

double PointsToPips(double points)
{
    int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
    if(digits == 3 || digits == 5)
        return points / 10.0;
    return points;
}

//+------------------------------------------------------------------+
//| Time utilities                                                    |
//+------------------------------------------------------------------+
bool IsWithinTradingHours()
{
    if(!InpUseTradingHours)
        return true;

    MqlDateTime dt;
    TimeCurrent(dt);

    if(dt.hour >= InpTradingStartHour && dt.hour < InpTradingEndHour)
        return true;

    return false;
}

bool IsFridayCloseTime()
{
    if(!InpCloseOnFriday)
        return false;

    MqlDateTime dt;
    TimeCurrent(dt);

    //--- day_of_week: 0=Sunday, 5=Friday
    if(dt.day_of_week == 5 && dt.hour >= InpFridayCloseHour)
        return true;

    return false;
}

//+------------------------------------------------------------------+
//| New bar detection                                                 |
//| Returns true only once per new bar on the given timeframe         |
//+------------------------------------------------------------------+
bool IsNewBar(ENUM_TIMEFRAMES timeframe)
{
    static datetime lastBarTime = 0;
    datetime currentBarTime = iTime(_Symbol, timeframe, 0);

    if(currentBarTime != lastBarTime)
    {
        lastBarTime = currentBarTime;
        return true;
    }
    return false;
}

//+------------------------------------------------------------------+
//| Check if EA already has a position in given direction             |
//+------------------------------------------------------------------+
bool HasOpenPosition(ENUM_SIGNAL_TYPE direction)
{
    ENUM_POSITION_TYPE posType = (direction == SIGNAL_BUY) ? POSITION_TYPE_BUY : POSITION_TYPE_SELL;

    for(int i = PositionsTotal() - 1; i >= 0; i--)
    {
        ulong ticket = PositionGetTicket(i);
        if(ticket == 0) continue;
        if(PositionGetInteger(POSITION_MAGIC) != EA_MAGIC_NUMBER) continue;
        if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
        if((ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE) == posType)
            return true;
    }
    return false;
}

#endif
