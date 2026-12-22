#include "indoortrajectorypoints.h"

#include "Fact.h"
#include "FactGroup.h"
#include "FlyViewSettings.h"
#include "SettingsManager.h"
#include "Vehicle.h"

#include <cmath>

IndoorTrajectoryPoints::IndoorTrajectoryPoints(Vehicle *vehicle, QObject *parent)
    : QObject(parent)
    , _vehicle(vehicle)
{
    FlyViewSettings *flySettings = SettingsManager::instance()->flyViewSettings();

    connect(flySettings->indoorMapMode(),     &Fact::rawValueChanged, this, &IndoorTrajectoryPoints::_onIndoorModeChanged);
    connect(flySettings->indoorAxisXFact(),   &Fact::rawValueChanged, this, &IndoorTrajectoryPoints::_rebindFacts);
    connect(flySettings->indoorAxisYFact(),   &Fact::rawValueChanged, this, &IndoorTrajectoryPoints::_rebindFacts);
    connect(flySettings->indoorAxisZFact(),   &Fact::rawValueChanged, this, &IndoorTrajectoryPoints::_rebindFacts);
    _setpointTimer.setInterval(100); // 10 Hz
    connect(&_setpointTimer, &QTimer::timeout, this, &IndoorTrajectoryPoints::_onSetpointTimerTick);

    _rebindFacts();
}

QVariantList IndoorTrajectoryPoints::list() const
{
    return _points;
}

void IndoorTrajectoryPoints::clear()
{
    _points.clear();
    _hasLastPoint = false;
    _lastPoint = QVector3D();
    emit pointsCleared();
}

Fact *IndoorTrajectoryPoints::_resolveFact(const QString &factSpec) const
{
    if (!_vehicle || factSpec.trimmed().isEmpty()) {
        return nullptr;
    }

    const QString trimmed = factSpec.trimmed();
    const int dotIdx = trimmed.indexOf(QLatin1Char('.'));
    if (dotIdx > 0) {
        const QString groupName = trimmed.left(dotIdx);
        const QString factName  = trimmed.mid(dotIdx + 1);
        FactGroup *group = _vehicle->getFactGroup(groupName);
        return group ? group->getFact(factName) : nullptr;
    }

    return _vehicle->getFact(trimmed);
}

void IndoorTrajectoryPoints::_disconnectFacts()
{
    if (_xFact) { disconnect(_xFact, nullptr, this, nullptr); }
    if (_yFact) { disconnect(_yFact, nullptr, this, nullptr); }
    if (_zFact) { disconnect(_zFact, nullptr, this, nullptr); }
    _xFact.clear();
    _yFact.clear();
    _zFact.clear();
}

void IndoorTrajectoryPoints::_rebindFacts()
{
    _disconnectFacts();
    clear();

    FlyViewSettings *flySettings = SettingsManager::instance()->flyViewSettings();
    _xFact = _resolveFact(flySettings->indoorAxisXFact()->rawValue().toString());
    _yFact = _resolveFact(flySettings->indoorAxisYFact()->rawValue().toString());
    _zFact = _resolveFact(flySettings->indoorAxisZFact()->rawValue().toString());

            // Tránh nối trùng signal nếu cùng 1 Fact được chọn cho nhiều trục
    if (_xFact) {
        connect(_xFact, &Fact::rawValueChanged, this, &IndoorTrajectoryPoints::_onFactValueChanged, Qt::UniqueConnection);
    }
    if (_yFact) {
        connect(_yFact, &Fact::rawValueChanged, this, &IndoorTrajectoryPoints::_onFactValueChanged, Qt::UniqueConnection);
    }
    if (_zFact) {
        connect(_zFact, &Fact::rawValueChanged, this, &IndoorTrajectoryPoints::_onFactValueChanged, Qt::UniqueConnection);
    }

    _onFactValueChanged();
}

void IndoorTrajectoryPoints::_onIndoorModeChanged()
{
    if (SettingsManager::instance()->flyViewSettings()->indoorMapMode()->rawValue().toBool()) {
        _onFactValueChanged();
    }
}

