//+------------------------------------------------------------------+
//|                                                  RiskManager.mqh |
//|                                    Multi-Indicator Scoring EA    |
//+------------------------------------------------------------------+
#ifndef RISK_MANAGER_MQH
#define RISK_MANAGER_MQH

#include "Constants.mqh"
#include "InputParameters.mqh"
#include "Utils.mqh"

//+------------------------------------------------------------------+
//| Module state                                                      |
//+------------------------------------------------------------------+
double   g_dailyStartBalance;
double   g_dailyLossAmount;
datetime g_lastDayChecked;
bool     g_dailyLossLimitHit;

//+------------------------------------------------------------------+
//| Initialize risk manager - capture starting balance                |
//+------------------------------------------------------------------+
void InitRiskManager()
{
    g_dailyStartBalance = AccountInfoDouble(ACCOUNT_BALANCE);
    g_dailyLossAmount   = 0.0;
    g_lastDayChecked    = 0;
    g_dailyLossLimitHit = false;
    LogInfo("Risk manager initialized. Starting balance: " + DoubleToString(g_dailyStartBalance, 2));
}

//+------------------------------------------------------------------+
//| Update daily tracking - detect new day, check loss limits         |
//| Call at the start of every OnTick                                 |
//+------------------------------------------------------------------+
void UpdateDailyTracking()
{
    MqlDateTime dt;
    TimeCurrent(dt);
    datetime today = StringToTime(IntegerToString(dt.year) + "."
                                  + IntegerToString(dt.mon) + "."
                                  + IntegerToString(dt.day));

    //--- New trading day detected
    if(today != g_lastDayChecked)
    {
        g_dailyStartBalance = AccountInfoDouble(ACCOUNT_BALANCE);
        g_dailyLossAmount   = 0.0;
        g_dailyLossLimitHit = false;
        g_lastDayChecked    = today;
        LogInfo("New day. Starting balance: " + DoubleToString(g_dailyStartBalance, 2));
    }

    //--- Check drawdown against starting balance
    double currentBalance = AccountInfoDouble(ACCOUNT_BALANCE);
    double drawdown = g_dailyStartBalance - currentBalance;

    if(drawdown > 0 && g_dailyStartBalance > 0)
    {
        double drawdownPct = (drawdown / g_dailyStartBalance) * 100.0;
        if(drawdownPct >= InpMaxDailyLossPercent)
        {
            if(!g_dailyLossLimitHit)
            {
                g_dailyLossLimitHit = true;
                LogWarning("DAILY LOSS LIMIT HIT: " + DoubleToString(drawdown, 2)
                           + " (" + DoubleToString(drawdownPct, 1) + "%)");
            }
        }
    }
}

//+------------------------------------------------------------------+
//| Check if spread is acceptable                                     |
//+------------------------------------------------------------------+
bool IsSpreadAcceptable()
{
    long spread = SymbolInfoInteger(_Symbol, SYMBOL_SPREAD);
    return (spread <= (long)InpMaxSpreadPoints);
}

//+------------------------------------------------------------------+
//| Check if max open positions limit reached                         |
//+------------------------------------------------------------------+
bool IsPositionLimitReached()
{
    int count = 0;
    for(int i = PositionsTotal() - 1; i >= 0; i--)
    {
        ulong ticket = PositionGetTicket(i);
        if(ticket == 0) continue;
        if(PositionGetInteger(POSITION_MAGIC) != EA_MAGIC_NUMBER) continue;
        if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
        count++;
    }
    return (count >= InpMaxOpenPositions);
}

//+------------------------------------------------------------------+
//| Calculate lot size based on risk % and SL distance                |
//+------------------------------------------------------------------+
double CalculateLotSize(double slDistancePoints)
{
    if(slDistancePoints <= 0)
    {
        LogWarning("SL distance is zero, using minimum lot");
        return InpMinLotSize;
    }

    double balance    = AccountInfoDouble(ACCOUNT_BALANCE);
    double riskAmount = balance * (InpRiskPercent / 100.0);
    double tickValue  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
    double tickSize   = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
    double point      = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
    double lotStep    = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
    double minLot     = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
    double maxLot     = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);

    //--- Avoid division by zero
    if(tickSize == 0 || tickValue == 0)
    {
        LogError("Invalid tick value/size for lot calculation");
        return InpMinLotSize;
    }

    //--- Value per point per lot
    double valuePerPoint = tickValue * (point / tickSize);

    //--- Lots = risk amount / (SL points * value per point)
    double lots = riskAmount / (slDistancePoints * valuePerPoint);

    //--- Round down to nearest lot step
    lots = MathFloor(lots / lotStep) * lotStep;

    //--- Enforce broker and user limits
    lots = MathMax(lots, minLot);
    lots = MathMin(lots, maxLot);
    lots = MathMin(lots, InpMaxLotSize);
    lots = MathMax(lots, InpMinLotSize);

    return NormalizeDouble(lots, 2);
}

//+------------------------------------------------------------------+
//| Master pre-trade check: returns true if trading is allowed        |
//+------------------------------------------------------------------+
bool CanOpenNewTrade()
{
    //--- Daily loss limit
    if(g_dailyLossLimitHit)
    {
        LogDebug("Blocked: daily loss limit");
        return false;
    }

    //--- Position count
    if(IsPositionLimitReached())
    {
        LogDebug("Blocked: max positions reached");
        return false;
    }

    //--- Spread
    if(!IsSpreadAcceptable())
    {
        long spread = SymbolInfoInteger(_Symbol, SYMBOL_SPREAD);
        LogDebug("Blocked: spread too wide (" + IntegerToString(spread) + ")");
        return false;
    }

    //--- Trading hours
    if(!IsWithinTradingHours())
    {
        return false;
    }

    //--- Free margin check
    double freeMargin = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
    if(freeMargin <= 0)
    {
        LogWarning("Blocked: no free margin");
        return false;
    }

    return true;
}

#endif
