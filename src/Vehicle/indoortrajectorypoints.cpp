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