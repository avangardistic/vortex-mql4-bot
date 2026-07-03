//+------------------------------------------------------------------+
//|                                                  VortexTrend.mq4 |
//|                                     Copyright 2026, Hossein Parasteh |
//|                                             https://github.com/avangardistic |
//+------------------------------------------------------------------+
#property strict
#property copyright "Copyright 2026, Hossein Parasteh"
#property link      "https://github.com/avangardistic"
#property version   "2.60"

//+------------------------------------------------------------------+
//| Input Parameters                                                 |
//+------------------------------------------------------------------+
input int    VortexLength     = 30;        // Vortex Indicator Length
input int    EMALength        = 10;        // EMA Length for VI+ and VI-
input double MinimumSpread    = 0.0;       // Minimum Spread between EMAs (0 = disabled)
input double Lots             = 0.10;      // Fixed Lot Size
input int    StopLoss         = 300;       // Stop Loss in Points
input int    TakeProfit       = 600;       // Take Profit in Points
input bool   ReverseMode      = true;      // Reverse Mode (Close & Reverse)
input bool   UseTrailing      = true;      // Use Trailing Stop
input int    TrailingStop     = 250;       // Trailing Stop in Points
input bool   UseBreakEven     = true;      // Use Break Even
input int    BreakEvenTrigger = 250;       // Break Even Trigger in Points
input int    BreakEvenOffset  = 10;        // Break Even Offset in Points
input int    MaxSpread        = 20;        // Maximum Spread Allowed
input int    Slippage         = 5;         // Slippage in Points
input int    MagicNumber      = 2026001;   // EA Magic Number
input bool   DebugMode        = false;     // Enable Debug Logging

