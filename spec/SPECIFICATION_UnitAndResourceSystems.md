# Спецификация систем Generals Zero Hour

## 1. Система юнитов: перемещение, поиск пути, оружие, турели

### 1.1 Архитектура перемещения (Locomotor System)

Перемещение юнитов реализовано через трёхзвенную архитектуру: **LocomotorTemplate → Locomotor → LocomotorSet**.

#### 1.1.1 LocomotorTemplate (шаблон локомотора)

`LocomotorTemplate` — статическое определение параметров движения, загружаемое из INI-файлов. Хранится в `LocomotorStore` по `NameKeyType`.

**Ключевые параметры:**

| Параметр | Описание |
|---|---|
| `m_surfaces` | Битовая маска `LocomotorSurfaceTypeMask` — типы поверхностей, по которым может двигаться юнит (земля, вода, утёс и т.д.) |
| `m_maxSpeed` / `m_maxSpeedDamaged` | Максимальная скорость (ед./кадр) в нормальном и повреждённом состоянии |
| `m_minSpeed` | Минимальная скорость (юнит не тормозит ниже этого значения) |
| `m_maxTurnRate` / `m_maxTurnRateDamaged` | Максимальная скорость поворота (рад/кадр) |
| `m_acceleration` / `m_accelerationDamaged` | Ускорение (ед./кадр²) |
| `m_braking` | Торможение (замедление) |
| `m_lift` / `m_liftDamaged` | Подъёмная сила (для летающих юнитов) |
| `m_minTurnSpeed` | Минимальная скорость, при которой юнит может поворачивать |
| `m_preferredHeight` | Предпочтительная высота полёта |
| `m_circlingRadius` | Радиус круга, по которому летательный аппарат кружит над точкой назначения |
| `m_closeEnoughDist` | Расстояние, на котором юнит считается «достигшим» конца пути |

**Внешний вид локомотора (`LocomotorAppearance`):**

| Значение | Описание |
|---|---|
| `LOCO_LEGS_TWO` | Двуногий (пехота) |
| `LOCO_WHEELS_FOUR` | Четырёхколёсный |
| `LOCO_TREADS` | Гусеничный |
| `LOCO_HOVER` | Парящий |
| `LOCO_THRUST` | Реактивный |
| `LOCO_WINGS` | Крылатый (самолёты) |
| `LOCO_CLIMBER` | Альпинист (может спускаться по утёсам) |
| `LOCO_MOTORCYCLE` | Мотоцикл |

**Поведение по оси Z (`LocomotorBehaviorZ`):**

| Значение | Описание |
|---|---|
| `Z_NO_Z_MOTIVE_FORCE` | Нет собственной Z-силы, следует физике |
| `Z_SEA_LEVEL` | Удерживается на уровне поверхности воды |
| `Z_SURFACE_RELATIVE_HEIGHT` | Высота относительно поверхности (рельеф + вода) |
| `Z_ABSOLUTE_HEIGHT` | Абсолютная высота, игнорируя рельеф |
| `Z_FIXED_SURFACE_RELATIVE_HEIGHT` | Фиксированная высота относительно поверхности |
| `Z_FIXED_ABSOLUTE_HEIGHT` | Фиксированная абсолютная высота |

**Приоритет в группе (`LocomotorPriority`):**
- `LOCO_MOVES_BACK` — движется в тыл группы
- `LOCO_MOVES_MIDDLE` — середина группы
- `LOCO_MOVES_FRONT` — авангард группы

**Дополнительные флаги:**
- `m_locomotorWorksWhenDead` — локомотор работает даже когда юнит «мёртв»
- `m_allowMotiveForceWhileAirborne` — можно прикладывать силу в воздухе
- `m_stickToGround` — не может покинуть землю
- `m_canMoveBackward` — может двигаться задним ходом
- `m_hasSuspension` — расчёт 4-колёсной независимой подвески
- `m_downhillOnly` — движется только под уклон (pinewood derby)

#### 1.1.2 Locomotor (экземпляр локомотора)

`Locomotor` — экземпляр, созданный из `LocomotorTemplate` через `LocomotorStore::newLocomotor()`. Выполняет реальное управление движением юнита.

**Ключевые методы:**

| Метод | Описание |
|---|---|
| `locoUpdate_moveTowardsPosition()` | Двигает юнит к заданной позиции по пути |
| `locoUpdate_moveTowardsAngle()` | Поворачивает юнит к заданному углу |
| `locoUpdate_maintainCurrentPosition()` | Удерживает текущую позицию (возврат `true` = может стоять без вызова каждый кадр) |
| `setPhysicsOptions()` | Настраивает физическое поведение объекта (масса, трение и т.д.) |

**Учёт состояния корпуса:**
- `getMaxSpeedForCondition(BodyDamageType)` — возвращает скорость с учётом повреждений
- `getMaxTurnRate(BodyDamageType)` — скорость поворота с учётом повреждений
- `getMaxAcceleration(BodyDamageType)` — ускорение с учётом повреждений

#### 1.1.3 LocomotorSet (набор локомоторов)

`LocomotorSet` — набор локомоторов для разных типов поверхностей. Один юнит может иметь разные локомоторы для разных условий.

**Типы наборов (`LocomotorSetType`):**

| Значение | Описание |
|---|---|
| `LOCOMOTORSET_NORMAL` | Стандартный набор |
| `LOCOMOTORSET_NORMAL_UPGRADED` | Улучшенный набор (после апгрейда) |
| `LOCOMOTORSET_FREEFALL` | Свободное падение |
| `LOCOMOTORSET_WANDER` | Блуждание |
| `LOCOMOTORSET_PANIC` | Паническое бегство |
| `LOCOMOTORSET_TAXIING` | Таксирование (наземное движение авиации) |
| `LOCOMOTORSET_SUPERSONIC` | Сверхзвуковой полёт |
| `LOCOMOTORSET_SLUGGISH` | Замедленное движение |

