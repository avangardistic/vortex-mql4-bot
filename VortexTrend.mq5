//+------------------------------------------------------------------+
//|                                                  VortexTrend.mq5 |
//|                                     Copyright 2026, Hossein Parasteh |
//|                                             https://github.com/avangardistic |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, Hossein Parasteh"
#property link      "https://github.com/avangardistic"
#property version   "1.00"

//+------------------------------------------------------------------+
//| Input Parameters                                                 |
//+------------------------------------------------------------------+
input int      VortexLength     = 30;        // Vortex Indicator Length
input int      EMALength        = 10;        // EMA Length for VI+ and VI-
input double   MinimumSpread    = 0.0;       // Minimum Spread between EMAs (0 = disabled)
input double   Lots             = 0.10;      // Fixed Lot Size
input int      StopLoss         = 300;       // Stop Loss in Points
input int      TakeProfit       = 600;       // Take Profit in Points
input bool     ReverseMode      = true;      // Reverse Mode (Close & Reverse)
input bool     UseTrailing      = true;      // Use Trailing Stop
input int      TrailingStop     = 250;       // Trailing Stop in Points
input bool     UseBreakEven     = true;      // Use Break Even
input int      BreakEvenTrigger = 250;       // Break Even Trigger in Points
input int      BreakEvenOffset  = 10;        // Break Even Offset in Points
input int      MaxSpread        = 20;        // Maximum Spread Allowed
input int      Slippage         = 5;         // Slippage in Points
input int      MagicNumber      = 2026001;   // EA Magic Number
input bool     DebugMode        = false;     // Enable Debug Logging

//+------------------------------------------------------------------+
//| Time Filter Input Parameters                                     |
//+------------------------------------------------------------------+
input bool     UseTimeFilter    = false;     // Enable Time Filter
input int      StartHour        = 8;         // Start Hour (0-23)
input int      StartMinute      = 0;         // Start Minute (0-59)
input int      EndHour          = 20;        // End Hour (0-23)
input int      EndMinute        = 0;         // End Minute (0-59)
input bool     UseDayFilter     = false;     // Enable Day Filter
input bool     TradeMonday      = true;      // Trade on Monday
input bool     TradeTuesday     = true;      // Trade on Tuesday
input bool     TradeWednesday   = true;      // Trade on Wednesday
input bool     TradeThursday    = true;      // Trade on Thursday
input bool     TradeFriday      = true;      // Trade on Friday
input bool     TradeSaturday    = false;     // Trade on Saturday
input bool     TradeSunday      = false;     // Trade on Sunday