//+------------------------------------------------------------------+
//| Time Filter Input Parameters                                     |
//+------------------------------------------------------------------+
input bool   UseTimeFilter    = false;     // Enable Time Filter
input int    StartHour        = 8;         // Start Hour (0-23)
input int    StartMinute      = 0;         // Start Minute (0-59)
input int    EndHour          = 20;        // End Hour (0-23)
input int    EndMinute        = 0;         // End Minute (0-59)
input bool   UseDayFilter     = false;     // Enable Day Filter
input bool   TradeMonday      = true;      // Trade on Monday
input bool   TradeTuesday     = true;      // Trade on Tuesday
input bool   TradeWednesday   = true;      // Trade on Wednesday
input bool   TradeThursday    = true;      // Trade on Thursday
input bool   TradeFriday      = true;      // Trade on Friday
input bool   TradeSaturday    = false;     // Trade on Saturday
input bool   TradeSunday      = false;     // Trade on Sunday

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

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   int barsCount = Bars;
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
   
   lastBarTime = 0;
   lastSignalTime = 0;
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
   Print("  Vortex EA v2.6 - Open Source (MIT License)");
   Print("  Author: Hossein Parasteh");
   Print("  GitHub: https://github.com/avangardistic");
   Print("==================================================");
   Print("Bars: ", barsCount, " VortexLength: ", VortexLength, " EMALength: ", EMALength);
   Print("Magic Number: ", MagicNumber);
   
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
   
   bool newBar = (Time[0] != lastBarTime);
   if(newBar)
   {
      lastBarTime = Time[0];
      signalProcessed = false;
      
      if(DebugMode) Print("========== New Candle: ", TimeToString(lastBarTime), " ==========");
      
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
   
   // Extract hour and minute
   int currentHour = TimeHour(currentTime);
   int currentMinute = TimeMinute(currentTime);
   int currentDayOfWeek = TimeDayOfWeek(currentTime); // 1=Monday, 7=Sunday
   
   // Check Time Filter
   if(UseTimeFilter)
   {
      int currentTimeInMinutes = currentHour * 60 + currentMinute;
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
      switch(currentDayOfWeek)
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
   int barsCount = Bars;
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
         double highDiff = High[idx] - Low[idx-1];
         double lowDiff = Low[idx] - High[idx-1];
         
         vmPlusSum += MathAbs(highDiff);
         vmMinusSum += MathAbs(lowDiff);
         
         // True Range for each bar in period
         double tr = MathMax(High[idx], Close[idx+1]) - MathMin(Low[idx], Close[idx+1]);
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
   
   for(int i = OrdersTotal() - 1; i >= 0; i--)
   {
      if(OrderSelect(i, SELECT_BY_POS, MODE_TRADES))
      {
         if(OrderMagicNumber() == MagicNumber && OrderSymbol() == Symbol())
         {
            if(OrderType() == OP_BUY) hasBuyPosition = true;
            if(OrderType() == OP_SELL) hasSellPosition = true;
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
   
   if(Time[1] == lastSignalTime) 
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
      lastSignalTime = Time[1];
   }
}

//+------------------------------------------------------------------+
//| Execute Trades                                                   |
//+------------------------------------------------------------------+
void ExecuteTrades()
{
   if(!IsTradeAllowed()) 
   {
      if(DebugMode) Print("Trade not allowed");
      return;
   }
   
   if(IsTradeContextBusy()) 
   {
      if(DebugMode) Print("Trade context busy");
      return;
   }
   
   int spread = (int)MarketInfo(Symbol(), MODE_SPREAD);
   if(spread > MaxSpread) 
   {
      if(DebugMode) Print("Spread too high: ", spread);
      return;
   }
   
   if(isBuySignal)
   {
      if(ReverseMode && hasSellPosition)
      {
         if(DebugMode) Print("Closing SELL for reverse mode");
         if(ClosePosition(OP_SELL))
         {
            Sleep(100);
            RefreshRates();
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
         OpenOrder(OP_BUY);
      }
   }
   else if(isSellSignal)
   {
      if(ReverseMode && hasBuyPosition)
      {
         if(DebugMode) Print("Closing BUY for reverse mode");
         if(ClosePosition(OP_BUY))
         {
            Sleep(100);
            RefreshRates();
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
         OpenOrder(OP_SELL);
      }
   }
}

//+------------------------------------------------------------------+
//| Open Order                                                       |
//+------------------------------------------------------------------+
void OpenOrder(int cmd)
{
   retryCount = 0;
   bool success = false;
   string cmdStr = (cmd == OP_BUY) ? "BUY" : "SELL";
   
   while(retryCount < 5 && !success)
   {
      RefreshRates();
      
      double price = (cmd == OP_BUY) ? Ask : Bid;
      double sl = 0;
      double tp = 0;
      
      if(price <= 0) 
      {
         Print("Invalid price");
         return;
      }
      
      if(StopLoss > 0)
      {
         sl = (cmd == OP_BUY) ? price - StopLoss * Point : price + StopLoss * Point;
         sl = NormalizeDouble(sl, Digits);
      }
      
      if(TakeProfit > 0)
      {
         tp = (cmd == OP_BUY) ? price + TakeProfit * Point : price - TakeProfit * Point;
         tp = NormalizeDouble(tp, Digits);
      }
      
      double stopLevel = MarketInfo(Symbol(), MODE_STOPLEVEL) * Point;
      double minDist = MathMax(stopLevel * 2, Point * 10);
      
      if(sl > 0)
      {
         if(cmd == OP_BUY && price - sl < minDist) 
         {
            sl = price - minDist;
         }
         if(cmd == OP_SELL && sl - price < minDist) 
         {
            sl = price + minDist;
         }
      }
      
      if(tp > 0)
      {
         if(cmd == OP_BUY && tp - price < minDist) 
         {
            tp = price + minDist;
         }
         if(cmd == OP_SELL && price - tp < minDist) 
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
      
      int ticket = OrderSend(Symbol(), cmd, lot, price, Slippage, sl, tp, 
                             "Vortex", MagicNumber, 0, clrNONE);
      
      if(ticket > 0)
      {
         Print("Order opened! ", cmdStr, " Ticket: ", ticket);
         success = true;
         return;
      }
      
      int error = GetLastError();
      Print("OrderSend failed. Error: ", error, " Retry: ", retryCount + 1);
      
      if(error == ERR_TRADE_CONTEXT_BUSY || error == ERR_SERVER_BUSY || 
         error == ERR_PRICE_CHANGED || error == ERR_BROKER_BUSY ||
         error == ERR_REQUOTE)
      {
         Sleep(500);
         retryCount++;
         continue;
      }
      
      if(error == ERR_NOT_ENOUGH_MONEY || error == ERR_INVALID_PRICE_PARAM ||
         error == ERR_INVALID_STOPS || error == ERR_INVALID_TRADE_VOLUME ||
         error == ERR_MARKET_CLOSED)
      {
         Print("Critical error");
         break;
      }
      
      retryCount++;
   }
}

//+------------------------------------------------------------------+
//| Close Position                                                   |
//+------------------------------------------------------------------+
bool ClosePosition(int cmd)
{
   retryCount = 0;
   bool success = false;
   string cmdStr = (cmd == OP_BUY) ? "BUY" : "SELL";
   
   while(retryCount < 5 && !success)
   {
      RefreshRates();
      
      for(int i = OrdersTotal() - 1; i >= 0; i--)
      {
         if(OrderSelect(i, SELECT_BY_POS, MODE_TRADES))
         {
            if(OrderMagicNumber() == MagicNumber && OrderSymbol() == Symbol() && OrderType() == cmd)
            {
               double price = (cmd == OP_BUY) ? Bid : Ask;
               success = OrderClose(OrderTicket(), OrderLots(), price, Slippage, clrNONE);
               
               if(success)
               {
                  Print("Position closed. ", cmdStr, " Ticket: ", OrderTicket());
                  return true;
               }
               
               int error = GetLastError();
               Print("Close failed. Error: ", error, " Retry: ", retryCount + 1);
               
               if(error == ERR_TRADE_CONTEXT_BUSY || error == ERR_SERVER_BUSY || 
                  error == ERR_PRICE_CHANGED || error == ERR_REQUOTE)
               {
                  Sleep(500);
                  retryCount++;
                  continue;
               }
               
               break;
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
   for(int i = OrdersTotal() - 1; i >= 0; i--)
   {
      if(OrderSelect(i, SELECT_BY_POS, MODE_TRADES))
      {
         if(OrderMagicNumber() == MagicNumber && OrderSymbol() == Symbol())
         {
            if(UseTrailing && TrailingStop > 0)
            {
               ApplyTrailingStop(OrderTicket(), OrderType(), OrderOpenPrice());
            }
            
            if(UseBreakEven && BreakEvenTrigger > 0)
            {
               ApplyBreakEven(OrderTicket(), OrderType(), OrderOpenPrice(), OrderStopLoss());
            }
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Apply Trailing Stop                                              |
//+------------------------------------------------------------------+
void ApplyTrailingStop(int ticket, int cmd, double openPrice)
{
   RefreshRates();
   
   if(OrderSelect(ticket, SELECT_BY_TICKET))
   {
      double currentSL = OrderStopLoss();
      double currentTP = OrderTakeProfit();
      double newSL = 0;
      double currentPrice = (cmd == OP_BUY) ? Bid : Ask;
      
      if(cmd == OP_BUY)
      {
         if(currentPrice - openPrice >= TrailingStop * Point)
         {
            newSL = currentPrice - TrailingStop * Point;
            if(newSL > currentSL)
            {
               ModifyOrder(ticket, newSL, currentTP);
            }
         }
      }
      else if(cmd == OP_SELL)
      {
         if(openPrice - currentPrice >= TrailingStop * Point)
         {
            newSL = currentPrice + TrailingStop * Point;
            if(newSL < currentSL || currentSL == 0)
            {
               ModifyOrder(ticket, newSL, currentTP);
            }
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Apply Break Even                                                 |
//+------------------------------------------------------------------+
void ApplyBreakEven(int ticket, int cmd, double openPrice, double currentSL)
{
   RefreshRates();
   
   if(OrderSelect(ticket, SELECT_BY_TICKET))
   {
      double currentPrice = (cmd == OP_BUY) ? Bid : Ask;
      double profit = (cmd == OP_BUY) ? currentPrice - openPrice : openPrice - currentPrice;
      double currentTP = OrderTakeProfit();
      
      if(profit >= BreakEvenTrigger * Point)
      {
         if(cmd == OP_BUY)
         {
            double newSL = openPrice + BreakEvenOffset * Point;
            if(newSL > currentSL || currentSL == 0)
            {
               ModifyOrder(ticket, newSL, currentTP);
            }
         }
         else if(cmd == OP_SELL)
         {
            double newSL = openPrice - BreakEvenOffset * Point;
            if(newSL < currentSL || currentSL == 0)
            {
               ModifyOrder(ticket, newSL, currentTP);
            }
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Modify Order                                                     |
//+------------------------------------------------------------------+
void ModifyOrder(int ticket, double sl, double tp)
{
   RefreshRates();
   
   if(OrderSelect(ticket, SELECT_BY_TICKET))
   {
      sl = NormalizeDouble(sl, Digits);
      tp = NormalizeDouble(tp, Digits);
      
      double stopLevel = MarketInfo(Symbol(), MODE_STOPLEVEL) * Point;
      
      if(sl > 0)
      {
         if(MathAbs(sl - Bid) < stopLevel || MathAbs(sl - Ask) < stopLevel) 
         {
            return;
         }
      }
      
      if(tp > 0)
      {
         if(MathAbs(tp - Bid) < stopLevel || MathAbs(tp - Ask) < stopLevel) 
         {
            return;
         }
      }
      
      if(OrderModify(ticket, OrderOpenPrice(), sl, tp, 0, clrNONE))
      {
         if(DebugMode) Print("Order modified. SL: ", sl, " TP: ", tp);
      }
   }
}

//+------------------------------------------------------------------+
//| Normalize Lot Size                                               |
//+------------------------------------------------------------------+
double NormalizeLot(double lots)
{
   double minLot = MarketInfo(Symbol(), MODE_MINLOT);
   double maxLot = MarketInfo(Symbol(), MODE_MAXLOT);
   double lotStep = MarketInfo(Symbol(), MODE_LOTSTEP);
   
   if(minLot <= 0) minLot = 0.01;
   if(maxLot <= 0) maxLot = 100;
   if(lotStep <= 0) lotStep = 0.01;
   
   lots = MathMax(minLot, MathMin(maxLot, lots));
   lots = MathRound(lots / lotStep) * lotStep;
   lots = NormalizeDouble(lots, 2);
   
   return lots;
}
//+------------------------------------------------------------------+