void IndoorTrajectoryPoints::_onFactValueChanged()
{
    if (!_xFact || !_yFact) {
        if (_hasValidPosition) {
            _hasValidPosition = false;
            emit currentPositionChanged();
        }
        return;
    }

    const double x = _xFact->rawValue().toDouble();
    const double y = _yFact->rawValue().toDouble();
    const double z = _zFact ? _zFact->rawValue().toDouble() : 0.0;

    if (!std::isfinite(x) || !std::isfinite(y) || !std::isfinite(z)) {
        return;
    }

    _currentX = x;
    _currentY = y;
    _currentZ = z;
    _hasValidPosition = true;
    emit currentPositionChanged();

    FlyViewSettings *flySettings = SettingsManager::instance()->flyViewSettings();
    if (!flySettings->indoorMapMode()->rawValue().toBool()) {
        return;
    }

    const QVector3D newPt(static_cast<float>(x), static_cast<float>(y), static_cast<float>(z));
    if (!_hasLastPoint || (_lastPoint - newPt).length() >= static_cast<float>(_distanceTolerance)) {
        const int maxPoints = qMax(10, flySettings->indoorMaxTrajectoryPoints()->rawValue().toInt());
        while (_points.size() >= maxPoints) {
            _points.removeFirst();
        }
        _lastPoint = newPt;
        _hasLastPoint = true;
        _points.append(QVariant::fromValue(newPt));
        emit pointAdded(newPt);
    }
}
void IndoorTrajectoryPoints::setTargetSetpoint(double x, double y, double z)
{
    _missionRunning = false;
    _currentWaypointIndex = -1;
    emit missionStateChanged();

    _targetX = x;
    _targetY = y;
    _targetZ = z;
    _hasTargetSetpoint = true;
    emit targetSetpointChanged();

    _updateTimerState();
    _onSetpointTimerTick(); // Gửi ngay lập tức
}

void IndoorTrajectoryPoints::clearTargetSetpoint()
{
    _hasTargetSetpoint = false;
    emit targetSetpointChanged();
    _updateTimerState();
}

void IndoorTrajectoryPoints::addWaypoint(double x, double y, double z)
{
    _waypoints.append(QVariant::fromValue(QVector3D(static_cast<float>(x), static_cast<float>(y), static_cast<float>(z))));
    emit waypointsChanged();
}

void IndoorTrajectoryPoints::clearWaypoints()
{
    stopMission();
    _waypoints.clear();
    _currentWaypointIndex = -1;
    emit waypointsChanged();
    emit missionStateChanged();
}

void IndoorTrajectoryPoints::startMission()
{
    if (_waypoints.isEmpty()) {
        return;
    }
    _currentWaypointIndex = 0;
    _missionRunning = true;

    const QVector3D wp = _waypoints.at(0).value<QVector3D>();
    _targetX = wp.x();
    _targetY = wp.y();
    _targetZ = wp.z();
    _hasTargetSetpoint = true;

    emit missionStateChanged();
    emit targetSetpointChanged();
    _updateTimerState();
    _onSetpointTimerTick();
}

void IndoorTrajectoryPoints::stopMission()
{
    if (!_missionRunning) {
        return;
    }
    _missionRunning = false;
    emit missionStateChanged();
    _updateTimerState();
}

void IndoorTrajectoryPoints::_updateTimerState()
{
    if (_hasTargetSetpoint || _missionRunning) {
        if (!_setpointTimer.isActive()) {
            _setpointTimer.start();
        }
    } else {
        _setpointTimer.stop();
    }
}

void IndoorTrajectoryPoints::_onSetpointTimerTick()
{
    if (!_vehicle || (!_hasTargetSetpoint && !_missionRunning)) {
        return;
    }

    if (_missionRunning && _currentWaypointIndex >= 0 && _currentWaypointIndex < _waypoints.size()) {
        const QVector3D target = _waypoints.at(_currentWaypointIndex).value<QVector3D>();
        if (_hasValidPosition) {
            const double dx = target.x() - _currentX;
            const double dy = target.y() - _currentY;
            const double dz = target.z() - _currentZ;
            const double dist = std::sqrt(dx * dx + dy * dy + dz * dz);
            if (dist <= _acceptanceRadius) {
                if (_currentWaypointIndex + 1 < _waypoints.size()) {
                    _currentWaypointIndex++;
                    const QVector3D nextWp = _waypoints.at(_currentWaypointIndex).value<QVector3D>();
                    _targetX = nextWp.x();
                    _targetY = nextWp.y();
                    _targetZ = nextWp.z();
                    emit missionStateChanged();
                    emit targetSetpointChanged();
                } else {
                    // Tới điểm cuối: dừng mission nhưng vẫn giữ setpoint tại điểm cuối
                    _missionRunning = false;
                    emit missionStateChanged();
                }
            }
        }
    }

    _vehicle->sendLocalPositionSetpoint(_targetX, _targetY, _targetZ);
}