**Логика выбора локомотора:**
- `findLocomotor(LocomotorSurfaceTypeMask)` — находит подходящий локомотор из набора по типу поверхности
- `getValidSurfaces()` — возвращает битовую маску всех поверхностей, покрываемых набором
- `isDownhillOnly()` — признак движения только под уклон

---

### 1.2 Система поиска пути (Pathfinding)

#### 1.2.1 Общая архитектура

Поиск пути реализован классом `Pathfinder` (наследует `PathfindServicesInterface` и `Snapshot`). Мир разбит на сетку ячеек `PathfindCell` размером **10×10 мировых единиц** (`PATHFIND_CELL_SIZE = 10`).

**Иерархия классов:**

```
PathfindServicesInterface (интерфейс)
  └── Pathfinder (реализация)
        ├── PathfindCell[][] (сетка карты)
        ├── PathfindLayer[] (слои мостов/стен)
        ├── PathfindZoneManager (менеджер зон)
        └── Очередь запросов на поиск пути
```

#### 1.2.2 PathfindCell (ячейка карты)

Каждая ячейка содержит информацию о проходимости и занимающих юнитах.

**Типы ячеек (`PathfindCell::CellType`):**

| Тип | Значение | Описание |
|---|---|---|
| `CELL_CLEAR` | 0x00 | Свободная проходимая земля |
| `CELL_WATER` | 0x01 | Вода |
| `CELL_CLIFF` | 0x02 | Крутой склон (утёс) |
| `CELL_RUBBLE` | 0x03 | Обломки |
| `CELL_OBSTACLE` | 0x04 | Занято строением |
| `CELL_BRIDGE_IMPASSABLE` | 0x05 | Непроходимый участок моста |
| `CELL_IMPASSABLE` | 0x06 | Абсолютно непроходимо (кроме авиации) |

**Флаги юнитов в ячейке (`PathfindCell::CellFlags`):**

| Флаг | Описание |
|---|---|
| `NO_UNITS` | В ячейке нет юнитов |
| `UNIT_GOAL` | Юнит направляется к этой ячейке |
| `UNIT_PRESENT_MOVING` | Юнит движется через ячейку |
| `UNIT_PRESENT_FIXED` | Юнит стоит в ячейке |
| `UNIT_GOAL_OTHER_MOVING` | Юнит движется через ячейку, и другой юнит направляется к ней |

**Дополнительные свойства ячейки:**
- `m_blockedByAlly` — заблокирована союзником
- `m_obstacleIsFence` — препятствие является забором
- `m_obstacleIsTransparent` — препятствие «прозрачное» (пропускает некоторые типы)
- `m_zone` — зона связности (14 бит)
- `m_layer` — слой (4 бита): `LAYER_GROUND` = 1, мосты = 2..LAYER_LAST
- `m_connectsToLayer` — указывает на слой, к которому можно перейти

#### 1.2.3 Алгоритм A*

Поиск пути основан на алгоритме A*, реализованном через списки Open/Closed (`PathfindCellList`).

**Ключевые методы Pathfinder:**

| Метод | Описание |
|---|---|
| `findPath()` | Стандартный поиск пути между двумя точками |
| `findClosestPath()` | Поиск пути к ближайшей достижимой точке (если цель внутри здания) |
| `findAttackPath()` | Поиск позиции для атаки жертвы с учётом дальности оружия |
| `findSafePath()` | Поиск пути отталкивания (repulsor) |
| `patchPath()` | Исправление существующего пути при блокировке |
| `findHierarchicalPath()` | Иерархический поиск между блоками зон |

**Процесс поиска:**
1. Юнит вызывает `requestPath()` / `requestAttackPath()` → ставится в очередь (`queueForPath()`)
2. Каждый кадр `processPathfindQueue()` обрабатывает часть очереди
3. Результат — объект `Path` (связный список `PathNode`)
4. Путь оптимизируется (`Path::optimize()`) — удаляются избыточные узлы

#### 1.2.4 Path и PathNode

`Path` — связный список `PathNode`, представляющий маршрут.

**PathNode:**
- `m_pos` — позиция узла в мире
- `m_layer` — слой пути (земля, мост, стена)
- `m_nextOpti` — следующий узел в оптимизированном пути
- `m_nextOptiDist2D` / `m_nextOptiDirNorm2D` — расстояние и направление до следующего оптимизированного узла
- `m_canOptimize` — можно ли оптимизировать (удалить) этот узел

**Методы Path:**
- `optimize()` — упрощает путь, удаляя промежуточные узлы на прямых участках
- `computePointOnPath()` — находит ближайшую точку на пути
- `computeFlightDistToGoal()` — расстояние по полётному пути до цели

#### 1.2.5 Система зон (Zone System)

`PathfindZoneManager` управит зонами связности для иерархического поиска пути.

- **Зона** — область карты с однотипной проходимой поверхностью
- Если юнит и цель в одной зоне — путь существует (для данного типа поверхности)
- Если в разных зонах — возможен путь через несколько типов поверхности (для амфибий и т.п.)

**ZoneBlock** — блок `ZONE_BLOCK_SIZE × 10` ячеек (200×200 мировых единиц), содержащий таблицы эквивалентности зон:
- `m_groundCliffZones` — переходы земля↔утёс
- `m_groundWaterZones` — переходы земля↔вода
- `m_groundRubbleZones` — переходы земля↔обломки
- `m_crusherZones` — зоны для «давящих» юнитов

#### 1.2.6 Слои (Layers)

`PathfindLayer` — подсетка для мостов и стен, представляющая под-прямоугольник основной карты.

