
//+------------------------------------------------------------------+
//|                                                   EA_DekWat.mq5  |
//|                                           EA เด็กวัด Edition v1.08 |
//|                                     Developer Line ID: thaizheng |
//+------------------------------------------------------------------+
#property copyright "EA เด็กวัด | Line: thaizheng"
#property link      ""
#property version   "1.08"

#include <Trade\Trade.mqh>

// ========== 🚀 00. CORE / TRADE MAIN ===========
input group "=== 00. CORE / TRADE MAIN ==="
input int    MagicNumber = 12345;
input int    ModeTrade   = 1;

// ========== 💰 02. LOT / MONEY MANAGEMENT ==========
input group "=== 02. LOT / MONEY MANAGEMENT ==="
input bool   AutoLot       = false;
input double Lots          = 0.01;
input int    MM            = 1000;
input double Multiply      = 1.5;
input int    TrailingStop  = 80;

// ========== 🕯️ 03. CANDLE FILTER ==========
input group "=== 03. CANDLE FILTER ==="
input int    BodySize = 100;

// ========== ⚡ 04. VELOCITY FILTER ==========
input group "=== 04. VELOCITY FILTER ==="
input bool   UseVelocity      = true;
input int    VelocityTime     = 7;
input double VolatilityLim    = 50.0; 

// ========== 📈 05. MOVING AVERAGE ==========
input group "=== 05. MOVING AVERAGE ==="
input int    MA1        = 1;
input int    MA2        = 25;
input ENUM_MA_METHOD MA_METHOD1 = MODE_SMA;
input ENUM_APPLIED_PRICE MA_PRICE1 = PRICE_CLOSE;

// ========== 📊 06. STOCHASTIC FILTER ==========
input group "=== 06. STOCHASTIC FILTER ==="
input bool   UseStochFilter   = true;
input int    Stoch_K          = 5;
input int    Stoch_D          = 3;
input int    Stoch_Slowing    = 3;
input double Stoch_Overbought = 80.0; 
input double Stoch_Oversold   = 20.0; 

// ========== 🎯 07. BASKET CLOSE & RECOVERY TARGET ==="
input group "=== 07. BASKET CLOSE & RECOVERY TARGET ==="
input bool   BT_Enable                = true;
input double BT_CloseProfitMoney      = 5.0;  // เป้ากำไรเทรดปกติ (มีไม้เดียว)
input double Recovery_CloseTarget     = 0.1;  // เป้ากำไรรวบเมื่อมีไม้แก้

// ========== 🏆 08. DAILY PROFIT TARGET ==="
input group "=== 08. DAILY PROFIT TARGET ==="
input bool   UseDailyTarget           = true; 
input double DailyProfitTarget        = 20.0; 

// ========== 🛑 09. DRAWDOWN PROTECTION ==="
input group "=== 09. DRAWDOWN PROTECTION ==="
input bool   UseMaxDDPercent          = true; 
input double MaxDDPercent             = 10.0; 

// ========== 🤖 11. SYSTEMATIC RECOVERY ==========
input group "=== 11. SYSTEMATIC RECOVERY ==="
input bool   Recovery_Enable          = true;
input int    Recovery_Points          = 500;   
input double Recovery_LotMultiplier   = 1.5;
input int    Recovery_MaxOrders       = 8;
input bool   Recovery_UseSmartFilter  = true;  

//--- Global Variables
CTrade         trade;
int            ma2_handle;
int            rsi_handle; 
int            stoch_handle; 
double         ma2_buffer[];
double         rsi_buffer[]; 
double         stoch_buffer[]; 
datetime       last_tick_time;
double         last_tick_price;
int            lastDayTargetReached = -1; 
int            lastDayDDReached     = -1; 
string         currentEAStatus      = "กำลังเตรียมความพร้อม...";

//+------------------------------------------------------------------+
//| ฟังก์ชันสร้าง UI Objects                                           |
//+------------------------------------------------------------------+
void CreateRect(string name, int x, int y, int w, int h, color bg_color)
  {
   if(ObjectFind(0, name) < 0) ObjectCreate(0, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, h);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg_color);
   ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clrNONE);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
  }

void CreateLabel(string name, int x, int y, string text, int size, color clr, string font="Tahoma", bool bold=false)
  {
   if(ObjectFind(0, name) < 0) ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, size);
   ObjectSetString(0, name, OBJPROP_FONT, font);
   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
  }

