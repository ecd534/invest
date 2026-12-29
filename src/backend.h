#pragma once

#include <QNetworkAccessManager>
#include <QObject>
#include <QVariantList>

class Backend : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList coins READ coins NOTIFY coinsChanged)
    Q_PROPERTY(QVariantList trend READ trend NOTIFY trendChanged)
    Q_PROPERTY(QVariantList rates READ rates NOTIFY ratesChanged)
    Q_PROPERTY(QVariantMap gold READ gold NOTIFY goldChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY loadingChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)
    Q_PROPERTY(QString lastUpdated READ lastUpdated NOTIFY lastUpdatedChanged)
    Q_PROPERTY(QString currency READ currency CONSTANT)

public:
    explicit Backend(QObject *parent = nullptr);

    QVariantList coins() const { return m_coins; }
    QVariantList trend() const { return m_trend; }
    QVariantList rates() const { return m_rates; }
    QVariantMap gold() const { return m_gold; }
    bool loading() const { return m_loading; }
    QString error() const { return m_error; }
    QString lastUpdated() const { return m_lastUpdated; }
    QString currency() const { return QStringLiteral("BRL"); }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void loadTrend(const QString &coinId);

signals:
    void coinsChanged();
    void trendChanged();
    void ratesChanged();
    void goldChanged();
    void loadingChanged();
    void errorChanged();
    void lastUpdatedChanged();

private:
    void setLoading(bool loading);
    void finishReply();

    QNetworkAccessManager m_network;
    QVariantList m_coins;
    QVariantList m_trend;
    QVariantList m_rates;
    QVariantMap m_gold;
    int m_pendingReplies = 0;
    quint64 m_trendRequestId = 0;
    bool m_loading = false;
    QString m_error;
    QString m_lastUpdated;
};