- `LAYER_GROUND` (1) — основной наземный слой
- `LAYER_TOP` (2) — верхний слой (мост или земля, если моста нет)
- `LAYER_LAST+1` — максимальный слой
- Мосты создают дополнительные слои через `addBridge()`
- Стены — через `addWallPiece()` / `removeWallPiece()`

#### 1.2.7 Интеграция с AIUpdate

`AIUpdateInterface` — центральный модуль ИИ юнита, интегрирующий перемещение и поиск пути.

**Ключевые поля:**
- `m_path` — текущий путь (`Path*`)
- `m_curLocomotor` — текущий активный локомотор
- `m_locomotorSet` — текущий набор локомоторов
- `m_locomotorGoalType` — тип цели локомотора (`NONE`, `POSITION_ON_PATH`, `POSITION_EXPLICIT`, `ANGLE`)
- `m_waitingForPath` — ожидает результата поиска пути
- `m_isAttackPath` — путь для атаки
- `m_blockedFrames` — количество кадров блокировки
- `m_isBlockedAndStuck` — застрял и нужно пересчитать путь

**Методы управления движением:**
- `doPathfind()` — выполнить поиск пути (вызывается через callback)
- `requestPath()` — поставить запрос в очередь
- `destroyPath()` — уничтожить текущий путь
- `setLocomotorGoalPositionOnPath()` — установить цель движения по пути
- `setLocomotorGoalPositionExplicit()` — установить явную позицию цели
- `setLocomotorGoalOrientation()` — установить целевой угол поворота
- `doLocomotor()` — выполнить один шаг локомотора (virtual, может переопределяться)

**Обнаружение блокировки:**
- `processCollision()` — обработка столкновений с другими юнитами
- `moveAllies()` — сдвинуть союзников с пути
- `adjustDestination()` — подобрать доступную точку рядом с целью
- `getMoveAwayFromPath()` — получить путь для освобождения дороги

---

### 1.3 Система оружия (Weapon System)

#### 1.3.1 Архитектура

Оружие реализовано трёхзвенной архитектурой: **WeaponTemplate → Weapon → WeaponSet**.

**Система слотов оружия:**

| Слот | Описание |
|---|---|
| `PRIMARY_WEAPON` (0) | Основное оружие |
| `SECONDARY_WEAPON` (1) | Вторичное оружие |
| `TERTIARY_WEAPON` (2) | Третичное оружие |

Юнит может иметь до 3 слотов оружия (`WEAPONSLOT_COUNT = 3`).

#### 1.3.2 WeaponTemplate (шаблон оружия)

`WeaponTemplate` — статическое определение оружия, загружаемое из INI-файлов. Хранится в `WeaponStore`.

**Основные параметры оружия:**

| Параметр | Описание |
|---|---|
| `m_primaryDamage` | Основной урон |
| `m_primaryDamageRadius` | Радиус основного урона |
| `m_secondaryDamage` | Вторичный урон |
| `m_secondaryDamageRadius` | Радиус вторичного урона |
| `m_attackRange` | Максимальная дальность атаки |
| `m_minimumAttackRange` | Минимальная дальность атаки |
| `m_damageType` | Тип урона (`DamageType`) |
| `m_deathType` | Тип смерти (`DeathType`) |
| `m_weaponSpeed` | Скорость полёта снаряда (ед./кадр) |
| `m_clipSize` | Размер обоймы |
| `m_clipReloadTime` | Время перезарядки обоймы (кадры) |
| `m_minDelayBetweenShots` | Минимальная задержка между выстрелами |
| `m_maxDelayBetweenShots` | Максимальная задержка между выстрелами |
| `m_shotsPerBarrel` | Выстрелов на ствол |
| `m_antiMask` | Маска допустимых целей |
| `m_affectsMask` | Маска затрагиваемых объектов |
| `m_collideMask` | Маска столкновений снаряда |
| `m_reloadType` | Тип перезарядки |
| `m_prefireType` | Тип предзарядной задержки |

**Типы перезарядки (`WeaponReloadType`):**

| Тип | Описание |
|---|---|
| `AUTO_RELOAD` | Автоматическая перезарядка обоймы |
| `NO_RELOAD` | Без перезарядки (одноразовое оружие) |
| `RETURN_TO_BASE_TO_RELOAD` | Возврат на базу для перезарядки (авиация) |

**Типы предзарядной задержки (`WeaponPrefireType`):**

| Тип | Описание |
|---|---|
| `PREFIRE_PER_SHOT` | Задержка перед каждым выстрелом |
| `PREFIRE_PER_ATTACK` | Задержка при каждой новой атаке |
| `PREFIRE_PER_CLIP` | Задержка при каждой новой обойме |

**Маски целей (`WeaponAntiMaskType`):**

| Флаг | Описание |
|---|---|
| `WEAPON_ANTI_AIRBORNE_VEHICLE` | Воздушная техника |
| `WEAPON_ANTI_GROUND` | Наземные цели |
| `WEAPON_ANTI_PROJECTILE` | Снаряды |
| `WEAPON_ANTI_SMALL_MISSILE` | Малые ракеты |
| `WEAPON_ANTI_MINE` | Мины |
| `WEAPON_ANTI_AIRBORNE_INFANTRY` | Воздушная пехота |
| `WEAPON_ANTI_BALLISTIC_MISSILE` | Баллистические ракеты |
| `WEAPON_ANTI_PARACHUTE` | Парашюты |

**Маска затрагиваемых (`WeaponAffectsMaskType`):**

| Флаг | Описание |
|---|---|
| `WEAPON_AFFECTS_SELF` | Влияет на себя |
| `WEAPON_AFFECTS_ALLIES` | Влияет на союзников |
| `WEAPON_AFFECTS_ENEMIES` | Влияет на врагов |
| `WEAPON_AFFECTS_NEUTRALS` | Влияет на нейтральных |
| `WEAPON_KILLS_SELF` | Самоубийство (гарантированное) |
| `WEAPON_DOESNT_AFFECT_SIMILAR` | Не влияет на таких же |
| `WEAPON_DOESNT_AFFECT_AIRBORNE` | Не влияет на воздушные юниты |