void UpdateDashboard(double todayProfit, double ddPercent, string statusStr)
  {
   // สร้างพื้นหลัง (สีดำ โปร่งแสงเล็กน้อย)
   CreateRect("DekWat_BG", 20, 20, 280, 150, clrBlack);
   
   // หัวข้อ EA
   CreateLabel("DekWat_Title", 35, 30, "🔰 EA เด็กวัด (Systematic Recovery)", 11, clrGold, "Trebuchet MS");
   
   // กำไรวันนี้
   color profitColor = (todayProfit >= 0) ? clrLime : clrRed;
   CreateLabel("DekWat_Profit", 35, 60, "💰 กำไรวันนี้ : " + DoubleToString(todayProfit, 2) + " USD", 10, profitColor, "Arial");
   
   // Drawdown
   color ddColor = (ddPercent > 5.0) ? clrOrangeRed : clrWhite; 
   CreateLabel("DekWat_DD", 35, 85, "📉 Drawdown : " + DoubleToString(ddPercent, 2) + " %", 10, ddColor, "Arial");
   
   // สถานะ EA
   CreateLabel("DekWat_Status", 35, 110, "⚙️ สถานะ : " + statusStr, 10, clrDeepSkyBlue, "Arial");
   
   // เครดิต (Line ID)
   CreateLabel("DekWat_Credit", 35, 140, "© Developer Line ID : thaizheng", 9, clrGray, "Arial");
   
   ChartRedraw();
  }

//+------------------------------------------------------------------+
//| Expert initialization / deinitialization                         |
//+------------------------------------------------------------------+
int OnInit()
  {
   trade.SetExpertMagicNumber(MagicNumber);
   
   ma2_handle = iMA(_Symbol, PERIOD_CURRENT, MA2, 0, MA_METHOD1, MA_PRICE1);
   rsi_handle = iRSI(_Symbol, PERIOD_CURRENT, 9, PRICE_CLOSE); 
   stoch_handle = iStochastic(_Symbol, PERIOD_CURRENT, Stoch_K, Stoch_D, Stoch_Slowing, MODE_SMA, STO_LOWHIGH); 
   
   if(ma2_handle == INVALID_HANDLE || rsi_handle == INVALID_HANDLE || stoch_handle == INVALID_HANDLE) return(INIT_FAILED);
   
   ArraySetAsSeries(ma2_buffer, true);
   ArraySetAsSeries(rsi_buffer, true);
   ArraySetAsSeries(stoch_buffer, true);
   
   last_tick_time = TimeCurrent();
   last_tick_price = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   
   Comment(""); // ลบ Comment เดิมทิ้ง ป้องกันการทับซ้อนกับ UI ใหม่
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason) 
  { 
   IndicatorRelease(ma2_handle); 
   IndicatorRelease(rsi_handle);
   IndicatorRelease(stoch_handle);
   Comment(""); 
   ObjectsDeleteAll(0, "DekWat_"); // ลบหน้าต่าง UI ออกเมื่อปิด EA
   ChartRedraw();
  }

//+------------------------------------------------------------------+
//| Helper Functions (คำนวณกำไร / ตรวจสอบสัญญาณ)                        |
//+------------------------------------------------------------------+
double GetDailyClosedProfit()
  {
   double profit = 0;
   datetime now = TimeCurrent();
   MqlDateTime dt;
   TimeToStruct(now, dt);
   dt.hour = 0; dt.min = 0; dt.sec = 0;
   datetime startOfDay = StructToTime(dt);
   
   if(HistorySelect(startOfDay, now))
     {
      int deals = HistoryDealsTotal();
      for(int i = 0; i < deals; i++)
        {
         ulong deal_ticket = HistoryDealGetTicket(i);
         if(HistoryDealGetInteger(deal_ticket, DEAL_MAGIC) == MagicNumber &&
            HistoryDealGetString(deal_ticket, DEAL_SYMBOL) == _Symbol)
           {
            profit += HistoryDealGetDouble(deal_ticket, DEAL_PROFIT);
            profit += HistoryDealGetDouble(deal_ticket, DEAL_SWAP);
            profit += HistoryDealGetDouble(deal_ticket, DEAL_COMMISSION);
           }
        }
     }
   return profit;
  }

double GetFloatingProfit()
  {
   double profit = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(PositionSelectByTicket(ticket) && PositionGetInteger(POSITION_MAGIC) == MagicNumber && PositionGetString(POSITION_SYMBOL) == _Symbol)
        {
         profit += PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP) + PositionGetDouble(POSITION_COMMISSION);
        }
     }
   return profit;
  }

