#pragma once

#include <QtCore/QObject>
#include <QtCore/QPointer>
#include <QtCore/QTimer>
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

    Q_PROPERTY(double       currentX             READ currentX             NOTIFY currentPositionChanged)
    Q_PROPERTY(double       currentY             READ currentY             NOTIFY currentPositionChanged)
    Q_PROPERTY(double       currentZ             READ currentZ             NOTIFY currentPositionChanged)
    Q_PROPERTY(bool         hasValidPosition     READ hasValidPosition     NOTIFY currentPositionChanged)

    Q_PROPERTY(bool         hasTargetSetpoint    READ hasTargetSetpoint    NOTIFY targetSetpointChanged)
    Q_PROPERTY(double       targetX              READ targetX              NOTIFY targetSetpointChanged)
    Q_PROPERTY(double       targetY              READ targetY              NOTIFY targetSetpointChanged)
    Q_PROPERTY(double       targetZ              READ targetZ              NOTIFY targetSetpointChanged)

    Q_PROPERTY(QVariantList waypoints            READ waypoints            NOTIFY waypointsChanged)
    Q_PROPERTY(int          currentWaypointIndex READ currentWaypointIndex NOTIFY missionStateChanged)
    Q_PROPERTY(bool         missionRunning       READ missionRunning       NOTIFY missionStateChanged)

public:
    explicit IndoorTrajectoryPoints(Vehicle *vehicle, QObject *parent = nullptr);

    double       currentX() const { return _currentX; }
    double       currentY() const { return _currentY; }
    double       currentZ() const { return _currentZ; }
    bool         hasValidPosition() const { return _hasValidPosition; }

    bool         hasTargetSetpoint() const { return _hasTargetSetpoint; }
    double       targetX() const { return _targetX; }
    double       targetY() const { return _targetY; }
    double       targetZ() const { return _targetZ; }

    QVariantList waypoints() const { return _waypoints; }
    int          currentWaypointIndex() const { return _currentWaypointIndex; }
    bool         missionRunning() const { return _missionRunning; }

    Q_INVOKABLE QVariantList list() const;

    Q_INVOKABLE void setTargetSetpoint(double x, double y, double z);
    Q_INVOKABLE void clearTargetSetpoint();
    Q_INVOKABLE void addWaypoint(double x, double y, double z);
    Q_INVOKABLE void clearWaypoints();
    Q_INVOKABLE void startMission();
    Q_INVOKABLE void stopMission();

public slots:
    void clear();

signals:
    void currentPositionChanged();
    void pointAdded(QVector3D point);
    void pointsCleared();
    void targetSetpointChanged();
    void waypointsChanged();
    void missionStateChanged();

private slots:
    void _rebindFacts();
    void _onFactValueChanged();
    void _onIndoorModeChanged();
    void _onSetpointTimerTick();

private:
    Fact *_resolveFact(const QString &factSpec) const;
    void  _disconnectFacts();
    void  _updateTimerState();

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

    QTimer       _setpointTimer;
    bool         _hasTargetSetpoint = false;
    double       _targetX = 0.0;
    double       _targetY = 0.0;
    double       _targetZ = 0.0;

    QVariantList _waypoints;
    int          _currentWaypointIndex = -1;
    bool         _missionRunning = false;

    static constexpr double _distanceTolerance = 0.02;  ///< Lọc nhiễu quỹ đạo (m)
    static constexpr double _acceptanceRadius  = 0.25;  ///< Bán kính chuyển waypoint (m)
};
