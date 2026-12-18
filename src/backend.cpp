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
const QStringList coinIds{"bitcoin", "ethereum", "solana", "binancecoin",
                          "ripple", "cardano", "dogecoin", "tether"};
const QStringList symbols{"BTC", "ETH", "SOL", "BNB", "XRP", "ADA", "DOGE", "USDT"};
const QStringList names{"Bitcoin", "Ethereum", "Solana", "BNB", "XRP", "Cardano", "Dogecoin", "Tether"};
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
    setLoading(true);
    m_error.clear();
    emit errorChanged();

    QUrl url(QStringLiteral("https://api.coingecko.com/api/v3/simple/price"));
    QUrlQuery query;
    query.addQueryItem("ids", coinIds.join(','));
    query.addQueryItem("vs_currencies", "brl");
    query.addQueryItem("include_24hr_change", "true");
    url.setQuery(query);

    QNetworkRequest request(url);
    request.setHeader(QNetworkRequest::UserAgentHeader, "cripto/0.1");
    auto *reply = m_network.get(request);
    connect(reply, &QNetworkReply::finished, this, [this, reply] {
        const auto guard = qScopeGuard([reply] { reply->deleteLater(); });
        if (reply->error() != QNetworkReply::NoError) {
            m_error = reply->errorString();
            emit errorChanged();
            setLoading(false);
            return;
        }

        QJsonParseError parseError;
        const QJsonDocument document = QJsonDocument::fromJson(reply->readAll(), &parseError);
        if (parseError.error != QJsonParseError::NoError || !document.isObject()) {
            m_error = tr("The price service returned invalid data.");
            emit errorChanged();
            setLoading(false);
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
            m_error = tr("No prices were returned.");
            emit errorChanged();
        } else {
            m_coins = values;
            emit coinsChanged();
            m_lastUpdated = QDateTime::currentDateTime().toString(Qt::ISODate);
            emit lastUpdatedChanged();
        }
        setLoading(false);
    });
}