bool CheckVelocity(ENUM_ORDER_TYPE type)
  {
   datetime currentTime = TimeCurrent();
   double currentBid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double currentAsk = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   
   if((currentTime - last_tick_time) <= VelocityTime)
     {
      double pointDiff = 0;
      if(type == ORDER_TYPE_BUY)       pointDiff = (currentAsk - last_tick_price) / _Point;
      else if(type == ORDER_TYPE_SELL) pointDiff = (last_tick_price - currentBid) / _Point;
      
      if(pointDiff >= VolatilityLim)
        {
         last_tick_time = currentTime;
         last_tick_price = (type == ORDER_TYPE_BUY) ? currentAsk : currentBid;
         return true; 
        }
     }
   else
     {
      last_tick_time = currentTime;
      last_tick_price = (type == ORDER_TYPE_BUY) ? currentAsk : currentBid;
     }
   return false;
  }

bool CheckBuySignal()
  {
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   bool isUptrend = (ask > ma2_buffer[0]);
   double bodySize = (iClose(_Symbol, PERIOD_CURRENT, 1) - iOpen(_Symbol, PERIOD_CURRENT, 1)) / _Point; 
   bool isCandleBigEnough = (bodySize >= BodySize); 
   bool isVelocityHigh = true;
   if(UseVelocity) isVelocityHigh = CheckVelocity(ORDER_TYPE_BUY); 
   
   bool isNotOverbought = true;
   if(UseStochFilter)
     {
      if(CopyBuffer(stoch_handle, MAIN_LINE, 0, 1, stoch_buffer) > 0)
        {
         if(stoch_buffer[0] >= Stoch_Overbought) isNotOverbought = false; 
        }
     }
   return (isUptrend && isCandleBigEnough && isVelocityHigh && isNotOverbought);
  }

bool CheckSellSignal()
  {
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   bool isDowntrend = (bid < ma2_buffer[0]);
   double bodySize = (iOpen(_Symbol, PERIOD_CURRENT, 1) - iClose(_Symbol, PERIOD_CURRENT, 1)) / _Point; 
   bool isCandleBigEnough = (bodySize >= BodySize); 
   bool isVelocityHigh = true;
   if(UseVelocity) isVelocityHigh = CheckVelocity(ORDER_TYPE_SELL); 
   
   bool isNotOversold = true;
   if(UseStochFilter)
     {
      if(CopyBuffer(stoch_handle, MAIN_LINE, 0, 1, stoch_buffer) > 0)
        {
         if(stoch_buffer[0] <= Stoch_Oversold) isNotOversold = false; 
        }
     }
   return (isDowntrend && isCandleBigEnough && isVelocityHigh && isNotOversold);
  }

void ProcessSystematicRecovery()
  {
   if(!Recovery_Enable) return;
   
   if(CopyBuffer(rsi_handle, 0, 0, 2, rsi_buffer) <= 0) return;
   double currentRSI = rsi_buffer[0];

   int buyCount = 0, sellCount = 0;
   double lastBuyPrice = 0, lastSellPrice = 0;
   double lastBuyLot = 0, lastSellLot = 0;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(PositionSelectByTicket(ticket) && PositionGetInteger(POSITION_MAGIC) == MagicNumber && PositionGetString(POSITION_SYMBOL) == _Symbol)
        {
         double openPrice = PositionGetDouble(POSITION_PRICE_OPEN);
         double volume = PositionGetDouble(POSITION_VOLUME);

         if(PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY)
           {
            buyCount++;
            if(lastBuyPrice == 0 || openPrice < lastBuyPrice) { lastBuyPrice = openPrice; lastBuyLot = volume; }
           }
         else if(PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_SELL)
           {
            sellCount++;
            if(lastSellPrice == 0 || openPrice > lastSellPrice) { lastSellPrice = openPrice; lastSellLot = volume; }
           }
        }
     }

   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double point = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   double distance = Recovery_Points * point;

   if(buyCount > 0 && buyCount < Recovery_MaxOrders && (lastBuyPrice - ask) >= distance)
     {
      bool allowRecovery = true;
      if(Recovery_UseSmartFilter)
        {
         bool isRSIReady = (currentRSI < 30.0);
         bool isBullishCandle = (iClose(_Symbol, PERIOD_CURRENT, 1) > iOpen(_Symbol, PERIOD_CURRENT, 1));
         if(!isRSIReady || !isBullishCandle) allowRecovery = false;
        }

      if(allowRecovery)
        {
         double newLot = NormalizeDouble(lastBuyLot * Recovery_LotMultiplier, 2);
         trade.Buy(newLot, _Symbol, ask, 0, 0, "Systematic Recovery Buy");
        }
     }

   if(sellCount > 0 && sellCount < Recovery_MaxOrders && (bid - lastSellPrice) >= distance)
     {
      bool allowRecovery = true;
      if(Recovery_UseSmartFilter)
        {
         bool isRSIReady = (currentRSI > 70.0);
         bool isBearishCandle = (iClose(_Symbol, PERIOD_CURRENT, 1) < iOpen(_Symbol, PERIOD_CURRENT, 1));
         if(!isRSIReady || !isBearishCandle) allowRecovery = false;
        }

      if(allowRecovery)
        {
         double newLot = NormalizeDouble(lastSellLot * Recovery_LotMultiplier, 2);
         trade.Sell(newLot, _Symbol, bid, 0, 0, "Systematic Recovery Sell");
        }
     }
  }

