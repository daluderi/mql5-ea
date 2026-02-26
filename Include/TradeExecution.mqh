//+------------------------------------------------------------------+
//|                                              TradeExecution.mqh  |
//|                                    Multi-Indicator Scoring EA    |
//+------------------------------------------------------------------+
#ifndef TRADE_EXECUTION_MQH
#define TRADE_EXECUTION_MQH

#include <Trade/Trade.mqh>
#include <Trade/PositionInfo.mqh>

#include "Constants.mqh"
#include "InputParameters.mqh"
#include "Utils.mqh"

//+------------------------------------------------------------------+
//| Module-level trade object                                         |
//+------------------------------------------------------------------+
CTrade g_trade;

//+------------------------------------------------------------------+
//| Initialize trade module                                           |
//+------------------------------------------------------------------+
bool InitTradeModule()
{
    g_trade.SetExpertMagicNumber(EA_MAGIC_NUMBER);
    g_trade.SetDeviationInPoints(10);
    g_trade.SetTypeFilling(ORDER_FILLING_FOK);
    g_trade.SetAsyncMode(false);

    LogInfo("Trade module initialized. Magic=" + IntegerToString(EA_MAGIC_NUMBER));
    return true;
}

//+------------------------------------------------------------------+
//| Calculate Stop Loss price                                         |
//+------------------------------------------------------------------+
double CalculateStopLoss(ENUM_SIGNAL_TYPE direction, double atrValue)
{
    int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
    double price = (direction == SIGNAL_BUY)
                   ? SymbolInfoDouble(_Symbol, SYMBOL_ASK)
                   : SymbolInfoDouble(_Symbol, SYMBOL_BID);

    double slDistance = 0.0;

    if(InpSLTPMode == SLTP_FIXED_PIPS)
    {
        slDistance = InpSL_FixedPips * PipValue();
    }
    else // SLTP_ATR_BASED
    {
        slDistance = atrValue * InpSL_ATRMultiplier;
    }

    if(direction == SIGNAL_BUY)
        return NormalizeDouble(price - slDistance, digits);
    else
        return NormalizeDouble(price + slDistance, digits);
}

//+------------------------------------------------------------------+
//| Calculate Take Profit price                                       |
//+------------------------------------------------------------------+
double CalculateTakeProfit(ENUM_SIGNAL_TYPE direction, double atrValue)
{
    int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
    double price = (direction == SIGNAL_BUY)
                   ? SymbolInfoDouble(_Symbol, SYMBOL_ASK)
                   : SymbolInfoDouble(_Symbol, SYMBOL_BID);

    double tpDistance = 0.0;

    if(InpSLTPMode == SLTP_FIXED_PIPS)
    {
        tpDistance = InpTP_FixedPips * PipValue();
    }
    else // SLTP_ATR_BASED
    {
        tpDistance = atrValue * InpTP_ATRMultiplier;
    }

    if(direction == SIGNAL_BUY)
        return NormalizeDouble(price + tpDistance, digits);
    else
        return NormalizeDouble(price - tpDistance, digits);
}

//+------------------------------------------------------------------+
//| Open a new position                                               |
//| Returns order ticket or -1 on failure                             |
//+------------------------------------------------------------------+
long OpenPosition(ENUM_SIGNAL_TYPE direction, double lotSize, double slPrice, double tpPrice, string comment)
{
    MqlTick lastTick;
    if(!SymbolInfoTick(_Symbol, lastTick))
    {
        LogError("Failed to get tick data");
        return -1;
    }

    bool result = false;
    if(direction == SIGNAL_BUY)
        result = g_trade.Buy(lotSize, _Symbol, lastTick.ask, slPrice, tpPrice, comment);
    else if(direction == SIGNAL_SELL)
        result = g_trade.Sell(lotSize, _Symbol, lastTick.bid, slPrice, tpPrice, comment);

    if(!result)
    {
        LogError("Order failed: " + IntegerToString(g_trade.ResultRetcode())
                 + " - " + g_trade.ResultRetcodeDescription());
        return -1;
    }

    ulong ticket = g_trade.ResultOrder();
    LogInfo("Position opened: ticket=" + IntegerToString(ticket)
            + " dir=" + EnumToString((ENUM_ORDER_TYPE)(direction == SIGNAL_BUY ? ORDER_TYPE_BUY : ORDER_TYPE_SELL))
            + " lots=" + DoubleToString(lotSize, 2)
            + " SL=" + DoubleToString(slPrice, (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS))
            + " TP=" + DoubleToString(tpPrice, (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS)));

    return (long)ticket;
}