//+------------------------------------------------------------------+
//| Global Variables                                                 |
//+------------------------------------------------------------------+
double viPlus[], viMinus[], emaPlus[], emaMinus[];
datetime lastBarTime, lastSignalTime;
bool isBuySignal, isSellSignal;
bool hasBuyPosition, hasSellPosition;
double currentEMA_Plus, currentEMA_Minus;
double previousEMA_Plus, previousEMA_Minus;
double currentSpread;
bool signalProcessed;
int retryCount;
bool isInitialized;
ulong lastBarTimeMQL5;
ulong lastSignalTimeMQL5;

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   int barsCount = Bars(_Symbol, _Period);
   if(barsCount < 100)
   {
      Print("Not enough bars: ", barsCount);
      return(INIT_FAILED);
   }
   
   ArrayResize(viPlus, barsCount);
   ArrayResize(viMinus, barsCount);
   ArrayResize(emaPlus, barsCount);
   ArrayResize(emaMinus, barsCount);
   
   ArraySetAsSeries(viPlus, true);
   ArraySetAsSeries(viMinus, true);
   ArraySetAsSeries(emaPlus, true);
   ArraySetAsSeries(emaMinus, true);
   
   lastBarTimeMQL5 = 0;
   lastSignalTimeMQL5 = 0;
   isBuySignal = false;
   isSellSignal = false;
   hasBuyPosition = false;
   hasSellPosition = false;
   currentEMA_Plus = 0;
   currentEMA_Minus = 0;
   previousEMA_Plus = 0;
   previousEMA_Minus = 0;
   currentSpread = 0;
   signalProcessed = false;
   retryCount = 0;
   isInitialized = false;
   
   Print("==================================================");
   Print("  Vortex EA v1.0 for MQL5 - Open Source (MIT License)");
   Print("  Author: Hossein Parasteh");
   Print("  GitHub: https://github.com/avangardistic");
   Print("==================================================");
   Print("Bars: ", barsCount, " VortexLength: ", VortexLength, " EMALength: ", EMALength);
   Print("Magic Number: ", MagicNumber);
   Print("Symbol: ", _Symbol, " Period: ", EnumToString(_Period));
   
   if(UseTimeFilter)
   {
      Print("Time Filter: ", StartHour, ":", StartMinute, " - ", EndHour, ":", EndMinute);
   }
   if(UseDayFilter)
   {
      Print("Day Filter: Mon:", TradeMonday, " Tue:", TradeTuesday, " Wed:", TradeWednesday, 
            " Thu:", TradeThursday, " Fri:", TradeFriday, " Sat:", TradeSaturday, " Sun:", TradeSunday);
   }
   
   CalculateVortex();
   isInitialized = true;
   
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   Print("Vortex EA deinitialized. Reason: ", reason);
}

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
{
   if(!isInitialized) return;
   
   bool newBar = (TimeCurrent() != lastBarTimeMQL5);
   if(newBar)
   {
      lastBarTimeMQL5 = TimeCurrent();
      signalProcessed = false;
      
      if(DebugMode) Print("========== New Candle: ", TimeToString(lastBarTimeMQL5), " ==========");
      
      CalculateVortex();
      UpdatePositionStatus();
      
      // Check if trading is allowed by time and day filters
      if(IsTradingTimeAllowed())
      {
         CheckSignals();
         
         if(!signalProcessed && (isBuySignal || isSellSignal))
         {
            ExecuteTrades();
            signalProcessed = true;
         }
      }
      else
      {
         if(DebugMode) Print("Trading not allowed at this time");
      }
   }
   
   ManagePositions();
}