void CloseAllPositionsByType(ENUM_POSITION_TYPE type)
  {
   int maxRetries = 5; 
   for(int attempt = 1; attempt <= maxRetries; attempt++)
     {
      int remainingOrders = 0;
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         ulong ticket = PositionGetTicket(i);
         if(PositionSelectByTicket(ticket))
           {
            if(PositionGetInteger(POSITION_MAGIC) == MagicNumber && 
               PositionGetString(POSITION_SYMBOL) == _Symbol &&
               PositionGetInteger(POSITION_TYPE) == type)
              {
               remainingOrders++;
               trade.PositionClose(ticket);
              }
           }
        }
      if(remainingOrders == 0) break;
      Sleep(100);
     }
  }

//+------------------------------------------------------------------+
//| จัดการกำไร, Trailing Stop และปิดออเดอร์                              |
//+------------------------------------------------------------------+
void ManageOpenPositions()
  {
   double totalBuyNetProfit = 0;
   double totalSellNetProfit = 0;
   int buyCount = 0;
   int sellCount = 0;
   
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(PositionSelectByTicket(ticket) && PositionGetInteger(POSITION_MAGIC) == MagicNumber && PositionGetString(POSITION_SYMBOL) == _Symbol)
        {
         double netProfit = PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP) + PositionGetDouble(POSITION_COMMISSION);
         if(PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY)
           {
            totalBuyNetProfit += netProfit;
            buyCount++;
           }
         else if(PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_SELL)
           {
            totalSellNetProfit += netProfit;
            sellCount++;
           }
        }
     }

   if(TrailingStop > 0)
     {
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         ulong ticket = PositionGetTicket(i);
         if(PositionSelectByTicket(ticket) && PositionGetInteger(POSITION_MAGIC) == MagicNumber && PositionGetString(POSITION_SYMBOL) == _Symbol)
           {
            double currentSL = PositionGetDouble(POSITION_SL);
            double openPrice = PositionGetDouble(POSITION_PRICE_OPEN);
            double point = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
            
            bool canTrailBuy = (buyCount == 1) || (buyCount > 1 && totalBuyNetProfit > 0.01);
            bool canTrailSell = (sellCount == 1) || (sellCount > 1 && totalSellNetProfit > 0.01);
            
            if(PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY && canTrailBuy)
              {
               double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
               if(bid - openPrice > TrailingStop * point)
                 {
                  double newSL = bid - (TrailingStop * point);
                  if(newSL > currentSL || currentSL == 0) trade.PositionModify(ticket, newSL, PositionGetDouble(POSITION_TP));
                 }
              }
            else if(PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_SELL && canTrailSell)
              {
               double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
               if(openPrice - ask > TrailingStop * point)
                 {
                  double newSL = ask + (TrailingStop * point);
                  if(newSL < currentSL || currentSL == 0) trade.PositionModify(ticket, newSL, PositionGetDouble(POSITION_TP));
                 }
              }
           }
        }
     }
     
   if(BT_Enable)
     {
      double currentBuyTarget = (buyCount > 1) ? Recovery_CloseTarget : BT_CloseProfitMoney;
      double currentSellTarget = (sellCount > 1) ? Recovery_CloseTarget : BT_CloseProfitMoney;

      if(buyCount > 0 && totalBuyNetProfit >= currentBuyTarget) CloseAllPositionsByType(POSITION_TYPE_BUY);
      if(sellCount > 0 && totalSellNetProfit >= currentSellTarget) CloseAllPositionsByType(POSITION_TYPE_SELL);
     }
     
   // --- กำหนดข้อความสถานะ EA ---
   if(buyCount > 0 && sellCount > 0) currentEAStatus = "Hedge (B:" + IntegerToString(buyCount) + " S:" + IntegerToString(sellCount) + ")";
   else if(buyCount > 0) currentEAStatus = "กำลังเคลียร์ไม้ BUY (" + IntegerToString(buyCount) + " ออเดอร์)";
   else if(sellCount > 0) currentEAStatus = "กำลังเคลียร์ไม้ SELL (" + IntegerToString(sellCount) + " ออเดอร์)";
   else currentEAStatus = "⏳ กำลังรอสัญญาณเข้าเทรด...";
  }

