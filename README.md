# Invest

![Invest market monitor](screenshot.png)

Terminal-style Omarchy desktop app named Invest for monitoring live market data in Brazilian
Real (BRL). It includes cryptocurrency prices from CoinGecko, with 24-hour,
1-month, six-month and one-year variation columns, plus a monthly trend chart
for the selected crypto. It also includes major exchange rates from
AwesomeAPI and the daily gold quote (`XAU/BRL`). The six-month column uses
CoinGecko's 200-day interval, the closest supported interval to six months.

## Shortcuts

| Key | Action |
| --- | --- |
| `C` | Crypto tab |
| `D` | Exchange tab |
| `O` | Gold tab |
| `R` | Refresh prices |
| `1`–`8` | Select an item in the current tab |
| `?` | Show or hide shortcuts |
| `Q` | Quit |

## Build and install

```sh
bin/test
cmake --install build --prefix ~/.local
```