**Система бонусов оружия (`WeaponBonus`):**

Бонусы — множители к 5 полям:

| Поле | Описание |
|---|---|
| `DAMAGE` | Множитель урона |
| `RADIUS` | Множитель радиуса |
| `RANGE` | Множитель дальности |
| `RATE_OF_FIRE` | Множитель скорострельности |
| `PRE_ATTACK` | Множитель предзарядной задержки |

**Условия бонусов (`WeaponBonusConditionType`):**

| Условие | Описание |
|---|---|
| `GARRISONED` | Гарнизон в здании |
| `HORDE` | В составе орды |
| `CONTINUOUS_FIRE_MEAN` | Непрерывный огонь (средний) |
| `CONTINUOUS_FIRE_FAST` | Непрерывный огонь (быстрый) |
| `NATIONALISM` | Национализм |
| `PLAYER_UPGRADE` | Апгрейд игрока |
| `DRONE_SPOTTING` | Разведка дроном |
| `DEMORALIZED` | Деморализован |
| `ENTHUSIASTIC` | Воодушевлён |
| `VETERAN` / `ELITE` / `HERO` | Уровни ветерана |
| `BATTLEPLAN_BOMBARDMENT` | План боя: бомбардировка |
| `BATTLEPLAN_HOLDTHELINE` | План боя: удержание |
| `BATTLEPLAN_SEARCHANDDESTROY` | План боя: поиск и уничтожение |
| `SUBLIMINAL` | Сублиминальный |
| `SOLO_HUMAN_EASY/NORMAL/HARD` | Сложность для человека |
| `SOLO_AI_EASY/NORMAL/HARD` | Сложность для ИИ |
| `TARGET_FAERIE_FIRE` | Метка «faerie fire» на цели |
| `FANATICISM` | Фанатизм |
| `FRENZY_ONE/TWO/THREE` | Уровни безумия |

**Снаряды:**
- `m_projectileTmpl` — шаблон объекта-снаряда
- Снаряд — полноценный `Object` в мире, движущийся к цели
- Столкновения снаряда определяются `m_collideMask`

**Спецэффекты:**
- `m_fireFXs[]` — FX при выстреле (по уровню veterancy)
- `m_projectileDetonateFXs[]` — FX при детонации снаряда
- `m_fireOCLs[]` — Object Creation List при выстреле
- `m_projectileDetonationOCLs[]` — OCL при детонации
- `m_fireSound` — звук выстрела

#### 1.3.3 Weapon (экземпляр оружия)

`Weapon` — экземпляр оружия, привязанный к слоту на юните.

**Ключевые методы:**

| Метод | Описание |
|---|---|
| `fireWeapon(source, target)` | Выстрел по объекту-цели |
| `fireWeapon(source, pos)` | Выстрел по позиции |
| `preFireWeapon(source, victim)` | Предзарядная фаза |
| `isWithinAttackRange(source, target)` | Проверка дальности |
| `isTooClose(source, target)` | Проверка минимальной дальности |
| `computeApproachTarget()` | Вычислить позицию подхода для атаки |
| `loadAmmoNow()` | Мгновенная загрузка боеприпасов |
| `reloadAmmo()` | Перезарядка обоймы |
| `getStatus()` | Текущий статус оружия |
| `estimateWeaponDamage()` | Оценка урона по цели |

**Статусы оружия (`WeaponStatus`):**

| Статус | Описание |
|---|---|
| `READY_TO_FIRE` | Готов к стрельбе |
| `OUT_OF_AMMO` | Нет боеприпасов |
| `BETWEEN_FIRING_SHOTS` | Между выстрелами |
| `RELOADING_CLIP` | Перезарядка обоймы |
| `PRE_ATTACK` | Предзарядная задержка |

**Внутренние таймеры:**
- `m_whenWeCanFireAgain` — кадр, когда можно стрелять снова
- `m_whenPreAttackFinished` — кадр завершения предзарядной задержки
- `m_whenLastReloadStarted` — кадр начала последней перезарядки

#### 1.3.4 WeaponSet (набор оружия)

`WeaponSet` — набор оружия для юнита, привязанный к слотам.

- `m_weapons[WEAPONSLOT_COUNT]` — экземпляры оружия по слотам
- `m_template[WEAPONSLOT_COUNT]` — шаблоны оружия по слотам
- `m_autoChooseMask[WEAPONSLOT_COUNT]` — маски авто-выбора
- `m_preferredAgainst[WEAPONSLOT_COUNT]` — предпочтения по типу цели

**Наборы оружия по условиям (`WeaponSetType`):**

| Условие | Описание |
|---|---|
| `WEAPONSET_VETERAN` | Ветеран |
| `WEAPONSET_ELITE` | Элитный |
| `WEAPONSET_HERO` | Герой |
| `WEAPONSET_PLAYER_UPGRADE` | Апгрейд игрока |
| `WEAPONSET_CRATEUPGRADE_ONE/TWO` | Апгрейд из ящика |
| `WEAPONSET_VEHICLE_HIJACK` | Угон техники |
| `WEAPONSET_CARBOMB` | Автомобиль-бомба |
| `WEAPONSET_MINE_CLEARING_DETAIL` | Разминирование |
| `WEAPONSET_RIDER1..8` | Разные наездники (combat bike) |

**Выбор лучшего оружия:**
- `chooseBestWeaponForTarget()` — выбирает оптимальное оружие для цели с учётом дальности
- `getAbleToAttackSpecificObject()` — может ли юнит атаковать конкретный объект
- `getAbleToUseWeaponAgainstTarget()` — может ли использовать оружие против цели