//+------------------------------------------------------------------+
//| Close a specific position by ticket                               |
//+------------------------------------------------------------------+
bool ClosePosition(ulong ticket)
{
    if(!g_trade.PositionClose(ticket))
    {
        LogError("Failed to close position " + IntegerToString(ticket)
                 + ": " + g_trade.ResultRetcodeDescription());
        return false;
    }
    LogInfo("Position closed: ticket=" + IntegerToString(ticket));
    return true;
}

//+------------------------------------------------------------------+
//| Close all positions opened by this EA on current symbol           |
//+------------------------------------------------------------------+
void CloseAllPositions()
{
    for(int i = PositionsTotal() - 1; i >= 0; i--)
    {
        ulong ticket = PositionGetTicket(i);
        if(ticket == 0) continue;
        if(PositionGetInteger(POSITION_MAGIC) != EA_MAGIC_NUMBER) continue;
        if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
        ClosePosition(ticket);
    }
}

//+------------------------------------------------------------------+
//| Close positions in the opposing direction                         |
//| e.g. if signal=BUY, close all SELL positions                      |
//+------------------------------------------------------------------+
void CloseOpposingPositions(ENUM_SIGNAL_TYPE newDirection)
{
    ENUM_POSITION_TYPE oppositeType = (newDirection == SIGNAL_BUY) ? POSITION_TYPE_SELL : POSITION_TYPE_BUY;

    for(int i = PositionsTotal() - 1; i >= 0; i--)
    {
        ulong ticket = PositionGetTicket(i);
        if(ticket == 0) continue;
        if(PositionGetInteger(POSITION_MAGIC) != EA_MAGIC_NUMBER) continue;
        if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
        if((ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE) == oppositeType)
        {
            LogInfo("Closing opposing position: ticket=" + IntegerToString(ticket));
            ClosePosition(ticket);
        }
    }
}

//+------------------------------------------------------------------+
//| Count open positions for this EA on current symbol                |
//+------------------------------------------------------------------+
int CountOpenPositions()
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
    return count;
}

//+------------------------------------------------------------------+
//| Modify SL/TP of an existing position                              |
//+------------------------------------------------------------------+
bool ModifyPositionSLTP(ulong ticket, double newSL, double newTP)
{
    if(!g_trade.PositionModify(ticket, newSL, newTP))
    {
        LogError("Failed to modify position " + IntegerToString(ticket)
                 + ": " + g_trade.ResultRetcodeDescription());
        return false;
    }
    return true;
}

//+------------------------------------------------------------------+
//| Apply trailing stop to all open positions                         |
//+------------------------------------------------------------------+
void ApplyTrailingStop()
{
    if(!InpTrailingStopEnabled)
        return;

    double point = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
    int digits   = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
    double trailDistance = InpTrailingStopPips * PipValue();
    double trailStep    = InpTrailingStepPips * PipValue();

    for(int i = PositionsTotal() - 1; i >= 0; i--)
    {
        ulong ticket = PositionGetTicket(i);
        if(ticket == 0) continue;
        if(PositionGetInteger(POSITION_MAGIC) != EA_MAGIC_NUMBER) continue;
        if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;

        double positionSL   = PositionGetDouble(POSITION_SL);
        double positionOpen = PositionGetDouble(POSITION_PRICE_OPEN);
        long   positionType = PositionGetInteger(POSITION_TYPE);

        if(positionType == POSITION_TYPE_BUY)
        {
            double bid  = SymbolInfoDouble(_Symbol, SYMBOL_BID);
            double newSL = NormalizeDouble(bid - trailDistance, digits);

            //--- Only trail if position is in profit beyond trail distance
            if(bid - positionOpen > trailDistance)
            {
                //--- New SL must be better (higher) by at least trailStep
                if(newSL > positionSL + trailStep)
                {
                    ModifyPositionSLTP(ticket, newSL, PositionGetDouble(POSITION_TP));
                }
            }
        }
        else if(positionType == POSITION_TYPE_SELL)
        {
            double ask  = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
            double newSL = NormalizeDouble(ask + trailDistance, digits);

            if(positionOpen - ask > trailDistance)
            {
                //--- New SL must be better (lower) by at least trailStep
                if(newSL < positionSL - trailStep || positionSL == 0.0)
                {
                    ModifyPositionSLTP(ticket, newSL, PositionGetDouble(POSITION_TP));
                }
            }
        }
    }
}

#endif
