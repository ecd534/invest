# Invest

![Invest market monitor](screenshot.png)

Terminal-style Omarchy desktop app named Invest for monitoring live market data in Brazilian
Real (BRL). It includes cryptocurrency prices from CoinGecko, with 24-hour,
1-month, six-month and one-year variation columns, plus a monthly trend chart
for the selected crypto. It also includes major exchange rates from
AwesomeAPI and the daily gold quote (`XAU/BRL`). The six-month column uses
CoinGecko's 200-day interval, the closest supported interval to six months.

This repo has two versions of the same app:

- `app/`: the Omarchy desktop app, in C++ and Qt 6.
- `web/`: the browser version, in plain HTML, CSS and JavaScript, with no build or install.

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

## Web version

Open `web/index.html` in Chrome, Firefox or Safari, or publish the `web/` folder
with GitHub Pages. It follows the browser language (Portuguese or English) and
uses the same shortcuts.

## Desktop app: build and install

```sh
cd app
bin/test
cmake --install build --prefix ~/.local
```

