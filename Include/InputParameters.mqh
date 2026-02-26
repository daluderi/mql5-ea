//+------------------------------------------------------------------+
//|                                              InputParameters.mqh |
//|                                    Multi-Indicator Scoring EA    |
//+------------------------------------------------------------------+
#ifndef INPUT_PARAMETERS_MQH
#define INPUT_PARAMETERS_MQH

#include "Constants.mqh"

//+------------------------------------------------------------------+
//| General Settings                                                  |
//+------------------------------------------------------------------+
input string             InpEAComment          = "MultiIndicatorEA";   // Order comment
input ENUM_TIMEFRAMES    InpTimeframe          = PERIOD_H1;            // Timeframe for analysis

//+------------------------------------------------------------------+
//| Moving Average Settings                                           |
//+------------------------------------------------------------------+
input ENUM_INDICATOR_TOGGLE InpMA_Enabled      = INDICATOR_ENABLED;    // MA: Enable crossover signal
input int                InpMA_FastPeriod       = 20;                  // MA: Fast period
input int                InpMA_SlowPeriod       = 50;                  // MA: Slow period
input ENUM_MA_METHOD     InpMA_Method           = MODE_EMA;            // MA: Method (SMA/EMA/SMMA/LWMA)
input ENUM_APPLIED_PRICE InpMA_AppliedPrice     = PRICE_CLOSE;         // MA: Applied price

//+------------------------------------------------------------------+
//| RSI Settings                                                      |
//+------------------------------------------------------------------+
input ENUM_INDICATOR_TOGGLE InpRSI_Enabled     = INDICATOR_ENABLED;    // RSI: Enable signal
input ENUM_INDICATOR_MODE InpRSI_Mode          = MODE_TREND_FOLLOWING; // RSI: Scoring mode
input int                InpRSI_Period          = 14;                  // RSI: Period
input double             InpRSI_OverboughtLevel = 70.0;                // RSI: Overbought level (mean-rev)
input double             InpRSI_OversoldLevel   = 30.0;                // RSI: Oversold level  (mean-rev)
input double             InpRSI_MidLevel        = 50.0;                // RSI: Mid level       (trend)
input ENUM_APPLIED_PRICE InpRSI_AppliedPrice    = PRICE_CLOSE;         // RSI: Applied price

//+------------------------------------------------------------------+
//| MACD Settings                                                     |
//+------------------------------------------------------------------+
input ENUM_INDICATOR_TOGGLE InpMACD_Enabled    = INDICATOR_ENABLED;    // MACD: Enable signal
input int                InpMACD_FastEMA        = 12;                  // MACD: Fast EMA period
input int                InpMACD_SlowEMA        = 26;                  // MACD: Slow EMA period
input int                InpMACD_SignalSMA       = 9;                  // MACD: Signal SMA period
input ENUM_APPLIED_PRICE InpMACD_AppliedPrice   = PRICE_CLOSE;         // MACD: Applied price

//+------------------------------------------------------------------+
//| Bollinger Bands Settings                                          |
//+------------------------------------------------------------------+
input ENUM_INDICATOR_TOGGLE InpBB_Enabled      = INDICATOR_ENABLED;    // BB: Enable signal
input ENUM_INDICATOR_MODE InpBB_Mode           = MODE_TREND_FOLLOWING; // BB: Scoring mode
input int                InpBB_Period           = 20;                  // BB: Period
input double             InpBB_Deviation        = 2.0;                 // BB: Standard deviation
input ENUM_APPLIED_PRICE InpBB_AppliedPrice     = PRICE_CLOSE;         // BB: Applied price

//+------------------------------------------------------------------+
//| ATR Settings                                                      |
//+------------------------------------------------------------------+
input ENUM_INDICATOR_TOGGLE InpATR_Enabled     = INDICATOR_DISABLED;   // ATR: Enable volatility filter
input int                InpATR_Period          = 14;                  // ATR: Period
input double             InpATR_HighVolThreshold = 0.0020;             // ATR: High volatility threshold

//+------------------------------------------------------------------+
//| Signal Scoring                                                    |
//+------------------------------------------------------------------+
input int                InpBuyThreshold        = 2;                   // Signal: Min score to open BUY (1-4)
input int                InpSellThreshold       = 2;                   // Signal: Min |score| to open SELL (1-4)
input bool               InpRequireAllAgree     = false;               // Signal: Require all indicators agree

//+------------------------------------------------------------------+
//| Risk Management                                                   |
//+------------------------------------------------------------------+
input double             InpRiskPercent         = 1.0;                 // Risk: % of balance per trade
input double             InpMaxLotSize          = 1.0;                 // Risk: Maximum lot size
input double             InpMinLotSize          = 0.01;                // Risk: Minimum lot size
input int                InpMaxOpenPositions    = 3;                   // Risk: Max simultaneous positions
input double             InpMaxDailyLossPercent = 3.0;                 // Risk: Max daily loss (% of balance)
input double             InpMaxSpreadPoints     = 30.0;                // Risk: Max allowed spread (points)

//+------------------------------------------------------------------+
//| Stop Loss / Take Profit                                           |
//+------------------------------------------------------------------+
input ENUM_SLTP_MODE     InpSLTPMode            = SLTP_ATR_BASED;      // SL/TP: Mode
input double             InpSL_FixedPips        = 50.0;                // SL/TP: Fixed SL (pips)
input double             InpTP_FixedPips        = 100.0;               // SL/TP: Fixed TP (pips)
input double             InpSL_ATRMultiplier    = 1.5;                 // SL/TP: SL = ATR x multiplier
input double             InpTP_ATRMultiplier    = 2.5;                 // SL/TP: TP = ATR x multiplier

//+------------------------------------------------------------------+
//| Trailing Stop                                                     |
//+------------------------------------------------------------------+
input bool               InpTrailingStopEnabled = true;                // Trail: Enable trailing stop
input double             InpTrailingStopPips    = 30.0;                // Trail: Distance (pips)
input double             InpTrailingStepPips    = 10.0;                // Trail: Step (pips)

//+------------------------------------------------------------------+
//| Trading Hours Filter                                              |
//+------------------------------------------------------------------+
input bool               InpUseTradingHours     = true;                // Hours: Enable trading hours filter
input int                InpTradingStartHour    = 8;                   // Hours: Start hour (server time)
input int                InpTradingEndHour      = 20;                  // Hours: End hour (server time)
input bool               InpCloseOnFriday       = false;               // Hours: Close positions Friday evening
input int                InpFridayCloseHour     = 20;                  // Hours: Friday close hour

#endif