#### 1.3.5 WeaponStore (хранилище оружия)

`WeaponStore` — глобальный синглтон (`TheWeaponStore`), управляющий шаблонами оружия.

- Хранит шаблоны в `m_weaponTemplateVector` и `m_weaponTemplateHashMap` (оптимизация поиска по NameKey)
- Управляет отложенным уроном через `WeaponDelayedDamageInfo`
- Парсит определения оружия из INI

#### 1.3.6 FiringTracker (трекер стрельбы)

`FiringTracker` — модуль отслеживания истории стрельбы для управления эффектами непрерывного огня.

- `m_consecutiveShots` — количество последовательных выстрелов по одной цели
- `m_victimID` — ID текущей цели
- `m_frameToStartCooldown` — кадр начала остывания
- `m_frameToForceReload` — кадр принудительной перезарядки
- Управляет аудио: ускорение при непрерывной стрельбе, замедление при прекращении

---

### 1.4 Система турелей (Turret System)

#### 1.4.1 Архитектура

Турели управляются подсистемой `TurretAI`, привязанной к `AIUpdateInterface`. Юнит может иметь до **2 турелей** (`MAX_TURRETS = 2`).

| Турель | Описание |
|---|---|
| `TURRET_MAIN` (0) | Основная турель |
| `TURRET_ALT` (1) | Альтернативная турель |

#### 1.4.2 TurretAIData (данные турели)

Конфигурация турели, загружаемая из INI (парсится внутри `AIUpdate`).

**Ключевые параметры:**
- `m_turretTurnRate` — скорость вращения турели
- `m_turretPitchRate` — скорость наклона турели
- `m_fireAngleSweep[WEAPONSLOT_COUNT]` — угол размаха при стрельбе
- `m_sweepSpeedModifier[WEAPONSLOT_COUNT]` — модификатор скорости при размахе
- `m_minPhysicalAngle` / `m_maxPhysicalAngle` — физические ограничения угла
- `m_minPhysicalPitch` / `m_maxPhysicalPitch` — ограничения наклона

#### 1.4.3 TurretAI (ИИ турели)

`TurretAI` — конечный автомат, управляющий поведением турели.

**Состояния турели (TurretStateMachine):**

| Состояние | Класс | Описание |
|---|---|---|
| Idle | `TurretAIIdleState` | Турель в покое |
| Idle Scan | `TurretAIIdleScanState` | Сканирование в режиме ожидания |
| Aim | `TurretAIAimTurretState` | Наведение на цель |
| Recenter | `TurretAIRecenterTurretState` | Возврат в нейтральное положение |
| Hold | `TurretAIHoldTurretState` | Удержание текущего положения |

**Ключевые поля TurretAI:**

| Поле | Описание |
|---|---|
| `m_angle` | Текущий угол поворота турели |
| `m_pitch` | Текущий угол наклона турели |
| `m_target` | Текущая цель (`TurretTargetType`) |
| `m_enabled` | Включена ли турель |
| `m_firesWhileTurning` | Может ли стрелять при повороте |
| `m_isForceAttacking` | Принудительная атака |
| `m_continuousFireExpirationFrame` | Кадр истечения непрерывного огня |
| `m_sleepUntil` | «Спать» до указанного кадра |
| `m_playRotSound` / `m_playPitchSound` | Проигрывать звук вращения/наклона |
| `m_positiveSweep` | Направление размаха |
| `m_didFire` | Флаг «выстрелил» |
| `m_targetWasSetByIdleMood` | Цель установлена из idle-сканирования |
| `m_victimInitialTeam` | Команда жертвы на момент начала атаки |

**Связь турелей с оружием:**
- Каждая турель привязана к слоту оружия через `getWhichTurretForWeaponSlot()`
- Турель наводится на цель, затем разрешает стрельбу когда угол в пределах `m_aimDelta`
- Связанные турели (`m_turretsLinked`) атакуют синхронно

**Управление через AIUpdateInterface:**

| Метод | Описание |
|---|---|
| `setTurretTargetObject()` | Установить объект-цель для турели |
| `setTurretTargetPosition()` | Установить позицию-цель |
| `setTurretEnabled()` | Включить/выключить турель |
| `recenterTurret()` | Вернуть турель в нейтральное положение |
| `isTurretInNaturalPosition()` | Турель в нейтральном положении? |
| `getTurretRotAndPitch()` | Получить текущие углы |

---

### 1.5 Конечные автоматы ИИ юнитов

#### 1.5.1 AIStateMachine

`AIUpdateInterface` содержит `AIStateMachine` — конечный автомат, управляющий поведением юнита.

**Основные команды (состояния):**

| Команда | Метод | Описание |
|---|---|---|
| Move | `privateMoveToPosition()` | Двигаться к позиции |
| Attack | `privateAttackObject()` | Атаковать объект |
| Guard | `privateGuardPosition/Object/Area()` | Охранять |
| Idle | `privateIdle()` | Бездеятельность |
| Hunt | `privateHunt()` | Искать и уничтожать |
| Repair | `privateRepair()` | Ремонтировать |
| Dock | `privateDock()` | Причалить (для снабжения) |
| Enter/Exit | `privateEnter/Exit()` | Войти/выйти из транспорта |
| Evacuate | `privateEvacuate()` | Эвакуировать пассажиров |
| Wander | `privateWander()` | Блуждать |
| Panic | `privatePanic()` | Паниковать |
| Hack Internet | `privateHackInternet()` | Взламывать интернет |
| Rappel | `privateRappelInto()` | Спуститься на верёвке |
| Combat Drop | `privateCombatDrop()` | Боевое десантирование |

#### 1.5.2 Настроение (Mood Matrix)

