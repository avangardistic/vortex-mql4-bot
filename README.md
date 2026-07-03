# Vortex Trend EA - Professional MQL4 Expert Advisor

[![Version](https://img.shields.io/badge/version-2.60-blue.svg)](https://github.com/avangardistic/vortex-trend-ea)
[![MQL4](https://img.shields.io/badge/MQL4-Build%201400%2B-green.svg)](https://www.metatrader4.com)
[![License](https://img.shields.io/badge/license-Proprietary-red.svg)](LICENSE)

## 📊 Overview

**Vortex Trend EA** is a professional Expert Advisor for MetaTrader 4 that trades exclusively using the Pure Vortex Trend strategy with Russian Edition logic. This EA implements the complete Vortex Indicator with EMA crossovers, trend strength detection, and advanced trade management.

> ⚠️ **Important**: This is a commercial product with built-in license management. For licensing inquiries, contact the author.

## 🚀 Features

### Core Strategy
- **Pure Vortex Indicator** - Calculates VI+ and VI- using exact TradingView/Pine Script logic
- **EMA Crossovers** - Uses EMA(VI+) and EMA(VI-) for entry signals
- **Trend Strength Detection** - Identifies strong, sustainable trends
- **Flat Market Filter** - Adaptive spread threshold to avoid low-volatility periods
- **One Trade Per Trend** - Prevents multiple entries during the same trend

### Trade Management
- **Reverse Mode** - Close and reverse on opposite signals
- **Fixed Stop Loss & Take Profit** - Configurable risk management
- **Trailing Stop** - Classic trailing stop for profit protection
- **Break Even** - Move stop to break even after reaching target profit
- **Time & Day Filters** - Trade only during preferred sessions

### Technical Features
- **Tick-based Execution** - Real-time market monitoring
- **New Candle Only Signals** - Signals generated only on closed candles
- **No Repainting** - Reliable, stable signals
- **Lightweight & Optimized** - Minimal CPU usage
- **Built-in License System** - Time-based license management

## 📋 Requirements

- **MetaTrader 4** (Build 1400 or higher)
- **Windows** operating system
- **Internet connection** (for license verification)

## ⚙️ Installation

1. Download the `VortexTrend.mq4` or `VortexTrend.ex4` file
2. Open MetaTrader 4
3. Navigate to **File** → **Open Data Folder**
4. Go to **MQL4** → **Experts**
5. Copy the file to this directory
6. Restart MetaTrader 4 or refresh the Navigator (right-click → Refresh)
7. The EA will appear in the Navigator under **Expert Advisors**

## 🎛️ Configuration Parameters

### Vortex Settings
| Parameter | Default | Description |
|-----------|---------|-------------|
| `VortexLength` | 30 | Length of the Vortex Indicator |
| `EMALength` | 10 | EMA length for VI+ and VI- smoothing |
| `MinimumSpread` | 0.0 | Minimum spread between EMAs (0 = disabled) |

### Trade Management
| Parameter | Default | Description |
|-----------|---------|-------------|
| `Lots` | 0.10 | Fixed lot size |
| `StopLoss` | 300 | Stop loss in points |
| `TakeProfit` | 600 | Take profit in points |
| `ReverseMode` | true | Enable reverse mode on opposite signals |
| `UseTrailing` | true | Enable trailing stop |
| `TrailingStop` | 250 | Trailing stop distance in points |
| `UseBreakEven` | true | Enable break even |
| `BreakEvenTrigger` | 250 | Profit required to trigger break even |
| `BreakEvenOffset` | 10 | Offset from entry price after break even |

### Time Filters
| Parameter | Default | Description |
|-----------|---------|-------------|
| `UseTimeFilter` | false | Enable time-based filtering |
| `StartHour` | 8 | Trading start hour (0-23) |
| `StartMinute` | 0 | Trading start minute (0-59) |
| `EndHour` | 20 | Trading end hour (0-23) |
| `EndMinute` | 0 | Trading end minute (0-59) |
| `UseDayFilter` | false | Enable day-based filtering |
| `TradeMonday` | true | Trade on Monday |
| `TradeTuesday` | true | Trade on Tuesday |
| `TradeWednesday` | true | Trade on Wednesday |
| `TradeThursday` | true | Trade on Thursday |
| `TradeFriday` | true | Trade on Friday |
| `TradeSaturday` | false | Trade on Saturday |
| `TradeSunday` | false | Trade on Sunday |

### Risk & Execution
| Parameter | Default | Description |
|-----------|---------|-------------|
| `MaxSpread` | 20 | Maximum allowed spread |
| `Slippage` | 5 | Slippage tolerance in points |
| `MagicNumber` | 2026001 | Unique identifier for EA orders |
| `DebugMode` | false | Enable detailed logging |

## 📈 Trading Logic

### Entry Conditions

#### Buy Signal (All conditions must be met):
1. EMA(VI+) crosses above EMA(VI-)
2. EMA(VI+) is rising (current > previous)
3. Market is not flat (spread exceeds threshold)
4. No existing Buy trade (or ReverseMode enabled)

#### Sell Signal (All conditions must be met):
1. EMA(VI-) crosses above EMA(VI+)
2. EMA(VI-) is rising (current > previous)
3. Market is not flat (spread exceeds threshold)
4. No existing Sell trade (or ReverseMode enabled)

### Exit Rules
- **Close Buy**: When EMA(VI-) crosses above EMA(VI+)
- **Close Sell**: When EMA(VI+) crosses above EMA(VI-)

### Position Management
- **Fixed Stop Loss**: Closes position at predefined loss
- **Fixed Take Profit**: Closes position at predefined profit
- **Trailing Stop**: Activates after price moves in your favor
- **Break Even**: Moves stop to entry price after profit target reached

## 🔒 License Management

This EA includes a built-in license system:
- Time-based license (expires after specified date)
- License check performed at initialization and periodically
- Displays contact information when license expires
- Grace period warnings when near expiration

### License Expiration
When the license expires, the EA will:
1. Display a warning message on the chart
2. Show contact information in the Experts log
3. Stop trading operations
4. Continue to display the license message

## 🛠️ Technical Details

### Vortex Calculation
The EA implements the exact Pine Script logic:

```
TR = max(high, close[1]) - min(low, close[1])
VM+ = sum(abs(high - low[1]), length)
VM- = sum(abs(low - high[1]), length)
VI+ = VM+ / TR
VI- = VM- / TR
EMA+ = EMA(VI+, length)
EMA- = EMA(VI-, length)
```

### Performance Optimization
- **Arrays pre-allocated** - No dynamic resizing during runtime
- **Single calculation per bar** - Indicator values calculated once per new candle
- **Efficient loops** - Minimal iteration overhead
- **Memory management** - Proper array handling

## 📝 Debugging

Enable `DebugMode = true` to see detailed logging:

```
- Current EMA+ and EMA- values
- Previous EMA values for crossover detection
- Spread calculations
- Signal condition results
- Order execution details
- License status
- Time filter status
```

## ⚠️ Important Notes

1. **Not a free product** - This is a commercial EA with license management
2. **Data Quality** - Backtesting requires high-quality historical data
3. **Broker Compatibility** - Ensure your broker allows Expert Advisors
4. **Risk Management** - Always use appropriate risk management
5. **Market Conditions** - Strategy works best in trending markets

## 🔧 Troubleshooting

### Common Issues

#### EA doesn't trade
- Check `DebugMode` for error messages
- Verify license is valid
- Ensure time/day filters allow trading
- Check spread is within limits
- Verify sufficient bars for calculation

#### No signals generated
- Check EMA values are changing
- Ensure MinimumSpread is not too high
- Verify crossover conditions
- Check market volatility

#### OrderSend errors
- Check broker allows EA trading
- Verify stop levels are valid
- Check account balance
- Ensure trading context is not busy

## 📞 Support

- **Author**: Hossein Parasteh
- **GitHub**: [@avangardistic](https://github.com/avangardistic)
- **Email**: hossein.parasteh@example.com
- **Telegram**: @avangardistic

## 📜 Version History

### Version 2.60 (Current)
- Added license management system
- Improved EMA calculation
- Fixed array out of range errors
- Added time and day filters
- Optimized performance

### Version 2.50
- Fixed Vortex calculation logic
- Added comprehensive debug mode
- Improved signal generation

### Version 2.40
- Initial stable release
- Basic Vortex strategy implementation
- Standard trade management

## 📄 License

This software is proprietary and protected by copyright law. Unauthorized distribution, modification, or use is strictly prohibited.

---

**Disclaimer**: Trading foreign exchange on margin carries a high level of risk and may not be suitable for all investors. Past performance is not indicative of future results. The author is not responsible for any financial losses incurred while using this software.

---

© 2026 Avangardistic. All Rights Reserved.
