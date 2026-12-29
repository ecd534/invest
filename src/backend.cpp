#include "backend.h"

#include <QDateTime>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QScopeGuard>
#include <QUrl>
#include <QUrlQuery>

namespace {
double jsonNumber(const QJsonValue &value) {
    if (value.isString()) {
        bool ok = false;
        const double number = value.toString().trimmed().toDouble(&ok);
        return ok ? number : 0.0;
    }
    return value.toDouble();
}

const QStringList coinIds{"bitcoin", "ethereum", "solana", "binancecoin",
                          "ripple", "cardano", "dogecoin", "tether"};
const QStringList symbols{"BTC", "ETH", "SOL", "BNB", "XRP", "ADA", "DOGE", "USDT"};
const QStringList names{"Bitcoin", "Ethereum", "Solana", "BNB", "XRP", "Cardano", "Dogecoin", "Tether"};
const QStringList rateCodes{"USD", "EUR", "GBP", "JPY", "CHF", "CAD", "AUD"};
const QStringList rateNames{"Dólar Americano", "Euro", "Libra Esterlina", "Iene Japonês",
                            "Franco Suíço", "Dólar Canadense", "Dólar Australiano"};

}

Backend::Backend(QObject *parent) : QObject(parent) {
    QMetaObject::invokeMethod(this, &Backend::refresh, Qt::QueuedConnection);
}

void Backend::setLoading(bool loading) {
    if (m_loading == loading)
        return;
    m_loading = loading;
    emit loadingChanged();
}

void Backend::refresh() {
    if (m_loading)
        return;
    setLoading(true);
    m_error.clear();
    emit errorChanged();
    m_pendingReplies = 3;
    QVariantMap emptyCoin;
    emptyCoin["symbol"] = "--";
    emptyCoin["name"] = tr("Waiting for market data...");
    emptyCoin["price"] = 0.0;
    emptyCoin["change"] = 0.0;
    emptyCoin["change30d"] = 0.0;
    emptyCoin["change180d"] = 0.0;
    emptyCoin["change365d"] = 0.0;
    m_coins = QVariantList(coinIds.size(), emptyCoin);
    emit coinsChanged();

    QUrl cryptoUrl(QStringLiteral("https://api.coingecko.com/api/v3/coins/markets"));
    QUrlQuery cryptoQuery;
    cryptoQuery.addQueryItem("vs_currency", "brl");
    cryptoQuery.addQueryItem("ids", coinIds.join(','));
    cryptoQuery.addQueryItem("order", "market_cap_desc");
    cryptoQuery.addQueryItem("per_page", QString::number(coinIds.size()));
    cryptoQuery.addQueryItem("page", "1");
    cryptoQuery.addQueryItem("sparkline", "false");
    cryptoQuery.addQueryItem("price_change_percentage", "24h,30d,200d,1y");
    cryptoUrl.setQuery(cryptoQuery);

    QNetworkRequest cryptoRequest(cryptoUrl);
    cryptoRequest.setHeader(QNetworkRequest::UserAgentHeader, "invest/0.1");
    auto *cryptoReply = m_network.get(cryptoRequest);
    connect(cryptoReply, &QNetworkReply::finished, this, [this, cryptoReply] {
        const auto guard = qScopeGuard([cryptoReply] { cryptoReply->deleteLater(); });
        if (cryptoReply->error() != QNetworkReply::NoError) {
            if (m_error.isEmpty())
                m_error = cryptoReply->errorString();
            emit errorChanged();
            finishReply();
            return;
        }

        QJsonParseError parseError;
        const QJsonArray prices = QJsonDocument::fromJson(cryptoReply->readAll(), &parseError).array();
        if (parseError.error != QJsonParseError::NoError || prices.isEmpty()) {
            if (m_error.isEmpty())
                m_error = tr("The price service returned invalid data.");
            emit errorChanged();
            finishReply();
            return;
        }

        for (const QJsonValue &item : prices) {
            const QJsonObject coin = item.toObject();
            const int index = coinIds.indexOf(coin.value("id").toString());
            if (index < 0)
                continue;
            QVariantMap value;
            value["id"] = coin.value("id").toString();
            value["symbol"] = symbols.at(index);
            value["name"] = names.at(index);
            value["price"] = jsonNumber(coin.value("current_price"));
            value["change"] = jsonNumber(coin.value("price_change_percentage_24h_in_currency"));
            value["change30d"] = jsonNumber(coin.value("price_change_percentage_30d_in_currency"));
            // CoinGecko's long market interval is 200 days, the closest
            // supported interval to the requested six-month view.
            value["change180d"] = jsonNumber(coin.value("price_change_percentage_200d_in_currency"));
            value["change365d"] = jsonNumber(coin.value("price_change_percentage_1y_in_currency"));
            m_coins[index] = value;
        }
        emit coinsChanged();
        finishReply();
    });

    QUrl ratesUrl(QStringLiteral("https://economia.awesomeapi.com.br/json/last/") +
                  rateCodes.join("-BRL,") + "-BRL");
    auto *ratesReply = m_network.get(QNetworkRequest(ratesUrl));
    connect(ratesReply, &QNetworkReply::finished, this, [this, ratesReply] {
        const auto guard = qScopeGuard([ratesReply] { ratesReply->deleteLater(); });
        if (ratesReply->error() != QNetworkReply::NoError) {
            if (m_error.isEmpty())
                m_error = ratesReply->errorString();
            emit errorChanged();
            finishReply();
            return;
        }
        QJsonParseError parseError;
        const QJsonDocument document = QJsonDocument::fromJson(ratesReply->readAll(), &parseError);
        if (parseError.error != QJsonParseError::NoError || !document.isObject()) {
            if (m_error.isEmpty())
                m_error = tr("The exchange service returned invalid data.");
            emit errorChanged();
            finishReply();
            return;
        }
        QVariantList values;
        const QJsonObject quotes = document.object();
        for (int i = 0; i < rateCodes.size(); ++i) {
            const QJsonObject quote = quotes.value(rateCodes.at(i) + "BRL").toObject();
            if (quote.isEmpty())
                continue;
            QVariantMap value;
            value["symbol"] = rateCodes.at(i);
            value["name"] = rateNames.at(i);
            value["bid"] = jsonNumber(quote.value("bid"));
            value["ask"] = jsonNumber(quote.value("ask"));
            value["high"] = jsonNumber(quote.value("high"));
            value["low"] = jsonNumber(quote.value("low"));
            value["change"] = jsonNumber(quote.value("pctChange"));
            value["time"] = quote.value("create_date").toString();
            values.append(value);
        }
        if (values.isEmpty()) {
            if (m_error.isEmpty())
                m_error = tr("No exchange rates were returned.");
            emit errorChanged();
        } else {
            m_rates = values;
            emit ratesChanged();
        }
        finishReply();
    });

    QUrl goldUrl(QStringLiteral("https://economia.awesomeapi.com.br/json/last/XAU-BRL"));
    auto *goldReply = m_network.get(QNetworkRequest(goldUrl));
    connect(goldReply, &QNetworkReply::finished, this, [this, goldReply] {
        const auto guard = qScopeGuard([goldReply] { goldReply->deleteLater(); });
        if (goldReply->error() != QNetworkReply::NoError) {
            if (m_error.isEmpty())
                m_error = goldReply->errorString();
            emit errorChanged();
            finishReply();
            return;
        }
        QJsonParseError parseError;
        const QJsonDocument document = QJsonDocument::fromJson(goldReply->readAll(), &parseError);
        const QJsonObject quote = document.object().value("XAUBRL").toObject();
        if (parseError.error != QJsonParseError::NoError || quote.isEmpty()) {
            if (m_error.isEmpty())
                m_error = tr("The gold service returned invalid data.");
            emit errorChanged();
            finishReply();
            return;
        }
        QVariantMap value;
        value["symbol"] = "XAU";
        value["name"] = tr("Gold");
        value["bid"] = jsonNumber(quote.value("bid"));
        value["ask"] = jsonNumber(quote.value("ask"));
        value["high"] = jsonNumber(quote.value("high"));
        value["low"] = jsonNumber(quote.value("low"));
        value["change"] = jsonNumber(quote.value("pctChange"));
        value["time"] = quote.value("create_date").toString();
        m_gold = value;
        emit goldChanged();
        finishReply();
    });
}