Система настроения определяет поведение ИИ юнита.

**Параметры:**

| Параметр | Описание |
|---|---|
| Controller | Кто управляет: Player или AI |
| UnitType | Тип: NonTurreted, Turreted, Air |
| Mood | Настроение: Sleep, Passive, Normal, Alert, Aggressive |

**Действия и корректировки:**

| Действие | Корректировка |
|---|---|
| `MM_Action_Idle` | — |
| `MM_Action_Move` | — |
| `MM_Action_Attack` | — |
| `MM_Action_AttackMove` | — |

**Корректировки диапазона:**
- `MAA_Affect_Range_IgnoreAll` — игнорировать все диапазонные ограничения
- `MAA_Affect_Range_WaitForAttack` — ждать для атаки
- `MAA_Affect_Range_Alert` — диапазон бдительности
- `MAA_Affect_Range_Aggressive` — диапазон агрессии

---

## 2. Система сбора ресурсов (Resource Gathering System)

### 2.1 Общая архитектура

Система сбора ресурсов основана на цикле **Supply Warehouse → Supply Truck/Worker → Supply Center → Money**. Ресурсы в игре представлены «ящиками снабжения» (supply boxes), хранящимися на складах (warehouses) и доставляемыми в центры снабжения (supply centers) для конвертации в деньги.

**Иерархия классов:**

```
Money (валюта игрока)
  ↑
ResourceGatheringManager (менеджер снабжения)
  ├── SupplyCenter (центр снабжения)
  │     └── SupplyCenterDockUpdate (обработка стыковки)
  └── SupplyWarehouse (склад снабжения)
        └── SupplyWarehouseDockUpdate (обработка стыковки + хранение ящиков)
              └── SupplyWarehouseCripplingBehavior (повреждение склада)

SupplyTruckAIUpdate (грузовик снабжения)
  ├── ChinookAIUpdate (вертолёт снабжения)
  └── WorkerAIUpdate (рабочий = бульдозер + грузовик)
```

### 2.2 Money (валюта)

`Money` — класс, представляющий денежные средства игрока.

**Поля:**

| Поле | Описание |
|---|---|
| `m_money` | Текущая сумма денег (UnsignedInt) |
| `m_playerIndex` | Индекс игрока |
| `m_incomeBuckets[60]` | Кольцевой буфер 60 секунд для отслеживания дохода |
| `m_currentBucket` | Текущий индекс корзины |
| `m_cashPerMinute` | Денег в минуту (кэшированное значение) |

**Методы:**
- `deposit()` — добавить деньги
- `withdraw()` — потратить деньги (с проверкой достаточности)
- `getCashPerMinute()` — получить текущий доход в минуту

### 2.3 ResourceGatheringManager (менеджер сбора ресурсов)

`ResourceGatheringManager` — глобальный менеджер, отслеживающий все центры и склады снабжения.

**Поля:**

| Поле | Описание |
|---|---|
| `m_supplyWarehouses` | Список ID складов снабжения (`std::list<ObjectID>`) |
| `m_supplyCenters` | Список ID центров снабжения (`std::list<ObjectID>`) |

**Ключевые методы:**

| Метод | Описание |
|---|---|
| `findBestSupplyWarehouse()` | Найти лучший склад для грузовика (учитывает расстояние, загруженность, наличие ящиков) |
| `findBestSupplyCenter()` | Найти лучший центр снабжения для возврата |
| `addSupplyCenter()` / `removeSupplyCenter()` | Зарегистрировать/удалить центр |
| `addSupplyWarehouse()` / `removeSupplyWarehouse()` | Зарегистрировать/удалить склад |

### 2.4 SupplyWarehouseDockUpdate (склад снабжения)

`SupplyWarehouseDockUpdate` — модуль стыковки склада, управляющий ящиками снабжения.

**Поля:**

| Поле | Описание |
|---|---|
| `m_boxesStored` | Количество ящиков на складе |

**Ключевые методы:**

| Метод | Описание |
|---|---|
| `action(docker)` | Обработать стыковку: забрать ящики у грузовика или выдать их |
| `getBoxesStored()` | Получить количество ящиков |
| `setCashValue()` | Установить денежную стоимость ящика |
| `setDockCrippled()` | Установить/снять статус «калечный» |

**Логика:**
- Склад содержит конечное число ящиков (`m_boxesStored`)
- При стыковке грузовика: склад забирает ящики (если грузовик привёз) или отдаёт ящики (если грузовик пустой и забирает)
- Когда ящики заканчиваются, склад удаляется из менеджера (`removeSupplyWarehouse()`)
- Склад может быть «калечным» при сильном повреждении

### 2.5 SupplyWarehouseCripplingBehavior (поведение повреждения склада)

`SupplyWarehouseCripplingBehavior` — модуль, который калечит склад при сильном повреждении и управляет самолечением.

**Поля:**

| Поле | Описание |
|---|---|
| `m_healingSupressedUntilFrame` | Кадр, до которого лечение подавлено (после получения урона) |
| `m_nextHealingFrame` | Кадр следующего шага лечения |

**Параметры модуля:**

| Параметр | Описание |
|---|---|
| `m_selfHealSupression` | Время подавления лечения после урона |
| `m_selfHealDelay` | Интервал шагов лечения |
| `m_selfHealAmount` | Объём лечения за шаг |

**Логика:**
- При переходе в состояние `BODY_REALLYDAMAGED` → склад становится «калечным» (отключается)
- При излечении до `BODY_PRISTINE` → склад снова работает
- Получение урона сбрасывает таймер лечения

### 2.6 SupplyCenterDockUpdate (центр снабжения)

`SupplyCenterDockUpdate` — модуль стыковки центра, конвертирующий ящики в деньги.