//+------------------------------------------------------------------+
//| Main OnTick                                                      |
//+------------------------------------------------------------------+
void OnTick()
  {
   if(CopyBuffer(ma2_handle, 0, 0, 2, ma2_buffer) <= 0) return;

   datetime now = TimeCurrent();
   MqlDateTime dt;
   TimeToStruct(now, dt);

   double todayClosed = GetDailyClosedProfit();
   double currentFloating = GetFloatingProfit();
   double totalToday = todayClosed + currentFloating;
   double currentBalance = AccountInfoDouble(ACCOUNT_BALANCE);

   // --- คำนวณ % Drawdown ---
   double currentDDPercent = 0;
   if(currentFloating < 0 && currentBalance > 0)
     {
      currentDDPercent = (MathAbs(currentFloating) / currentBalance) * 100.0;
     }

   // --- ตรวจสอบ Drawdown (%) ---
   if(UseMaxDDPercent && dt.day_of_year != lastDayDDReached)
     {
      if(currentDDPercent >= MaxDDPercent)
        {
         CloseAllPositionsByType(POSITION_TYPE_BUY);
         CloseAllPositionsByType(POSITION_TYPE_SELL);
         lastDayDDReached = dt.day_of_year;
        }
     }

   // --- ตรวจสอบเป้าหมายรายวัน (Daily Profit Target) ---
   if(UseDailyTarget && dt.day_of_year != lastDayTargetReached)
     {
      if(totalToday >= DailyProfitTarget)
        {
         CloseAllPositionsByType(POSITION_TYPE_BUY);
         CloseAllPositionsByType(POSITION_TYPE_SELL);
         lastDayTargetReached = dt.day_of_year;
        }
     }
     
   // --- อัปเดตสถานะและหยุดเทรดหากชนเป้าหรือชน DD ---
   if(UseDailyTarget && dt.day_of_year == lastDayTargetReached)
     {
      currentEAStatus = "✅ หยุดเทรด (ทำกำไรถึงเป้าหมายรายวันแล้ว)";
      UpdateDashboard(totalToday, currentDDPercent, currentEAStatus);
      return; 
     }
     
   if(UseMaxDDPercent && dt.day_of_year == lastDayDDReached)
     {
      currentEAStatus = "🛑 หยุดเทรด (ชน Max Drawdown พักพอร์ต)";
      UpdateDashboard(totalToday, currentDDPercent, currentEAStatus);
      return; 
     }

   // --- อัปเดตการจัดการออเดอร์และการแสดงผล ---
   ManageOpenPositions();
   UpdateDashboard(totalToday, currentDDPercent, currentEAStatus);

   // --- เปิดออเดอร์ใหม่ ---
   if(PositionsTotal() == 0)
     {
      double currentLot = Lots;
      if(AutoLot && MM > 0) currentLot = NormalizeDouble((AccountInfoDouble(ACCOUNT_BALANCE) / MM) * Lots, 2);

      if(CheckBuySignal())      trade.Buy(currentLot, _Symbol, SymbolInfoDouble(_Symbol, SYMBOL_ASK), 0, 0, "เด็กวัด Buy");
      else if(CheckSellSignal()) trade.Sell(currentLot, _Symbol, SymbolInfoDouble(_Symbol, SYMBOL_BID), 0, 0, "เด็กวัด Sell");
     }
   else 
     {
      ProcessSystematicRecovery();
     }
  }
//+------------------------------------------------------------------+