//+------------------------------------------------------------------+
//| Check if trading is allowed by time and day filters              |
//+------------------------------------------------------------------+
bool IsTradingTimeAllowed()
{
   // Get current server time
   datetime currentTime = TimeCurrent();
   MqlDateTime dt;
   TimeToStruct(currentTime, dt);
   
   // Check Time Filter
   if(UseTimeFilter)
   {
      int currentTimeInMinutes = dt.hour * 60 + dt.min;
      int startTimeInMinutes = StartHour * 60 + StartMinute;
      int endTimeInMinutes = EndHour * 60 + EndMinute;
      
      if(startTimeInMinutes < endTimeInMinutes)
      {
         if(currentTimeInMinutes < startTimeInMinutes || currentTimeInMinutes > endTimeInMinutes)
         {
            if(DebugMode) Print("Time filter: Outside allowed range");
            return false;
         }
      }
      else
      {
         if(currentTimeInMinutes >= startTimeInMinutes || currentTimeInMinutes <= endTimeInMinutes)
         {
            if(DebugMode) Print("Time filter: Outside allowed range (overnight)");
            return false;
         }
      }
   }
   
   // Check Day Filter
   if(UseDayFilter)
   {
      bool dayAllowed = false;
      switch(dt.day_of_week)
      {
         case 1: dayAllowed = TradeMonday; break;
         case 2: dayAllowed = TradeTuesday; break;
         case 3: dayAllowed = TradeWednesday; break;
         case 4: dayAllowed = TradeThursday; break;
         case 5: dayAllowed = TradeFriday; break;
         case 6: dayAllowed = TradeSaturday; break;
         case 7: dayAllowed = TradeSunday; break;
      }
      
      if(!dayAllowed)
      {
         if(DebugMode) Print("Day filter: Current day not allowed");
         return false;
      }
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Vortex Indicator Calculation                                     |
//+------------------------------------------------------------------+
void CalculateVortex()
{
   int barsCount = Bars(_Symbol, _Period);
   if(barsCount < VortexLength + EMALength + 10) 
   {
      Print("Not enough bars: ", barsCount);
      return;
   }
   
   if(ArraySize(viPlus) != barsCount)
   {
      ArrayResize(viPlus, barsCount);
      ArrayResize(viMinus, barsCount);
      ArrayResize(emaPlus, barsCount);
      ArrayResize(emaMinus, barsCount);
      ArraySetAsSeries(viPlus, true);
      ArraySetAsSeries(viMinus, true);
      ArraySetAsSeries(emaPlus, true);
      ArraySetAsSeries(emaMinus, true);
   }
   
   // Get OHLC arrays
   MqlRates rates[];
   ArraySetAsSeries(rates, true);
   CopyRates(_Symbol, _Period, 0, barsCount, rates);
   
   // STEP 1: Calculate VI+ and VI- for ALL bars
   for(int i = 0; i < barsCount; i++)
   {
      // Skip if not enough bars for calculation
      if(i + VortexLength >= barsCount) 
      {
         viPlus[i] = 0;
         viMinus[i] = 0;
         continue;
      }
      
      // Skip if no next bar for close
      if(i + 1 >= barsCount)
      {
         viPlus[i] = 0;
         viMinus[i] = 0;
         continue;
      }
      
      double vmPlusSum = 0;
      double vmMinusSum = 0;
      double trSum = 0;
      
      // Sum over VortexLength period (from i to i+VortexLength-1)
      for(int j = 0; j < VortexLength; j++)
      {
         int idx = i + j;
         if(idx + 1 >= barsCount) break;
         if(idx < 1) continue;
         
         // VM+: sum(abs(high - low[1]))
         // VM-: sum(abs(low - high[1]))
         double highDiff = rates[idx].high - rates[idx-1].low;
         double lowDiff = rates[idx].low - rates[idx-1].high;
         
         vmPlusSum += MathAbs(highDiff);
         vmMinusSum += MathAbs(lowDiff);
         
         // True Range for each bar in period
         double tr = MathMax(rates[idx].high, rates[idx+1].close) - 
                     MathMin(rates[idx].low, rates[idx+1].close);
         trSum += tr;
      }
      
      if(trSum > 0)
      {
         viPlus[i] = vmPlusSum / trSum;
         viMinus[i] = vmMinusSum / trSum;
      }
      else
      {
         viPlus[i] = 0;
         viMinus[i] = 0;
      }
   }
   
   // STEP 2: Calculate EMA - STANDARD IMPLEMENTATION
   double alpha = 2.0 / (EMALength + 1);
   
   // Find first valid index (oldest bar with valid VI)
   int startIdx = -1;
   for(int i = barsCount - 1; i >= 0; i--)
   {
      if(viPlus[i] > 0 && viMinus[i] > 0)
      {
         startIdx = i;
         break;
      }
   }
   
   if(startIdx < 0) 
   {
      Print("No valid VI values found!");
      return;
   }
   
   // Initialize first EMA with VI value
   emaPlus[startIdx] = viPlus[startIdx];
   emaMinus[startIdx] = viMinus[startIdx];
   
   // Calculate EMA moving forward (from old to new)
   for(int i = startIdx - 1; i >= 0; i--)
   {
      if(i >= 0 && i < barsCount)
      {
         if(viPlus[i] > 0 && viMinus[i] > 0)
         {
            emaPlus[i] = (viPlus[i] * alpha) + (emaPlus[i+1] * (1 - alpha));
            emaMinus[i] = (viMinus[i] * alpha) + (emaMinus[i+1] * (1 - alpha));
         }
         else
         {
            emaPlus[i] = emaPlus[i+1];
            emaMinus[i] = emaMinus[i+1];
         }
      }
   }
   
   // Calculate EMA for newer bars (if startIdx is not at the newest bar)
   for(int i = startIdx + 1; i < barsCount; i++)
   {
      if(i >= 0 && i < barsCount && i - 1 >= 0)
      {
         if(viPlus[i] > 0 && viMinus[i] > 0)
         {
            emaPlus[i] = (viPlus[i] * alpha) + (emaPlus[i-1] * (1 - alpha));
            emaMinus[i] = (viMinus[i] * alpha) + (emaMinus[i-1] * (1 - alpha));
         }
         else
         {
            emaPlus[i] = emaPlus[i-1];
            emaMinus[i] = emaMinus[i-1];
         }
      }
   }
   
   // STEP 3: Get values for signal generation
   if(ArraySize(emaPlus) > 3)
   {
      // Use index 1 for closed candle
      if(1 < barsCount && 2 < barsCount)
      {
         currentEMA_Plus = emaPlus[1];
         currentEMA_Minus = emaMinus[1];
         previousEMA_Plus = emaPlus[2];
         previousEMA_Minus = emaMinus[2];
         
         currentSpread = MathAbs(currentEMA_Plus - currentEMA_Minus);
         
         if(DebugMode)
         {
            Print("--- VORTEX VALUES ---");
            Print("VI+[1]: ", DoubleToString(viPlus[1], 6));
            Print("VI-[1]: ", DoubleToString(viMinus[1], 6));
            Print("VI+[2]: ", DoubleToString(viPlus[2], 6));
            Print("VI-[2]: ", DoubleToString(viMinus[2], 6));
            Print("VI+[3]: ", DoubleToString(viPlus[3], 6));
            Print("VI-[3]: ", DoubleToString(viMinus[3], 6));
            Print("EMA+[1]: ", DoubleToString(currentEMA_Plus, 6));
            Print("EMA-[1]: ", DoubleToString(currentEMA_Minus, 6));
            Print("EMA+[2]: ", DoubleToString(previousEMA_Plus, 6));
            Print("EMA-[2]: ", DoubleToString(previousEMA_Minus, 6));
            Print("Spread: ", DoubleToString(currentSpread, 6));
            Print("Alpha: ", DoubleToString(alpha, 6));
            Print("StartIdx: ", startIdx);
            Print("BarsCount: ", barsCount);
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Update Position Status                                           |
//+------------------------------------------------------------------+
void UpdatePositionStatus()
{
   hasBuyPosition = false;
   hasSellPosition = false;
   
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket > 0)
      {
         if(PositionSelectByTicket(ticket))
         {
            if(PositionGetInteger(POSITION_MAGIC) == MagicNumber && 
               PositionGetString(POSITION_SYMBOL) == _Symbol)
            {
               if(PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) 
                  hasBuyPosition = true;
               if(PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_SELL) 
                  hasSellPosition = true;
            }
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Check Signals                                                    |
//+------------------------------------------------------------------+
void CheckSignals()
{
   isBuySignal = false;
   isSellSignal = false;
   
   if(currentEMA_Plus <= 0 || currentEMA_Minus <= 0) 
   {
      if(DebugMode) Print("ERROR: Invalid EMA values");
      return;
   }
   
   if(previousEMA_Plus <= 0 || previousEMA_Minus <= 0) 
   {
      if(DebugMode) Print("ERROR: Invalid previous EMA values");
      return;
   }
   
   if(TimeCurrent() == lastSignalTimeMQL5) 
   {
      if(DebugMode) Print("Signal already processed");
      return;
   }
   
   if(MinimumSpread > 0 && currentSpread < MinimumSpread) 
   {
      if(DebugMode) Print("FLAT MARKET: Spread ", DoubleToString(currentSpread, 6));
      return;
   }
   
   // BUY SIGNAL
   bool crossoverUp = (previousEMA_Plus < previousEMA_Minus && currentEMA_Plus > currentEMA_Minus);
   bool emaPlusRising = (currentEMA_Plus > previousEMA_Plus);
   
   if(crossoverUp && emaPlusRising)
   {
      if(!hasBuyPosition || ReverseMode)
      {
         isBuySignal = true;
         if(DebugMode) 
         {
            Print(">>> BUY SIGNAL <<<");
            Print("  Cross: ", DoubleToString(previousEMA_Plus, 6), " < ", DoubleToString(previousEMA_Minus, 6), 
                  " && ", DoubleToString(currentEMA_Plus, 6), " > ", DoubleToString(currentEMA_Minus, 6));
            Print("  Rising: ", DoubleToString(currentEMA_Plus, 6), " > ", DoubleToString(previousEMA_Plus, 6));
         }
      }
   }
   
   // SELL SIGNAL
   bool crossoverDown = (previousEMA_Minus < previousEMA_Plus && currentEMA_Minus > currentEMA_Plus);
   bool emaMinusRising = (currentEMA_Minus > previousEMA_Minus);
   
   if(crossoverDown && emaMinusRising)
   {
      if(!hasSellPosition || ReverseMode)
      {
         isSellSignal = true;
         if(DebugMode) 
         {
            Print(">>> SELL SIGNAL <<<");
            Print("  Cross: ", DoubleToString(previousEMA_Minus, 6), " < ", DoubleToString(previousEMA_Plus, 6), 
                  " && ", DoubleToString(currentEMA_Minus, 6), " > ", DoubleToString(currentEMA_Plus, 6));
            Print("  Rising: ", DoubleToString(currentEMA_Minus, 6), " > ", DoubleToString(previousEMA_Minus, 6));
         }
      }
   }
   
   if(DebugMode)
   {
      Print("--- SIGNAL DEBUG ---");
      Print("EMA+[1]: ", DoubleToString(currentEMA_Plus, 6));
      Print("EMA-[1]: ", DoubleToString(currentEMA_Minus, 6));
      Print("EMA+[2]: ", DoubleToString(previousEMA_Plus, 6));
      Print("EMA-[2]: ", DoubleToString(previousEMA_Minus, 6));
      Print("Spread: ", DoubleToString(currentSpread, 6));
      Print("BUY CROSS (<): ", crossoverUp);
      Print("BUY RISING (>): ", emaPlusRising);
      Print("BUY FINAL: ", isBuySignal);
      Print("SELL CROSS (<): ", crossoverDown);
      Print("SELL RISING (>): ", emaMinusRising);
      Print("SELL FINAL: ", isSellSignal);
      Print("Has BUY: ", hasBuyPosition, " Has SELL: ", hasSellPosition);
      Print("--- END DEBUG ---");
   }
   
   if(isBuySignal || isSellSignal)
   {
      lastSignalTimeMQL5 = TimeCurrent();
   }
}

//+------------------------------------------------------------------+
//| Execute Trades                                                   |
//+------------------------------------------------------------------+
void ExecuteTrades()
{
   if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED)) 
   {
      if(DebugMode) Print("Trade not allowed");
      return;
   }
   
   if(isBuySignal)
   {
      if(ReverseMode && hasSellPosition)
      {
         if(DebugMode) Print("Closing SELL for reverse mode");
         if(ClosePosition(POSITION_TYPE_SELL))
         {
            Sleep(100);
         }
         else
         {
            if(DebugMode) Print("Failed to close SELL");
            return;
         }
      }
      
      if(!hasBuyPosition)
      {
         if(DebugMode) Print("Opening BUY order...");
         OpenOrder(ORDER_TYPE_BUY);
      }
   }
   else if(isSellSignal)
   {
      if(ReverseMode && hasBuyPosition)
      {
         if(DebugMode) Print("Closing BUY for reverse mode");
         if(ClosePosition(POSITION_TYPE_BUY))
         {
            Sleep(100);
         }
         else
         {
            if(DebugMode) Print("Failed to close BUY");
            return;
         }
      }
      
      if(!hasSellPosition)
      {
         if(DebugMode) Print("Opening SELL order...");
         OpenOrder(ORDER_TYPE_SELL);
      }
   }
}

//+------------------------------------------------------------------+
//| Open Order                                                       |
//+------------------------------------------------------------------+
void OpenOrder(ENUM_ORDER_TYPE orderType)
{
   retryCount = 0;
   bool success = false;
   string cmdStr = (orderType == ORDER_TYPE_BUY) ? "BUY" : "SELL";
   
   MqlTick tick;
   SymbolInfoTick(_Symbol, tick);
   
   while(retryCount < 5 && !success)
   {
      RefreshRates();
      SymbolInfoTick(_Symbol, tick);
      
      double price = (orderType == ORDER_TYPE_BUY) ? tick.ask : tick.bid;
      double sl = 0;
      double tp = 0;
      double point = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
      int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
      
      if(price <= 0) 
      {
         Print("Invalid price");
         return;
      }
      
      if(StopLoss > 0)
      {
         sl = (orderType == ORDER_TYPE_BUY) ? price - StopLoss * point : price + StopLoss * point;
         sl = NormalizeDouble(sl, digits);
      }
      
      if(TakeProfit > 0)
      {
         tp = (orderType == ORDER_TYPE_BUY) ? price + TakeProfit * point : price - TakeProfit * point;
         tp = NormalizeDouble(tp, digits);
      }
      
      double stopLevel = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * point;
      double minDist = MathMax(stopLevel * 2, point * 10);
      
      if(sl > 0)
      {
         if(orderType == ORDER_TYPE_BUY && price - sl < minDist) 
         {
            sl = price - minDist;
         }
         if(orderType == ORDER_TYPE_SELL && sl - price < minDist) 
         {
            sl = price + minDist;
         }
      }
      
      if(tp > 0)
      {
         if(orderType == ORDER_TYPE_BUY && tp - price < minDist) 
         {
            tp = price + minDist;
         }
         if(orderType == ORDER_TYPE_SELL && price - tp < minDist) 
         {
            tp = price - minDist;
         }
      }
      
      double lot = NormalizeLot(Lots);
      if(lot <= 0) 
      {
         Print("Invalid lot");
         return;
      }
      
      double slDistance = (sl > 0) ? MathAbs(sl - price) / point : 0;
      double tpDistance = (tp > 0) ? MathAbs(tp - price) / point : 0;
      
      // Create request
      MqlTradeRequest request = {};
      MqlTradeResult result = {};
      
      request.action = TRADE_ACTION_DEAL;
      request.symbol = _Symbol;
      request.volume = lot;
      request.type = orderType;
      request.price = price;
      request.deviation = Slippage;
      request.magic = MagicNumber;
      
      if(sl > 0) request.sl = sl;
      if(tp > 0) request.tp = tp;
      
      // Send order
      if(OrderSend(request, result))
      {
         Print("Order opened! ", cmdStr, " Ticket: ", result.order);
         success = true;
         return;
      }
      else
      {
         Print("OrderSend failed. Error: ", result.retcode, " Retry: ", retryCount + 1);
         
         // Retry on temporary errors
         if(result.retcode == TRADE_RETCODE_REQUOTE || 
            result.retcode == TRADE_RETCODE_PRICE_CHANGED ||
            result.retcode == TRADE_RETCODE_BUSY ||
            result.retcode == TRADE_RETCODE_MARKET_CLOSED)
         {
            Sleep(500);
            retryCount++;
            continue;
         }
         
         // Critical errors - stop retrying
         if(result.retcode == TRADE_RETCODE_NO_MONEY ||
            result.retcode == TRADE_RETCODE_INVALID_VOLUME ||
            result.retcode == TRADE_RETCODE_INVALID_STOPS ||
            result.retcode == TRADE_RETCODE_INVALID_PRICE)
         {
            Print("Critical error: ", result.retcode);
            break;
         }
      }
      
      retryCount++;
   }
}

//+------------------------------------------------------------------+
//| Close Position                                                   |
//+------------------------------------------------------------------+
bool ClosePosition(ENUM_POSITION_TYPE positionType)
{
   retryCount = 0;
   bool success = false;
   string cmdStr = (positionType == POSITION_TYPE_BUY) ? "BUY" : "SELL";
   
   MqlTick tick;
   SymbolInfoTick(_Symbol, tick);
   
   while(retryCount < 5 && !success)
   {
      RefreshRates();
      SymbolInfoTick(_Symbol, tick);
      
      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket > 0)
         {
            if(PositionSelectByTicket(ticket))
            {
               if(PositionGetInteger(POSITION_MAGIC) == MagicNumber && 
                  PositionGetString(POSITION_SYMBOL) == _Symbol &&
                  PositionGetInteger(POSITION_TYPE) == positionType)
               {
                  double price = (positionType == POSITION_TYPE_BUY) ? tick.bid : tick.ask;
                  double volume = PositionGetDouble(POSITION_VOLUME);
                  
                  MqlTradeRequest request = {};
                  MqlTradeResult result = {};
                  
                  request.action = TRADE_ACTION_DEAL;
                  request.symbol = _Symbol;
                  request.volume = volume;
                  request.type = (positionType == POSITION_TYPE_BUY) ? ORDER_TYPE_SELL : ORDER_TYPE_BUY;
                  request.price = price;
                  request.deviation = Slippage;
                  request.magic = MagicNumber;
                  
                  if(OrderSend(request, result))
                  {
                     Print("Position closed. ", cmdStr, " Ticket: ", result.order);
                     return true;
                  }
                  else
                  {
                     Print("Close failed. Error: ", result.retcode, " Retry: ", retryCount + 1);
                     
                     if(result.retcode == TRADE_RETCODE_REQUOTE || 
                        result.retcode == TRADE_RETCODE_PRICE_CHANGED ||
                        result.retcode == TRADE_RETCODE_BUSY)
                     {
                        Sleep(500);
                        retryCount++;
                        continue;
                     }
                     
                     break;
                  }
               }
            }
         }
      }
      
      retryCount++;
   }
   
   return false;
}

//+------------------------------------------------------------------+
//| Manage Positions                                                 |
//+------------------------------------------------------------------+
void ManagePositions()
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket > 0)
      {
         if(PositionSelectByTicket(ticket))
         {
            if(PositionGetInteger(POSITION_MAGIC) == MagicNumber && 
               PositionGetString(POSITION_SYMBOL) == _Symbol)
            {
               if(UseTrailing && TrailingStop > 0)
               {
                  ApplyTrailingStop(ticket);
               }
               
               if(UseBreakEven && BreakEvenTrigger > 0)
               {
                  ApplyBreakEven(ticket);
               }
            }
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Apply Trailing Stop                                              |
//+------------------------------------------------------------------+
void ApplyTrailingStop(ulong ticket)
{
   MqlTick tick;
   SymbolInfoTick(_Symbol, tick);
   
   if(PositionSelectByTicket(ticket))
   {
      double openPrice = PositionGetDouble(POSITION_PRICE_OPEN);
      double currentSL = PositionGetDouble(POSITION_SL);
      double currentTP = PositionGetDouble(POSITION_TP);
      double point = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
      int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
      
      ENUM_POSITION_TYPE positionType = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      
      if(positionType == POSITION_TYPE_BUY)
      {
         if(tick.bid - openPrice >= TrailingStop * point)
         {
            double newSL = tick.bid - TrailingStop * point;
            if(newSL > currentSL)
            {
               ModifyPosition(ticket, newSL, currentTP);
            }
         }
      }
      else if(positionType == POSITION_TYPE_SELL)
      {
         if(openPrice - tick.ask >= TrailingStop * point)
         {
            double newSL = tick.ask + TrailingStop * point;
            if(newSL < currentSL || currentSL == 0)
            {
               ModifyPosition(ticket, newSL, currentTP);
            }
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Apply Break Even                                                 |
//+------------------------------------------------------------------+
void ApplyBreakEven(ulong ticket)
{
   MqlTick tick;
   SymbolInfoTick(_Symbol, tick);
   
   if(PositionSelectByTicket(ticket))
   {
      double openPrice = PositionGetDouble(POSITION_PRICE_OPEN);
      double currentSL = PositionGetDouble(POSITION_SL);
      double currentTP = PositionGetDouble(POSITION_TP);
      double point = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
      int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
      
      ENUM_POSITION_TYPE positionType = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      
      if(positionType == POSITION_TYPE_BUY)
      {
         double profit = tick.bid - openPrice;
         if(profit >= BreakEvenTrigger * point)
         {
            double newSL = openPrice + BreakEvenOffset * point;
            if(newSL > currentSL || currentSL == 0)
            {
               ModifyPosition(ticket, newSL, currentTP);
            }
         }
      }
      else if(positionType == POSITION_TYPE_SELL)
      {
         double profit = openPrice - tick.ask;
         if(profit >= BreakEvenTrigger * point)
         {
            double newSL = openPrice - BreakEvenOffset * point;
            if(newSL < currentSL || currentSL == 0)
            {
               ModifyPosition(ticket, newSL, currentTP);
            }
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Modify Position                                                  |
//+------------------------------------------------------------------+
void ModifyPosition(ulong ticket, double sl, double tp)
{
   MqlTradeRequest request = {};
   MqlTradeResult result = {};
   
   int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   sl = NormalizeDouble(sl, digits);
   tp = NormalizeDouble(tp, digits);
   
   double point = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   double stopLevel = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * point;
   
   if(sl > 0)
   {
      MqlTick tick;
      SymbolInfoTick(_Symbol, tick);
      if(MathAbs(sl - tick.bid) < stopLevel || MathAbs(sl - tick.ask) < stopLevel) 
      {
         return;
      }
   }
   
   if(tp > 0)
   {
      MqlTick tick;
      SymbolInfoTick(_Symbol, tick);
      if(MathAbs(tp - tick.bid) < stopLevel || MathAbs(tp - tick.ask) < stopLevel) 
      {
         return;
      }
   }
   
   request.action = TRADE_ACTION_SLTP;
   request.symbol = _Symbol;
   request.position = ticket;
   request.sl = sl;
   request.tp = tp;
   request.magic = MagicNumber;
   
   if(OrderSend(request, result))
   {
      if(DebugMode) Print("Position modified. SL: ", sl, " TP: ", tp);
   }
   else
   {
      if(DebugMode) Print("Modify failed. Error: ", result.retcode);
   }
}

//+------------------------------------------------------------------+
//| Normalize Lot Size                                               |
//+------------------------------------------------------------------+
double NormalizeLot(double lots)
{
   double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double lotStep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   
   if(minLot <= 0) minLot = 0.01;
   if(maxLot <= 0) maxLot = 100;
   if(lotStep <= 0) lotStep = 0.01;
   
   lots = MathMax(minLot, MathMin(maxLot, lots));
   lots = MathRound(lots / lotStep) * lotStep;
   lots = NormalizeDouble(lots, 2);
   
   return lots;
}

//+------------------------------------------------------------------+
//| Refresh Rates                                                    |
//+------------------------------------------------------------------+
void RefreshRates()
{
   MqlTick tick;
   SymbolInfoTick(_Symbol, tick);
}
//+------------------------------------------------------------------+