**Ключевой метод:**
- `action(docker)` — забирает ящики у грузовика и конвертирует их в деньги для владельца центра

**Дополнительный параметр:**
- `m_grantTemporaryStealthFrames` — количество кадров временной невидимости, предоставляемой грузовику после стыковки

### 2.7 DockUpdate (базовый класс стыковки)

`DockUpdate` — базовый класс для всех доков, реализующий протокол стыковки.

**Протокол стыковки (поэтапный):**

1. **Approach** — грузовик подъезжает к точке ожидания
   - `isClearToApproach()` — можно ли подъехать?
   - `reserveApproachPosition()` — занять позицию в очереди
   - `advanceApproachPosition()` — продвинуться в очереди
2. **Enter** — въезд в док
   - `isClearToEnter()` — можно ли въехать?
   - `getEnterPosition()` — позиция въезда
3. **Dock** — собственно стыковка
   - `getDockPosition()` — позиция стыковки
   - `onDockReached()` — грузовик прибыл
   - `action()` — выполнить действие (забрать/отдать ящики)
4. **Exit** — выезд из дока
   - `getExitPosition()` — позиция выезда
   - `onExitReached()` — грузовик покинул док

**Поля DockUpdate:**

| Поле | Описание |
|---|---|
| `m_enterPosition` | Позиция въезда |
| `m_dockPosition` | Позиция стыковки |
| `m_exitPosition` | Позиция выезда |
| `m_approachPositions` | Вектор позиций ожидания |
| `m_approachPositionOwners` | Кто занимает каждую позицию |
| `m_approachPositionReached` | Достиг ли каждый позицию |
| `m_activeDocker` | Текущий активный грузовик |
| `m_dockerInside` | Грузовик внутри (между Enter и Exit) |
| `m_dockCrippled` | Док калечен |
| `m_dockOpen` | Док открыт |
| `m_numberApproachPositions` | Количество позиций ожидания |
| `m_positionsLoaded` | Загружены ли позиции из костей модели |

**Параметры модуля:**

| Параметр | Описание |
|---|---|
| `m_numberApproachPositionsData` | Число позиций ожидания (или `DYNAMIC_APPROACH_VECTOR_FLAG` = динамически) |
| `m_isAllowPassthrough` | Разрешить прохождение через док |

### 2.8 SupplyTruckAIUpdate (ИИ грузовика снабжения)

`SupplyTruckAIUpdate` — модуль ИИ грузовика, управляющий циклом сбора ресурсов.

**Поля:**

| Поле | Описание |
|---|---|
| `m_numberBoxes` | Текущее количество ящиков у грузовика |
| `m_preferredDock` | Предпочтительный док (ID) |
| `m_forcePending` | Флаг принудительного перехода в состояние «хочет» |
| `m_forcedBusyPending` | Флаг принудительного перехода в состояние «занят» |
| `m_supplyTruckStateMachine` | Конечный автомат |

**Ключевые методы:**

| Метод | Описание |
|---|---|
| `getNumberBoxes()` | Текущее количество ящиков |
| `getMaxBoxes()` | Максимальная вместимость |
| `loseOneBox()` | Потерять один ящик (при загрузке на склад/центр) |
| `gainOneBox()` | Получить один ящик (со склада) |
| `isAvailableForSupplying()` | Доступен ли для снабжения |
| `isCurrentlyFerryingSupplies()` | Везёт ли ящики в данный момент |
| `getWarehouseScanDistance()` | Дальность поиска склада |
| `getActionDelayForDock()` | Задержка действия у дока |
| `getUpgradedSupplyBoost()` | Бонус снабжения от апгрейда |

**Цикл грузовика (через SupplyTruckStateMachine):**
1. **Idle** → поиск склада через `ResourceGatheringManager::findBestSupplyWarehouse()`
2. **Moving to Warehouse** → двигаться к складу
3. **Docking at Warehouse** → стыковка, получение ящиков (`gainOneBox()`)
4. **Full** → поиск центра через `ResourceGatheringManager::findBestSupplyCenter()`
5. **Moving to Center** → двигаться к центру
6. **Docking at Center** → стыковка, сдача ящиков (`loseOneBox()` → деньги игроку)
7. **Empty** → возврат к шагу 1

### 2.9 WorkerAIUpdate (ИИ рабочего)

`WorkerAIUpdate` — объединённый ИИ рабочего, который является одновременно **бульдозером и грузовиком снабжения**.

**Наследует интерфейсы:**
- `AIUpdateInterface` (движение и базовый ИИ)
- `DozerAIInterface` (строительство и ремонт)
- `SupplyTruckAIInterface` (сбор ресурсов)
- `WorkerAIInterface` (переключение между ролями)

**Три конечных автомата:**

| Автомат | Описание |
|---|---|
| `m_workerMachine` | Управляющий автомат (переключение между ролями) |
| `m_dozerMachine` | Автомат бульдозера (строительство, ремонт) |
| `m_supplyTruckStateMachine` | Автомат грузовика (сбор ресурсов) |

**Параметры WorkerAIUpdateModuleData:**

| Параметр | Описание |
|---|---|
| `m_maxBoxesData` | Максимальное количество ящиков |
| `m_repairHealthPercentPerSecond` | Скорость ремонта (% здоровья/сек) |
| `m_boredTime` | Время до «скуки» бульдозера (автопоиск задач) |
| `m_boredRange` | Дальность автопоиска задач при скуке |
| `m_centerDelay` | Задержка у центра снабжения |
| `m_warehouseDelay` | Задержка у склада |
| `m_warehouseScanDistance` | Дальность поиска склада (по умолчанию 100) |
| `m_suppliesDepletedVoice` | Звук при заборе последнего ящика |
| `m_upgradedSupplyBoost` | Бонус снабжения от апгрейда |

