#pragma once

#include <QtCore/QObject>
#include <QtCore/QPointer>
#include <QtCore/QVariantList>
#include <QtGui/QVector3D>
#include <QtQmlIntegration/QtQmlIntegration>

class Fact;
class Vehicle;

class IndoorTrajectoryPoints : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_UNCREATABLE("")

    Q_PROPERTY(double currentX         READ currentX         NOTIFY currentPositionChanged)
    Q_PROPERTY(double currentY         READ currentY         NOTIFY currentPositionChanged)
    Q_PROPERTY(double currentZ         READ currentZ         NOTIFY currentPositionChanged)
    Q_PROPERTY(bool   hasValidPosition READ hasValidPosition NOTIFY currentPositionChanged)

public:
    explicit IndoorTrajectoryPoints(Vehicle *vehicle, QObject *parent = nullptr);

    double currentX() const { return _currentX; }
    double currentY() const { return _currentY; }
    double currentZ() const { return _currentZ; }
    bool   hasValidPosition() const { return _hasValidPosition; }

    Q_INVOKABLE QVariantList list() const;

public slots:
    void clear();

signals:
    void currentPositionChanged();
    void pointAdded(QVector3D point);
    void pointsCleared();

private slots:
    void _rebindFacts();
    void _onFactValueChanged();
    void _onIndoorModeChanged();

private:
    Fact *_resolveFact(const QString &factSpec) const;
    void  _disconnectFacts();

    Vehicle *_vehicle = nullptr;

    QPointer<Fact> _xFact;
    QPointer<Fact> _yFact;
    QPointer<Fact> _zFact;

    double _currentX = 0.0;
    double _currentY = 0.0;
    double _currentZ = 0.0;
    bool   _hasValidPosition = false;

    QVariantList _points;
    QVector3D    _lastPoint;
    bool         _hasLastPoint = false;

    static constexpr double _distanceTolerance = 0.02; ///< Lọc nhiễu tối thiểu (0.02 đơn vị)
};