void Backend::loadTrend(const QString &coinId) {
    if (coinId.isEmpty())
        return;

    const quint64 requestId = ++m_trendRequestId;
    m_trend.clear();
    emit trendChanged();

    QUrl url(QStringLiteral("https://api.coingecko.com/api/v3/coins/") + coinId + "/market_chart");
    QUrlQuery query;
    query.addQueryItem("vs_currency", "brl");
    query.addQueryItem("days", "365");
    query.addQueryItem("interval", "daily");
    url.setQuery(query);

    QNetworkRequest request(url);
    request.setHeader(QNetworkRequest::UserAgentHeader, "invest/0.1");
    auto *reply = m_network.get(request);
    connect(reply, &QNetworkReply::finished, this, [this, reply, requestId] {
        const auto guard = qScopeGuard([reply] { reply->deleteLater(); });
        if (requestId != m_trendRequestId)
            return;
        if (reply->error() != QNetworkReply::NoError) {
            if (m_error.isEmpty())
                m_error = reply->errorString();
            emit errorChanged();
            return;
        }

        QJsonParseError parseError;
        const QJsonObject data = QJsonDocument::fromJson(reply->readAll(), &parseError).object();
        const QJsonArray prices = data.value("prices").toArray();
        if (parseError.error != QJsonParseError::NoError || prices.isEmpty()) {
            if (m_error.isEmpty())
                m_error = tr("The trend service returned invalid data.");
            emit errorChanged();
            return;
        }

        const QDateTime updated = QDateTime::currentDateTime();
        QVariantList points;
        for (int month = 12; month >= 0; --month) {
            const QDateTime target = updated.addDays(-30 * month);
            int closest = 0;
            qint64 closestDistance = std::numeric_limits<qint64>::max();
            for (int i = 0; i < prices.size(); ++i) {
                const QJsonArray point = prices.at(i).toArray();
                if (point.size() < 2)
                    continue;
                const qint64 timestamp = static_cast<qint64>(point.at(0).toDouble());
                const qint64 distance = qAbs(QDateTime::fromMSecsSinceEpoch(timestamp).msecsTo(target));
                if (distance < closestDistance) {
                    closest = i;
                    closestDistance = distance;
                }
            }
            const QJsonArray point = prices.at(closest).toArray();
            const QDateTime pointDate = QDateTime::fromMSecsSinceEpoch(static_cast<qint64>(point.at(0).toDouble()));
            QVariantMap value;
            value["label"] = pointDate.toString("MM/yy");
            value["date"] = pointDate.toString(Qt::ISODate);
            value["price"] = point.at(1).toDouble();
            points.append(value);
        }
        m_trend = points;
        emit trendChanged();
    });
}

void Backend::finishReply() {
    if (--m_pendingReplies <= 0) {
        m_pendingReplies = 0;
        m_lastUpdated = QDateTime::currentDateTime().toString(Qt::ISODate);
        emit lastUpdatedChanged();
        setLoading(false);
    }
}