**Задачи бульдозера (`DozerTask`):**
- Строительство зданий (`construct()`)
- Ремонт (`privateRepair()`)
- Возобновление строительства (`privateResumeConstruction()`)
- Постройка мостов (создание/удаление лесов)

**Переключение ролей:**
- `supplyTruckSubMachineWantsToEnter()` — грузовик хочет работать
- `supplyTruckSubMachineReadyToLeave()` — грузовик закончил
- `exitingSupplyTruckState()` — выход из режима грузовика → возврат к бульдозеру
- `isSupplyTruckBrainActiveAndBusy()` — активен ли режим грузовика

### 2.10 ChinookAIUpdate (ИИ вертолёта Chinook)

`ChinookAIUpdate` — специализированный ИИ для Chinook (воздушный грузовик снабжения).

**Наследует:** `SupplyTruckAIUpdate`

**Дополнительные параметры:**

| Параметр | Описание |
|---|---|
| `m_ropeName` | Имя кости верёвки |
| `m_rotorWashParticleSystem` | Система частиц от винта |
| `m_rappelSpeed` | Скорость спуска по верёвке |
| `m_ropeDropSpeed` | Скорость сброса верёвки |
| `m_ropeWidth` | Ширина верёвки |
| `m_ropeFinalHeight` | Конечная высота верёвки |
| `m_numRopes` | Количество верёвок |
| `m_perRopeDelayMin/Max` | Задержка между верёвками |
| `m_minDropHeight` | Минимальная высота сброса |
| `m_waitForRopesToDrop` | Ждать сброса верёвок перед десантированием |
| `m_upgradedSupplyBoost` | Бонус снабжения от апгрейда |

**Статусы полёта (`ChinookFlightStatus`):**

| Статус | Описание |
|---|---|
| `CHINOOK_TAKING_OFF` | Взлёт |
| `CHINOOK_FLYING` | Полёт |
| `CHINOOK_DOING_COMBAT_DROP` | Боевое десантирование |
| `CHINOOK_LANDING` | Посадка |
| `CHINOOK_LANDED` | Приземлился |

**Особенности Chinook:**
- `isAvailableForSupplying()` → `false` если перевозит пассажиров
- `isCurrentlyFerryingSupplies()` → `false` если перевозит пассажиров
- `isAllowedToAdjustDestination()` → `false` (не перемещает цель посадки)
- `getAiFreeToExit()` → `WAIT_TO_EXIT` (пассажиры ждут посадки)
- Поддержка боевого десантирования (`privateCombatDrop()`)

### 2.11 HackInternetAIUpdate (взлом интернета)

`HackInternetAIUpdate` — альтернативный источник дохода: юнит (Black Lotus / Hacker) «взламывает интернет» для получения денег без ящиков.

**Состояния конечного автомата:**

| Состояние | Описание |
|---|---|
| `UNPACKING` (1000) | Развертывание (анимация установки) |
| `HACK_INTERNET` | Собственно взлом — периодическое получение денег |
| `PACKING` | Сворачивание перед перемещением |

**Параметры:**

| Параметр | Описание |
|---|---|
| `m_unpackTime` | Время развертывания (кадры) |
| `m_packTime` | Время сворачивания (кадры) |
| `m_packUnpackVariationFactor` | Коэффициент вариации времени упаковки/распаковки |
| `m_cashUpdateDelay` | Интервал получения денег (кадры) |
| `m_cashUpdateDelayFast` | Ускоренный интервал (для veterancy) |
| `m_regularCashAmount` | Сумма за обновление (обычный уровень) |
| `m_veteranCashAmount` | Сумма за обновление (ветеран) |
| `m_eliteCashAmount` | Сумма за обновление (элита) |
| `m_heroicCashAmount` | Сумма за обновление (герой) |
| `m_xpPerCashUpdate` | Опыт за каждое обновление денег |

**Логика:**
1. Юнит получает команду → переходит в `UNPACKING`
2. По завершении → `HACK_INTERNET` (периодически добавляет деньги игроку)
3. При команде двигаться → `PACKING` → затем движение

---

### 2.12 Сводная диаграмма потока ресурсов

```
┌─────────────────────┐
│   Supply Warehouse  │ (ящики на карте)
│  (SupplyWarehouse   │
│   DockUpdate)        │
│   boxes: N           │
└──────────┬───────────┘
           │ gainOneBox()
           │ (грузовик забирает ящик)
           ▼
┌─────────────────────┐     ┌─────────────────────┐
│   Supply Truck /    │     │     Chinook         │
│   Worker            │────▶│  (воздушный грузовик)│
│   boxes: 0..Max     │     └─────────────────────┘
└──────────┬───────────┘
           │ loseOneBox()
           │ (центр забирает ящик)
           ▼
┌─────────────────────┐
│   Supply Center     │
│  (SupplyCenter      │
│   DockUpdate)       │
│   → Money.deposit() │
└──────────┬───────────┘
           │
           ▼
┌─────────────────────┐
│   Money (Player)    │
│   m_money += value  │
└─────────────────────┘

Альтернативный источник:
┌─────────────────────┐
│  HackInternetAI     │──▶ Money.deposit() (периодически)
│  (Unpack→Hack→Pack) │
└─────────────────────┘
```

### 2.13 UpgradedSupplyBoost (бонус снабжения)

Несколько юнитов поддерживают апгрейд, увеличивающий количество денег за ящик:
- `WorkerAIUpdate::getUpgradedSupplyBoost()` — бонус рабочего
- `ChinookAIUpdate::getUpgradedSupplyBoost()` — бонус Chinook
- `SupplyTruckAIUpdate::getUpgradedSupplyBoost()` — базовый (возвращает 0)

Значение `m_upgradedSupplyBoost` добавляется к стандартной стоимости ящика при конвертации в центре снабжения.
