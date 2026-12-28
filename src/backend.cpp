#include "backend.h"

#include <QDateTime>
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

    QUrl cryptoUrl(QStringLiteral("https://api.coingecko.com/api/v3/simple/price"));
    QUrlQuery query;
    query.addQueryItem("ids", coinIds.join(','));
    query.addQueryItem("vs_currencies", "brl");
    query.addQueryItem("include_24hr_change", "true");
    cryptoUrl.setQuery(query);

    QNetworkRequest request(cryptoUrl);
    request.setHeader(QNetworkRequest::UserAgentHeader, "cripto/0.1");
    auto *reply = m_network.get(request);
    connect(reply, &QNetworkReply::finished, this, [this, reply] {
        const auto guard = qScopeGuard([reply] { reply->deleteLater(); });
        if (reply->error() != QNetworkReply::NoError) {
            if (m_error.isEmpty())
                m_error = reply->errorString();
            emit errorChanged();
            finishReply();
            return;
        }

        QJsonParseError parseError;
        const QJsonDocument document = QJsonDocument::fromJson(reply->readAll(), &parseError);
        if (parseError.error != QJsonParseError::NoError || !document.isObject()) {
            if (m_error.isEmpty())
                m_error = tr("The price service returned invalid data.");
            emit errorChanged();
            finishReply();
            return;
        }

        QVariantList values;
        const QJsonObject prices = document.object();
        for (int i = 0; i < coinIds.size(); ++i) {
            const QJsonObject coin = prices.value(coinIds.at(i)).toObject();
            if (coin.isEmpty())
                continue;
            QVariantMap value;
            value["id"] = coinIds.at(i);
            value["symbol"] = symbols.at(i);
            value["name"] = names.at(i);
            value["price"] = coin.value("brl").toDouble();
            value["change"] = coin.value("brl_24h_change").toDouble();
            values.append(value);
        }
        if (values.isEmpty()) {
            if (m_error.isEmpty())
                m_error = tr("No prices were returned.");
            emit errorChanged();
        } else {
            m_coins = values;
            emit coinsChanged();
            m_lastUpdated = QDateTime::currentDateTime().toString(Qt::ISODate);
            emit lastUpdatedChanged();
        }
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

void Backend::finishReply() {
    if (--m_pendingReplies <= 0) {
        m_pendingReplies = 0;
        m_lastUpdated = QDateTime::currentDateTime().toString(Qt::ISODate);
        emit lastUpdatedChanged();
        setLoading(false);
    }
}
