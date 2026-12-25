// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $ShiftScheduleRowsTable extends ShiftScheduleRows
    with TableInfo<$ShiftScheduleRowsTable, ShiftScheduleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ShiftScheduleRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _anchorDateMeta =
      const VerificationMeta('anchorDate');
  @override
  late final GeneratedColumn<DateTime> anchorDate = GeneratedColumn<DateTime>(
      'anchor_date', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _isCurrentMeta =
      const VerificationMeta('isCurrent');
  @override
  late final GeneratedColumn<bool> isCurrent = GeneratedColumn<bool>(
      'is_current', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_current" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _teamCountMeta =
      const VerificationMeta('teamCount');
  @override
  late final GeneratedColumn<int> teamCount = GeneratedColumn<int>(
      'team_count', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(4));
  static const VerificationMeta _teamNamesMeta =
      const VerificationMeta('teamNames');
  @override
  late final GeneratedColumn<String> teamNames = GeneratedColumn<String>(
      'team_names', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('一班,二班,三班,四班'));
  static const VerificationMeta _ourTeamIndexMeta =
      const VerificationMeta('ourTeamIndex');
  @override
  late final GeneratedColumn<int> ourTeamIndex = GeneratedColumn<int>(
      'our_team_index', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _teamOffsetsMeta =
      const VerificationMeta('teamOffsets');
  @override
  late final GeneratedColumn<String> teamOffsets = GeneratedColumn<String>(
      'team_offsets', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _monthlyMeta =
      const VerificationMeta('monthly');
  @override
  late final GeneratedColumn<bool> monthly = GeneratedColumn<bool>(
      'monthly', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("monthly" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _teamSegOffsetsMeta =
      const VerificationMeta('teamSegOffsets');
  @override
  late final GeneratedColumn<String> teamSegOffsets = GeneratedColumn<String>(
      'team_seg_offsets', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        name,
        anchorDate,
        isCurrent,
        teamCount,
        teamNames,
        ourTeamIndex,
        teamOffsets,
        monthly,
        teamSegOffsets
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'shift_schedule_rows';
  @override
  VerificationContext validateIntegrity(Insertable<ShiftScheduleRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('anchor_date')) {
      context.handle(
          _anchorDateMeta,
          anchorDate.isAcceptableOrUnknown(
              data['anchor_date']!, _anchorDateMeta));
    } else if (isInserting) {
      context.missing(_anchorDateMeta);
    }
    if (data.containsKey('is_current')) {
      context.handle(_isCurrentMeta,
          isCurrent.isAcceptableOrUnknown(data['is_current']!, _isCurrentMeta));
    }
    if (data.containsKey('team_count')) {
      context.handle(_teamCountMeta,
          teamCount.isAcceptableOrUnknown(data['team_count']!, _teamCountMeta));
    }
    if (data.containsKey('team_names')) {
      context.handle(_teamNamesMeta,
          teamNames.isAcceptableOrUnknown(data['team_names']!, _teamNamesMeta));
    }
    if (data.containsKey('our_team_index')) {
      context.handle(
          _ourTeamIndexMeta,
          ourTeamIndex.isAcceptableOrUnknown(
              data['our_team_index']!, _ourTeamIndexMeta));
    }
    if (data.containsKey('team_offsets')) {
      context.handle(
          _teamOffsetsMeta,
          teamOffsets.isAcceptableOrUnknown(
              data['team_offsets']!, _teamOffsetsMeta));
    }
    if (data.containsKey('monthly')) {
      context.handle(_monthlyMeta,
          monthly.isAcceptableOrUnknown(data['monthly']!, _monthlyMeta));
    }
    if (data.containsKey('team_seg_offsets')) {
      context.handle(
          _teamSegOffsetsMeta,
          teamSegOffsets.isAcceptableOrUnknown(
              data['team_seg_offsets']!, _teamSegOffsetsMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ShiftScheduleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ShiftScheduleRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      anchorDate: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}anchor_date'])!,
      isCurrent: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_current'])!,
      teamCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}team_count'])!,
      teamNames: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}team_names'])!,
      ourTeamIndex: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}our_team_index'])!,
      teamOffsets: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}team_offsets'])!,
      monthly: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}monthly'])!,
      teamSegOffsets: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}team_seg_offsets'])!,
    );
  }

  @override
  $ShiftScheduleRowsTable createAlias(String alias) {
    return $ShiftScheduleRowsTable(attachedDatabase, alias);
  }
}

class ShiftScheduleRow extends DataClass
    implements Insertable<ShiftScheduleRow> {
  final int id;
  final String name;
  final DateTime anchorDate;
  final bool isCurrent;
  final int teamCount;
  final String teamNames;
  final int ourTeamIndex;
  final String teamOffsets;

  /// 这套方案走**按月锚定**吗（每月 1 号归零，见 `domain/monthly_pattern.dart`）。
  ///
  /// **它是模式唯一的判据** —— 别用「段表空不空」或「周期空不空」去猜：切换模式
  /// 不丢数据，所以两边可以同时非空。老库升上来时恒为 0，行为与升级前逐字相同。
  final bool monthly;

  /// 各班组在**按月切法里的段偏移**（逗号分隔，长度与 [teamCount] 一致）。
  ///
  /// **单位是「段」，不是天** —— 因此与 [teamOffsets] 分开成两列，而不是让同一列
  /// 的含义随 [monthly] 变（那会逼着读代码的人先去别处查标志位）。
  final String teamSegOffsets;
  const ShiftScheduleRow(
      {required this.id,
      required this.name,
      required this.anchorDate,
      required this.isCurrent,
      required this.teamCount,
      required this.teamNames,
      required this.ourTeamIndex,
      required this.teamOffsets,
      required this.monthly,
      required this.teamSegOffsets});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['anchor_date'] = Variable<DateTime>(anchorDate);
    map['is_current'] = Variable<bool>(isCurrent);
    map['team_count'] = Variable<int>(teamCount);
    map['team_names'] = Variable<String>(teamNames);
    map['our_team_index'] = Variable<int>(ourTeamIndex);
    map['team_offsets'] = Variable<String>(teamOffsets);
    map['monthly'] = Variable<bool>(monthly);
    map['team_seg_offsets'] = Variable<String>(teamSegOffsets);
    return map;
  }

  ShiftScheduleRowsCompanion toCompanion(bool nullToAbsent) {
    return ShiftScheduleRowsCompanion(
      id: Value(id),
      name: Value(name),
      anchorDate: Value(anchorDate),
      isCurrent: Value(isCurrent),
      teamCount: Value(teamCount),
      teamNames: Value(teamNames),
      ourTeamIndex: Value(ourTeamIndex),
      teamOffsets: Value(teamOffsets),
      monthly: Value(monthly),
      teamSegOffsets: Value(teamSegOffsets),
    );
  }

  factory ShiftScheduleRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ShiftScheduleRow(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      anchorDate: serializer.fromJson<DateTime>(json['anchorDate']),
      isCurrent: serializer.fromJson<bool>(json['isCurrent']),
      teamCount: serializer.fromJson<int>(json['teamCount']),
      teamNames: serializer.fromJson<String>(json['teamNames']),
      ourTeamIndex: serializer.fromJson<int>(json['ourTeamIndex']),
      teamOffsets: serializer.fromJson<String>(json['teamOffsets']),
      monthly: serializer.fromJson<bool>(json['monthly']),
      teamSegOffsets: serializer.fromJson<String>(json['teamSegOffsets']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'anchorDate': serializer.toJson<DateTime>(anchorDate),
      'isCurrent': serializer.toJson<bool>(isCurrent),
      'teamCount': serializer.toJson<int>(teamCount),
      'teamNames': serializer.toJson<String>(teamNames),
      'ourTeamIndex': serializer.toJson<int>(ourTeamIndex),
      'teamOffsets': serializer.toJson<String>(teamOffsets),
      'monthly': serializer.toJson<bool>(monthly),
      'teamSegOffsets': serializer.toJson<String>(teamSegOffsets),
    };
  }

  ShiftScheduleRow copyWith(
          {int? id,
          String? name,
          DateTime? anchorDate,
          bool? isCurrent,
          int? teamCount,
          String? teamNames,
          int? ourTeamIndex,
          String? teamOffsets,
          bool? monthly,
          String? teamSegOffsets}) =>
      ShiftScheduleRow(
        id: id ?? this.id,
        name: name ?? this.name,
        anchorDate: anchorDate ?? this.anchorDate,
        isCurrent: isCurrent ?? this.isCurrent,
        teamCount: teamCount ?? this.teamCount,
        teamNames: teamNames ?? this.teamNames,
        ourTeamIndex: ourTeamIndex ?? this.ourTeamIndex,
        teamOffsets: teamOffsets ?? this.teamOffsets,
        monthly: monthly ?? this.monthly,
        teamSegOffsets: teamSegOffsets ?? this.teamSegOffsets,
      );
  ShiftScheduleRow copyWithCompanion(ShiftScheduleRowsCompanion data) {
    return ShiftScheduleRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      anchorDate:
          data.anchorDate.present ? data.anchorDate.value : this.anchorDate,
      isCurrent: data.isCurrent.present ? data.isCurrent.value : this.isCurrent,
      teamCount: data.teamCount.present ? data.teamCount.value : this.teamCount,
      teamNames: data.teamNames.present ? data.teamNames.value : this.teamNames,
      ourTeamIndex: data.ourTeamIndex.present
          ? data.ourTeamIndex.value
          : this.ourTeamIndex,
      teamOffsets:
          data.teamOffsets.present ? data.teamOffsets.value : this.teamOffsets,
      monthly: data.monthly.present ? data.monthly.value : this.monthly,
      teamSegOffsets: data.teamSegOffsets.present
          ? data.teamSegOffsets.value
          : this.teamSegOffsets,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ShiftScheduleRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('anchorDate: $anchorDate, ')
          ..write('isCurrent: $isCurrent, ')
          ..write('teamCount: $teamCount, ')
          ..write('teamNames: $teamNames, ')
          ..write('ourTeamIndex: $ourTeamIndex, ')
          ..write('teamOffsets: $teamOffsets, ')
          ..write('monthly: $monthly, ')
          ..write('teamSegOffsets: $teamSegOffsets')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, anchorDate, isCurrent, teamCount,
      teamNames, ourTeamIndex, teamOffsets, monthly, teamSegOffsets);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ShiftScheduleRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.anchorDate == this.anchorDate &&
          other.isCurrent == this.isCurrent &&
          other.teamCount == this.teamCount &&
          other.teamNames == this.teamNames &&
          other.ourTeamIndex == this.ourTeamIndex &&
          other.teamOffsets == this.teamOffsets &&
          other.monthly == this.monthly &&
          other.teamSegOffsets == this.teamSegOffsets);
}

class ShiftScheduleRowsCompanion extends UpdateCompanion<ShiftScheduleRow> {
  final Value<int> id;
  final Value<String> name;
  final Value<DateTime> anchorDate;
  final Value<bool> isCurrent;
  final Value<int> teamCount;
  final Value<String> teamNames;
  final Value<int> ourTeamIndex;
  final Value<String> teamOffsets;
  final Value<bool> monthly;
  final Value<String> teamSegOffsets;
  const ShiftScheduleRowsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.anchorDate = const Value.absent(),
    this.isCurrent = const Value.absent(),
    this.teamCount = const Value.absent(),
    this.teamNames = const Value.absent(),
    this.ourTeamIndex = const Value.absent(),
    this.teamOffsets = const Value.absent(),
    this.monthly = const Value.absent(),
    this.teamSegOffsets = const Value.absent(),
  });
  ShiftScheduleRowsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    required DateTime anchorDate,
    this.isCurrent = const Value.absent(),
    this.teamCount = const Value.absent(),
    this.teamNames = const Value.absent(),
    this.ourTeamIndex = const Value.absent(),
    this.teamOffsets = const Value.absent(),
    this.monthly = const Value.absent(),
    this.teamSegOffsets = const Value.absent(),
  })  : name = Value(name),
        anchorDate = Value(anchorDate);
  static Insertable<ShiftScheduleRow> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<DateTime>? anchorDate,
    Expression<bool>? isCurrent,
    Expression<int>? teamCount,
    Expression<String>? teamNames,
    Expression<int>? ourTeamIndex,
    Expression<String>? teamOffsets,
    Expression<bool>? monthly,
    Expression<String>? teamSegOffsets,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (anchorDate != null) 'anchor_date': anchorDate,
      if (isCurrent != null) 'is_current': isCurrent,
      if (teamCount != null) 'team_count': teamCount,
      if (teamNames != null) 'team_names': teamNames,
      if (ourTeamIndex != null) 'our_team_index': ourTeamIndex,
      if (teamOffsets != null) 'team_offsets': teamOffsets,
      if (monthly != null) 'monthly': monthly,
      if (teamSegOffsets != null) 'team_seg_offsets': teamSegOffsets,
    });
  }

  ShiftScheduleRowsCompanion copyWith(
      {Value<int>? id,
      Value<String>? name,
      Value<DateTime>? anchorDate,
      Value<bool>? isCurrent,
      Value<int>? teamCount,
      Value<String>? teamNames,
      Value<int>? ourTeamIndex,
      Value<String>? teamOffsets,
      Value<bool>? monthly,
      Value<String>? teamSegOffsets}) {
    return ShiftScheduleRowsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      anchorDate: anchorDate ?? this.anchorDate,
      isCurrent: isCurrent ?? this.isCurrent,
      teamCount: teamCount ?? this.teamCount,
      teamNames: teamNames ?? this.teamNames,
      ourTeamIndex: ourTeamIndex ?? this.ourTeamIndex,
      teamOffsets: teamOffsets ?? this.teamOffsets,
      monthly: monthly ?? this.monthly,
      teamSegOffsets: teamSegOffsets ?? this.teamSegOffsets,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (anchorDate.present) {
      map['anchor_date'] = Variable<DateTime>(anchorDate.value);
    }
    if (isCurrent.present) {
      map['is_current'] = Variable<bool>(isCurrent.value);
    }
    if (teamCount.present) {
      map['team_count'] = Variable<int>(teamCount.value);
    }
    if (teamNames.present) {
      map['team_names'] = Variable<String>(teamNames.value);
    }
    if (ourTeamIndex.present) {
      map['our_team_index'] = Variable<int>(ourTeamIndex.value);
    }
    if (teamOffsets.present) {
      map['team_offsets'] = Variable<String>(teamOffsets.value);
    }
    if (monthly.present) {
      map['monthly'] = Variable<bool>(monthly.value);
    }
    if (teamSegOffsets.present) {
      map['team_seg_offsets'] = Variable<String>(teamSegOffsets.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ShiftScheduleRowsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('anchorDate: $anchorDate, ')
          ..write('isCurrent: $isCurrent, ')
          ..write('teamCount: $teamCount, ')
          ..write('teamNames: $teamNames, ')
          ..write('ourTeamIndex: $ourTeamIndex, ')
          ..write('teamOffsets: $teamOffsets, ')
          ..write('monthly: $monthly, ')
          ..write('teamSegOffsets: $teamSegOffsets')
          ..write(')'))
        .toString();
  }
}

class $ScheduleSpanRowsTable extends ScheduleSpanRows
    with TableInfo<$ScheduleSpanRowsTable, ScheduleSpanRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ScheduleSpanRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _scheduleIdMeta =
      const VerificationMeta('scheduleId');
  @override
  late final GeneratedColumn<int> scheduleId = GeneratedColumn<int>(
      'schedule_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _startDateMeta =
      const VerificationMeta('startDate');
  @override
  late final GeneratedColumn<DateTime> startDate = GeneratedColumn<DateTime>(
      'start_date', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _endDateMeta =
      const VerificationMeta('endDate');
  @override
  late final GeneratedColumn<DateTime> endDate = GeneratedColumn<DateTime>(
      'end_date', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [id, scheduleId, startDate, endDate];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'schedule_span_rows';
  @override
  VerificationContext validateIntegrity(Insertable<ScheduleSpanRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('schedule_id')) {
      context.handle(
          _scheduleIdMeta,
          scheduleId.isAcceptableOrUnknown(
              data['schedule_id']!, _scheduleIdMeta));
    } else if (isInserting) {
      context.missing(_scheduleIdMeta);
    }
    if (data.containsKey('start_date')) {
      context.handle(_startDateMeta,
          startDate.isAcceptableOrUnknown(data['start_date']!, _startDateMeta));
    }
    if (data.containsKey('end_date')) {
      context.handle(_endDateMeta,
          endDate.isAcceptableOrUnknown(data['end_date']!, _endDateMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ScheduleSpanRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ScheduleSpanRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      scheduleId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}schedule_id'])!,
      startDate: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}start_date']),
      endDate: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}end_date']),
    );
  }

  @override
  $ScheduleSpanRowsTable createAlias(String alias) {
    return $ScheduleSpanRowsTable(attachedDatabase, alias);
  }
}

class ScheduleSpanRow extends DataClass implements Insertable<ScheduleSpanRow> {
  final int id;

  /// 指向 `shift_schedule_rows.id`。
  final int scheduleId;

  /// 起点（**闭区间**，纯日期，`dateOnly` 口径）；null = 不限起点。
  final DateTime? startDate;

  /// 终点（**闭区间**）；null = 一直持续。
  final DateTime? endDate;
  const ScheduleSpanRow(
      {required this.id,
      required this.scheduleId,
      this.startDate,
      this.endDate});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['schedule_id'] = Variable<int>(scheduleId);
    if (!nullToAbsent || startDate != null) {
      map['start_date'] = Variable<DateTime>(startDate);
    }
    if (!nullToAbsent || endDate != null) {
      map['end_date'] = Variable<DateTime>(endDate);
    }
    return map;
  }

  ScheduleSpanRowsCompanion toCompanion(bool nullToAbsent) {
    return ScheduleSpanRowsCompanion(
      id: Value(id),
      scheduleId: Value(scheduleId),
      startDate: startDate == null && nullToAbsent
          ? const Value.absent()
          : Value(startDate),
      endDate: endDate == null && nullToAbsent
          ? const Value.absent()
          : Value(endDate),
    );
  }

  factory ScheduleSpanRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ScheduleSpanRow(
      id: serializer.fromJson<int>(json['id']),
      scheduleId: serializer.fromJson<int>(json['scheduleId']),
      startDate: serializer.fromJson<DateTime?>(json['startDate']),
      endDate: serializer.fromJson<DateTime?>(json['endDate']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'scheduleId': serializer.toJson<int>(scheduleId),
      'startDate': serializer.toJson<DateTime?>(startDate),
      'endDate': serializer.toJson<DateTime?>(endDate),
    };
  }

  ScheduleSpanRow copyWith(
          {int? id,
          int? scheduleId,
          Value<DateTime?> startDate = const Value.absent(),
          Value<DateTime?> endDate = const Value.absent()}) =>
      ScheduleSpanRow(
        id: id ?? this.id,
        scheduleId: scheduleId ?? this.scheduleId,
        startDate: startDate.present ? startDate.value : this.startDate,
        endDate: endDate.present ? endDate.value : this.endDate,
      );
  ScheduleSpanRow copyWithCompanion(ScheduleSpanRowsCompanion data) {
    return ScheduleSpanRow(
      id: data.id.present ? data.id.value : this.id,
      scheduleId:
          data.scheduleId.present ? data.scheduleId.value : this.scheduleId,
      startDate: data.startDate.present ? data.startDate.value : this.startDate,
      endDate: data.endDate.present ? data.endDate.value : this.endDate,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ScheduleSpanRow(')
          ..write('id: $id, ')
          ..write('scheduleId: $scheduleId, ')
          ..write('startDate: $startDate, ')
          ..write('endDate: $endDate')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, scheduleId, startDate, endDate);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScheduleSpanRow &&
          other.id == this.id &&
          other.scheduleId == this.scheduleId &&
          other.startDate == this.startDate &&
          other.endDate == this.endDate);
}

class ScheduleSpanRowsCompanion extends UpdateCompanion<ScheduleSpanRow> {
  final Value<int> id;
  final Value<int> scheduleId;
  final Value<DateTime?> startDate;
  final Value<DateTime?> endDate;
  const ScheduleSpanRowsCompanion({
    this.id = const Value.absent(),
    this.scheduleId = const Value.absent(),
    this.startDate = const Value.absent(),
    this.endDate = const Value.absent(),
  });
  ScheduleSpanRowsCompanion.insert({
    this.id = const Value.absent(),
    required int scheduleId,
    this.startDate = const Value.absent(),
    this.endDate = const Value.absent(),
  }) : scheduleId = Value(scheduleId);
  static Insertable<ScheduleSpanRow> custom({
    Expression<int>? id,
    Expression<int>? scheduleId,
    Expression<DateTime>? startDate,
    Expression<DateTime>? endDate,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (scheduleId != null) 'schedule_id': scheduleId,
      if (startDate != null) 'start_date': startDate,
      if (endDate != null) 'end_date': endDate,
    });
  }

  ScheduleSpanRowsCompanion copyWith(
      {Value<int>? id,
      Value<int>? scheduleId,
      Value<DateTime?>? startDate,
      Value<DateTime?>? endDate}) {
    return ScheduleSpanRowsCompanion(
      id: id ?? this.id,
      scheduleId: scheduleId ?? this.scheduleId,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (scheduleId.present) {
      map['schedule_id'] = Variable<int>(scheduleId.value);
    }
    if (startDate.present) {
      map['start_date'] = Variable<DateTime>(startDate.value);
    }
    if (endDate.present) {
      map['end_date'] = Variable<DateTime>(endDate.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ScheduleSpanRowsCompanion(')
          ..write('id: $id, ')
          ..write('scheduleId: $scheduleId, ')
          ..write('startDate: $startDate, ')
          ..write('endDate: $endDate')
          ..write(')'))
        .toString();
  }
}

class $ScheduleOverlayRowsTable extends ScheduleOverlayRows
    with TableInfo<$ScheduleOverlayRowsTable, ScheduleOverlayRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ScheduleOverlayRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _scheduleIdMeta =
      const VerificationMeta('scheduleId');
  @override
  late final GeneratedColumn<int> scheduleId = GeneratedColumn<int>(
      'schedule_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'));
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
      'label', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<int> color = GeneratedColumn<int>(
      'color', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _sortOrderMeta =
      const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
      'sort_order', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _enabledMeta =
      const VerificationMeta('enabled');
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
      'enabled', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("enabled" IN (0, 1))'),
      defaultValue: const Constant(true));
  static const VerificationMeta _startDateMeta =
      const VerificationMeta('startDate');
  @override
  late final GeneratedColumn<DateTime> startDate = GeneratedColumn<DateTime>(
      'start_date', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _endDateMeta =
      const VerificationMeta('endDate');
  @override
  late final GeneratedColumn<DateTime> endDate = GeneratedColumn<DateTime>(
      'end_date', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns =>
      [id, scheduleId, label, color, sortOrder, enabled, startDate, endDate];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'schedule_overlay_rows';
  @override
  VerificationContext validateIntegrity(Insertable<ScheduleOverlayRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('schedule_id')) {
      context.handle(
          _scheduleIdMeta,
          scheduleId.isAcceptableOrUnknown(
              data['schedule_id']!, _scheduleIdMeta));
    } else if (isInserting) {
      context.missing(_scheduleIdMeta);
    }
    if (data.containsKey('label')) {
      context.handle(
          _labelMeta, label.isAcceptableOrUnknown(data['label']!, _labelMeta));
    }
    if (data.containsKey('color')) {
      context.handle(
          _colorMeta, color.isAcceptableOrUnknown(data['color']!, _colorMeta));
    }
    if (data.containsKey('sort_order')) {
      context.handle(_sortOrderMeta,
          sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta));
    }
    if (data.containsKey('enabled')) {
      context.handle(_enabledMeta,
          enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta));
    }
    if (data.containsKey('start_date')) {
      context.handle(_startDateMeta,
          startDate.isAcceptableOrUnknown(data['start_date']!, _startDateMeta));
    }
    if (data.containsKey('end_date')) {
      context.handle(_endDateMeta,
          endDate.isAcceptableOrUnknown(data['end_date']!, _endDateMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ScheduleOverlayRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ScheduleOverlayRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      scheduleId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}schedule_id'])!,
      label: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}label']),
      color: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}color']),
      sortOrder: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}sort_order'])!,
      enabled: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}enabled'])!,
      startDate: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}start_date']),
      endDate: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}end_date']),
    );
  }

  @override
  $ScheduleOverlayRowsTable createAlias(String alias) {
    return $ScheduleOverlayRowsTable(attachedDatabase, alias);
  }
}

class ScheduleOverlayRow extends DataClass
    implements Insertable<ScheduleOverlayRow> {
  final int id;
  final int scheduleId;

  /// 展示名；空 = 用方案自己的名字。
  final String? label;

  /// 展示色（ARGB）；空 = 用班次自己的颜色。
  final int? color;
  final int sortOrder;

  /// 开关：关掉只是不参与当天的叠加（配置保留），不是删除。
  final bool enabled;

  /// 生效区间（**闭区间**、纯日期，`dateOnly` 口径）；null = 不限。
  final DateTime? startDate;
  final DateTime? endDate;
  const ScheduleOverlayRow(
      {required this.id,
      required this.scheduleId,
      this.label,
      this.color,
      required this.sortOrder,
      required this.enabled,
      this.startDate,
      this.endDate});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['schedule_id'] = Variable<int>(scheduleId);
    if (!nullToAbsent || label != null) {
      map['label'] = Variable<String>(label);
    }
    if (!nullToAbsent || color != null) {
      map['color'] = Variable<int>(color);
    }
    map['sort_order'] = Variable<int>(sortOrder);
    map['enabled'] = Variable<bool>(enabled);
    if (!nullToAbsent || startDate != null) {
      map['start_date'] = Variable<DateTime>(startDate);
    }
    if (!nullToAbsent || endDate != null) {
      map['end_date'] = Variable<DateTime>(endDate);
    }
    return map;
  }

  ScheduleOverlayRowsCompanion toCompanion(bool nullToAbsent) {
    return ScheduleOverlayRowsCompanion(
      id: Value(id),
      scheduleId: Value(scheduleId),
      label:
          label == null && nullToAbsent ? const Value.absent() : Value(label),
      color:
          color == null && nullToAbsent ? const Value.absent() : Value(color),
      sortOrder: Value(sortOrder),
      enabled: Value(enabled),
      startDate: startDate == null && nullToAbsent
          ? const Value.absent()
          : Value(startDate),
      endDate: endDate == null && nullToAbsent
          ? const Value.absent()
          : Value(endDate),
    );
  }

  factory ScheduleOverlayRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ScheduleOverlayRow(
      id: serializer.fromJson<int>(json['id']),
      scheduleId: serializer.fromJson<int>(json['scheduleId']),
      label: serializer.fromJson<String?>(json['label']),
      color: serializer.fromJson<int?>(json['color']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      startDate: serializer.fromJson<DateTime?>(json['startDate']),
      endDate: serializer.fromJson<DateTime?>(json['endDate']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'scheduleId': serializer.toJson<int>(scheduleId),
      'label': serializer.toJson<String?>(label),
      'color': serializer.toJson<int?>(color),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'enabled': serializer.toJson<bool>(enabled),
      'startDate': serializer.toJson<DateTime?>(startDate),
      'endDate': serializer.toJson<DateTime?>(endDate),
    };
  }

  ScheduleOverlayRow copyWith(
          {int? id,
          int? scheduleId,
          Value<String?> label = const Value.absent(),
          Value<int?> color = const Value.absent(),
          int? sortOrder,
          bool? enabled,
          Value<DateTime?> startDate = const Value.absent(),
          Value<DateTime?> endDate = const Value.absent()}) =>
      ScheduleOverlayRow(
        id: id ?? this.id,
        scheduleId: scheduleId ?? this.scheduleId,
        label: label.present ? label.value : this.label,
        color: color.present ? color.value : this.color,
        sortOrder: sortOrder ?? this.sortOrder,
        enabled: enabled ?? this.enabled,
        startDate: startDate.present ? startDate.value : this.startDate,
        endDate: endDate.present ? endDate.value : this.endDate,
      );
  ScheduleOverlayRow copyWithCompanion(ScheduleOverlayRowsCompanion data) {
    return ScheduleOverlayRow(
      id: data.id.present ? data.id.value : this.id,
      scheduleId:
          data.scheduleId.present ? data.scheduleId.value : this.scheduleId,
      label: data.label.present ? data.label.value : this.label,
      color: data.color.present ? data.color.value : this.color,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      startDate: data.startDate.present ? data.startDate.value : this.startDate,
      endDate: data.endDate.present ? data.endDate.value : this.endDate,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ScheduleOverlayRow(')
          ..write('id: $id, ')
          ..write('scheduleId: $scheduleId, ')
          ..write('label: $label, ')
          ..write('color: $color, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('enabled: $enabled, ')
          ..write('startDate: $startDate, ')
          ..write('endDate: $endDate')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id, scheduleId, label, color, sortOrder, enabled, startDate, endDate);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScheduleOverlayRow &&
          other.id == this.id &&
          other.scheduleId == this.scheduleId &&
          other.label == this.label &&
          other.color == this.color &&
          other.sortOrder == this.sortOrder &&
          other.enabled == this.enabled &&
          other.startDate == this.startDate &&
          other.endDate == this.endDate);
}

class ScheduleOverlayRowsCompanion extends UpdateCompanion<ScheduleOverlayRow> {
  final Value<int> id;
  final Value<int> scheduleId;
  final Value<String?> label;
  final Value<int?> color;
  final Value<int> sortOrder;
  final Value<bool> enabled;
  final Value<DateTime?> startDate;
  final Value<DateTime?> endDate;
  const ScheduleOverlayRowsCompanion({
    this.id = const Value.absent(),
    this.scheduleId = const Value.absent(),
    this.label = const Value.absent(),
    this.color = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.enabled = const Value.absent(),
    this.startDate = const Value.absent(),
    this.endDate = const Value.absent(),
  });
  ScheduleOverlayRowsCompanion.insert({
    this.id = const Value.absent(),
    required int scheduleId,
    this.label = const Value.absent(),
    this.color = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.enabled = const Value.absent(),
    this.startDate = const Value.absent(),
    this.endDate = const Value.absent(),
  }) : scheduleId = Value(scheduleId);
  static Insertable<ScheduleOverlayRow> custom({
    Expression<int>? id,
    Expression<int>? scheduleId,
    Expression<String>? label,
    Expression<int>? color,
    Expression<int>? sortOrder,
    Expression<bool>? enabled,
    Expression<DateTime>? startDate,
    Expression<DateTime>? endDate,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (scheduleId != null) 'schedule_id': scheduleId,
      if (label != null) 'label': label,
      if (color != null) 'color': color,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (enabled != null) 'enabled': enabled,
      if (startDate != null) 'start_date': startDate,
      if (endDate != null) 'end_date': endDate,
    });
  }

  ScheduleOverlayRowsCompanion copyWith(
      {Value<int>? id,
      Value<int>? scheduleId,
      Value<String?>? label,
      Value<int?>? color,
      Value<int>? sortOrder,
      Value<bool>? enabled,
      Value<DateTime?>? startDate,
      Value<DateTime?>? endDate}) {
    return ScheduleOverlayRowsCompanion(
      id: id ?? this.id,
      scheduleId: scheduleId ?? this.scheduleId,
      label: label ?? this.label,
      color: color ?? this.color,
      sortOrder: sortOrder ?? this.sortOrder,
      enabled: enabled ?? this.enabled,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (scheduleId.present) {
      map['schedule_id'] = Variable<int>(scheduleId.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (color.present) {
      map['color'] = Variable<int>(color.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (startDate.present) {
      map['start_date'] = Variable<DateTime>(startDate.value);
    }
    if (endDate.present) {
      map['end_date'] = Variable<DateTime>(endDate.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ScheduleOverlayRowsCompanion(')
          ..write('id: $id, ')
          ..write('scheduleId: $scheduleId, ')
          ..write('label: $label, ')
          ..write('color: $color, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('enabled: $enabled, ')
          ..write('startDate: $startDate, ')
          ..write('endDate: $endDate')
          ..write(')'))
        .toString();
  }
}

class $ShiftManualShiftRowsTable extends ShiftManualShiftRows
    with TableInfo<$ShiftManualShiftRowsTable, ShiftManualShiftRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ShiftManualShiftRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<int> day = GeneratedColumn<int>(
      'day', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _abbrMeta = const VerificationMeta('abbr');
  @override
  late final GeneratedColumn<String> abbr = GeneratedColumn<String>(
      'abbr', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _startMinuteMeta =
      const VerificationMeta('startMinute');
  @override
  late final GeneratedColumn<int> startMinute = GeneratedColumn<int>(
      'start_minute', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _endMinuteMeta =
      const VerificationMeta('endMinute');
  @override
  late final GeneratedColumn<int> endMinute = GeneratedColumn<int>(
      'end_minute', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<int> color = GeneratedColumn<int>(
      'color', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0xFF5B7FFF));
  static const VerificationMeta _isNightMeta =
      const VerificationMeta('isNight');
  @override
  late final GeneratedColumn<bool> isNight = GeneratedColumn<bool>(
      'is_night', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_night" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _alarmStartMeta =
      const VerificationMeta('alarmStart');
  @override
  late final GeneratedColumn<bool> alarmStart = GeneratedColumn<bool>(
      'alarm_start', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("alarm_start" IN (0, 1))'),
      defaultValue: const Constant(true));
  static const VerificationMeta _alarmEndMeta =
      const VerificationMeta('alarmEnd');
  @override
  late final GeneratedColumn<bool> alarmEnd = GeneratedColumn<bool>(
      'alarm_end', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("alarm_end" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _alarmEnabledMeta =
      const VerificationMeta('alarmEnabled');
  @override
  late final GeneratedColumn<bool> alarmEnabled = GeneratedColumn<bool>(
      'alarm_enabled', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("alarm_enabled" IN (0, 1))'),
      defaultValue: const Constant(true));
  @override
  List<GeneratedColumn> get $columns => [
        day,
        name,
        abbr,
        startMinute,
        endMinute,
        color,
        isNight,
        alarmStart,
        alarmEnd,
        alarmEnabled
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'shift_manual_shift_rows';
  @override
  VerificationContext validateIntegrity(
      Insertable<ShiftManualShiftRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('day')) {
      context.handle(
          _dayMeta, day.isAcceptableOrUnknown(data['day']!, _dayMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('abbr')) {
      context.handle(
          _abbrMeta, abbr.isAcceptableOrUnknown(data['abbr']!, _abbrMeta));
    }
    if (data.containsKey('start_minute')) {
      context.handle(
          _startMinuteMeta,
          startMinute.isAcceptableOrUnknown(
              data['start_minute']!, _startMinuteMeta));
    } else if (isInserting) {
      context.missing(_startMinuteMeta);
    }
    if (data.containsKey('end_minute')) {
      context.handle(_endMinuteMeta,
          endMinute.isAcceptableOrUnknown(data['end_minute']!, _endMinuteMeta));
    } else if (isInserting) {
      context.missing(_endMinuteMeta);
    }
    if (data.containsKey('color')) {
      context.handle(
          _colorMeta, color.isAcceptableOrUnknown(data['color']!, _colorMeta));
    }
    if (data.containsKey('is_night')) {
      context.handle(_isNightMeta,
          isNight.isAcceptableOrUnknown(data['is_night']!, _isNightMeta));
    }
    if (data.containsKey('alarm_start')) {
      context.handle(
          _alarmStartMeta,
          alarmStart.isAcceptableOrUnknown(
              data['alarm_start']!, _alarmStartMeta));
    }
    if (data.containsKey('alarm_end')) {
      context.handle(_alarmEndMeta,
          alarmEnd.isAcceptableOrUnknown(data['alarm_end']!, _alarmEndMeta));
    }
    if (data.containsKey('alarm_enabled')) {
      context.handle(
          _alarmEnabledMeta,
          alarmEnabled.isAcceptableOrUnknown(
              data['alarm_enabled']!, _alarmEnabledMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {day};
  @override
  ShiftManualShiftRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ShiftManualShiftRow(
      day: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}day'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      abbr: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}abbr']),
      startMinute: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}start_minute'])!,
      endMinute: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}end_minute'])!,
      color: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}color'])!,
      isNight: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_night'])!,
      alarmStart: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}alarm_start'])!,
      alarmEnd: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}alarm_end'])!,
      alarmEnabled: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}alarm_enabled'])!,
    );
  }

  @override
  $ShiftManualShiftRowsTable createAlias(String alias) {
    return $ShiftManualShiftRowsTable(attachedDatabase, alias);
  }
}

class ShiftManualShiftRow extends DataClass
    implements Insertable<ShiftManualShiftRow> {
  final int day;
  final String name;
  final String? abbr;
  final int startMinute;
  final int endMinute;
  final int color;
  final bool isNight;
  final bool alarmStart;
  final bool alarmEnd;
  final bool alarmEnabled;
  const ShiftManualShiftRow(
      {required this.day,
      required this.name,
      this.abbr,
      required this.startMinute,
      required this.endMinute,
      required this.color,
      required this.isNight,
      required this.alarmStart,
      required this.alarmEnd,
      required this.alarmEnabled});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['day'] = Variable<int>(day);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || abbr != null) {
      map['abbr'] = Variable<String>(abbr);
    }
    map['start_minute'] = Variable<int>(startMinute);
    map['end_minute'] = Variable<int>(endMinute);
    map['color'] = Variable<int>(color);
    map['is_night'] = Variable<bool>(isNight);
    map['alarm_start'] = Variable<bool>(alarmStart);
    map['alarm_end'] = Variable<bool>(alarmEnd);
    map['alarm_enabled'] = Variable<bool>(alarmEnabled);
    return map;
  }

  ShiftManualShiftRowsCompanion toCompanion(bool nullToAbsent) {
    return ShiftManualShiftRowsCompanion(
      day: Value(day),
      name: Value(name),
      abbr: abbr == null && nullToAbsent ? const Value.absent() : Value(abbr),
      startMinute: Value(startMinute),
      endMinute: Value(endMinute),
      color: Value(color),
      isNight: Value(isNight),
      alarmStart: Value(alarmStart),
      alarmEnd: Value(alarmEnd),
      alarmEnabled: Value(alarmEnabled),
    );
  }

  factory ShiftManualShiftRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ShiftManualShiftRow(
      day: serializer.fromJson<int>(json['day']),
      name: serializer.fromJson<String>(json['name']),
      abbr: serializer.fromJson<String?>(json['abbr']),
      startMinute: serializer.fromJson<int>(json['startMinute']),
      endMinute: serializer.fromJson<int>(json['endMinute']),
      color: serializer.fromJson<int>(json['color']),
      isNight: serializer.fromJson<bool>(json['isNight']),
      alarmStart: serializer.fromJson<bool>(json['alarmStart']),
      alarmEnd: serializer.fromJson<bool>(json['alarmEnd']),
      alarmEnabled: serializer.fromJson<bool>(json['alarmEnabled']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'day': serializer.toJson<int>(day),
      'name': serializer.toJson<String>(name),
      'abbr': serializer.toJson<String?>(abbr),
      'startMinute': serializer.toJson<int>(startMinute),
      'endMinute': serializer.toJson<int>(endMinute),
      'color': serializer.toJson<int>(color),
      'isNight': serializer.toJson<bool>(isNight),
      'alarmStart': serializer.toJson<bool>(alarmStart),
      'alarmEnd': serializer.toJson<bool>(alarmEnd),
      'alarmEnabled': serializer.toJson<bool>(alarmEnabled),
    };
  }

  ShiftManualShiftRow copyWith(
          {int? day,
          String? name,
          Value<String?> abbr = const Value.absent(),
          int? startMinute,
          int? endMinute,
          int? color,
          bool? isNight,
          bool? alarmStart,
          bool? alarmEnd,
          bool? alarmEnabled}) =>
      ShiftManualShiftRow(
        day: day ?? this.day,
        name: name ?? this.name,
        abbr: abbr.present ? abbr.value : this.abbr,
        startMinute: startMinute ?? this.startMinute,
        endMinute: endMinute ?? this.endMinute,
        color: color ?? this.color,
        isNight: isNight ?? this.isNight,
        alarmStart: alarmStart ?? this.alarmStart,
        alarmEnd: alarmEnd ?? this.alarmEnd,
        alarmEnabled: alarmEnabled ?? this.alarmEnabled,
      );
  ShiftManualShiftRow copyWithCompanion(ShiftManualShiftRowsCompanion data) {
    return ShiftManualShiftRow(
      day: data.day.present ? data.day.value : this.day,
      name: data.name.present ? data.name.value : this.name,
      abbr: data.abbr.present ? data.abbr.value : this.abbr,
      startMinute:
          data.startMinute.present ? data.startMinute.value : this.startMinute,
      endMinute: data.endMinute.present ? data.endMinute.value : this.endMinute,
      color: data.color.present ? data.color.value : this.color,
      isNight: data.isNight.present ? data.isNight.value : this.isNight,
      alarmStart:
          data.alarmStart.present ? data.alarmStart.value : this.alarmStart,
      alarmEnd: data.alarmEnd.present ? data.alarmEnd.value : this.alarmEnd,
      alarmEnabled: data.alarmEnabled.present
          ? data.alarmEnabled.value
          : this.alarmEnabled,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ShiftManualShiftRow(')
          ..write('day: $day, ')
          ..write('name: $name, ')
          ..write('abbr: $abbr, ')
          ..write('startMinute: $startMinute, ')
          ..write('endMinute: $endMinute, ')
          ..write('color: $color, ')
          ..write('isNight: $isNight, ')
          ..write('alarmStart: $alarmStart, ')
          ..write('alarmEnd: $alarmEnd, ')
          ..write('alarmEnabled: $alarmEnabled')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(day, name, abbr, startMinute, endMinute,
      color, isNight, alarmStart, alarmEnd, alarmEnabled);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ShiftManualShiftRow &&
          other.day == this.day &&
          other.name == this.name &&
          other.abbr == this.abbr &&
          other.startMinute == this.startMinute &&
          other.endMinute == this.endMinute &&
          other.color == this.color &&
          other.isNight == this.isNight &&
          other.alarmStart == this.alarmStart &&
          other.alarmEnd == this.alarmEnd &&
          other.alarmEnabled == this.alarmEnabled);
}

class ShiftManualShiftRowsCompanion
    extends UpdateCompanion<ShiftManualShiftRow> {
  final Value<int> day;
  final Value<String> name;
  final Value<String?> abbr;
  final Value<int> startMinute;
  final Value<int> endMinute;
  final Value<int> color;
  final Value<bool> isNight;
  final Value<bool> alarmStart;
  final Value<bool> alarmEnd;
  final Value<bool> alarmEnabled;
  const ShiftManualShiftRowsCompanion({
    this.day = const Value.absent(),
    this.name = const Value.absent(),
    this.abbr = const Value.absent(),
    this.startMinute = const Value.absent(),
    this.endMinute = const Value.absent(),
    this.color = const Value.absent(),
    this.isNight = const Value.absent(),
    this.alarmStart = const Value.absent(),
    this.alarmEnd = const Value.absent(),
    this.alarmEnabled = const Value.absent(),
  });
  ShiftManualShiftRowsCompanion.insert({
    this.day = const Value.absent(),
    required String name,
    this.abbr = const Value.absent(),
    required int startMinute,
    required int endMinute,
    this.color = const Value.absent(),
    this.isNight = const Value.absent(),
    this.alarmStart = const Value.absent(),
    this.alarmEnd = const Value.absent(),
    this.alarmEnabled = const Value.absent(),
  })  : name = Value(name),
        startMinute = Value(startMinute),
        endMinute = Value(endMinute);
  static Insertable<ShiftManualShiftRow> custom({
    Expression<int>? day,
    Expression<String>? name,
    Expression<String>? abbr,
    Expression<int>? startMinute,
    Expression<int>? endMinute,
    Expression<int>? color,
    Expression<bool>? isNight,
    Expression<bool>? alarmStart,
    Expression<bool>? alarmEnd,
    Expression<bool>? alarmEnabled,
  }) {
    return RawValuesInsertable({
      if (day != null) 'day': day,
      if (name != null) 'name': name,
      if (abbr != null) 'abbr': abbr,
      if (startMinute != null) 'start_minute': startMinute,
      if (endMinute != null) 'end_minute': endMinute,
      if (color != null) 'color': color,
      if (isNight != null) 'is_night': isNight,
      if (alarmStart != null) 'alarm_start': alarmStart,
      if (alarmEnd != null) 'alarm_end': alarmEnd,
      if (alarmEnabled != null) 'alarm_enabled': alarmEnabled,
    });
  }

  ShiftManualShiftRowsCompanion copyWith(
      {Value<int>? day,
      Value<String>? name,
      Value<String?>? abbr,
      Value<int>? startMinute,
      Value<int>? endMinute,
      Value<int>? color,
      Value<bool>? isNight,
      Value<bool>? alarmStart,
      Value<bool>? alarmEnd,
      Value<bool>? alarmEnabled}) {
    return ShiftManualShiftRowsCompanion(
      day: day ?? this.day,
      name: name ?? this.name,
      abbr: abbr ?? this.abbr,
      startMinute: startMinute ?? this.startMinute,
      endMinute: endMinute ?? this.endMinute,
      color: color ?? this.color,
      isNight: isNight ?? this.isNight,
      alarmStart: alarmStart ?? this.alarmStart,
      alarmEnd: alarmEnd ?? this.alarmEnd,
      alarmEnabled: alarmEnabled ?? this.alarmEnabled,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (day.present) {
      map['day'] = Variable<int>(day.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (abbr.present) {
      map['abbr'] = Variable<String>(abbr.value);
    }
    if (startMinute.present) {
      map['start_minute'] = Variable<int>(startMinute.value);
    }
    if (endMinute.present) {
      map['end_minute'] = Variable<int>(endMinute.value);
    }
    if (color.present) {
      map['color'] = Variable<int>(color.value);
    }
    if (isNight.present) {
      map['is_night'] = Variable<bool>(isNight.value);
    }
    if (alarmStart.present) {
      map['alarm_start'] = Variable<bool>(alarmStart.value);
    }
    if (alarmEnd.present) {
      map['alarm_end'] = Variable<bool>(alarmEnd.value);
    }
    if (alarmEnabled.present) {
      map['alarm_enabled'] = Variable<bool>(alarmEnabled.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ShiftManualShiftRowsCompanion(')
          ..write('day: $day, ')
          ..write('name: $name, ')
          ..write('abbr: $abbr, ')
          ..write('startMinute: $startMinute, ')
          ..write('endMinute: $endMinute, ')
          ..write('color: $color, ')
          ..write('isNight: $isNight, ')
          ..write('alarmStart: $alarmStart, ')
          ..write('alarmEnd: $alarmEnd, ')
          ..write('alarmEnabled: $alarmEnabled')
          ..write(')'))
        .toString();
  }
}

class $ShiftClassRowsTable extends ShiftClassRows
    with TableInfo<$ShiftClassRowsTable, ShiftClassRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ShiftClassRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _scheduleIdMeta =
      const VerificationMeta('scheduleId');
  @override
  late final GeneratedColumn<int> scheduleId = GeneratedColumn<int>(
      'schedule_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _orderMeta = const VerificationMeta('order');
  @override
  late final GeneratedColumn<int> order = GeneratedColumn<int>(
      'order', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _abbrMeta = const VerificationMeta('abbr');
  @override
  late final GeneratedColumn<String> abbr = GeneratedColumn<String>(
      'abbr', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _startMinuteMeta =
      const VerificationMeta('startMinute');
  @override
  late final GeneratedColumn<int> startMinute = GeneratedColumn<int>(
      'start_minute', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _endMinuteMeta =
      const VerificationMeta('endMinute');
  @override
  late final GeneratedColumn<int> endMinute = GeneratedColumn<int>(
      'end_minute', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _isRestMeta = const VerificationMeta('isRest');
  @override
  late final GeneratedColumn<bool> isRest = GeneratedColumn<bool>(
      'is_rest', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_rest" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _isNightMeta =
      const VerificationMeta('isNight');
  @override
  late final GeneratedColumn<bool> isNight = GeneratedColumn<bool>(
      'is_night', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_night" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<int> color = GeneratedColumn<int>(
      'color', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0xFF5B7FFF));
  static const VerificationMeta _alarmEnabledMeta =
      const VerificationMeta('alarmEnabled');
  @override
  late final GeneratedColumn<bool> alarmEnabled = GeneratedColumn<bool>(
      'alarm_enabled', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("alarm_enabled" IN (0, 1))'),
      defaultValue: const Constant(false));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        scheduleId,
        order,
        name,
        abbr,
        startMinute,
        endMinute,
        isRest,
        isNight,
        color,
        alarmEnabled
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'shift_class_rows';
  @override
  VerificationContext validateIntegrity(Insertable<ShiftClassRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('schedule_id')) {
      context.handle(
          _scheduleIdMeta,
          scheduleId.isAcceptableOrUnknown(
              data['schedule_id']!, _scheduleIdMeta));
    } else if (isInserting) {
      context.missing(_scheduleIdMeta);
    }
    if (data.containsKey('order')) {
      context.handle(
          _orderMeta, order.isAcceptableOrUnknown(data['order']!, _orderMeta));
    } else if (isInserting) {
      context.missing(_orderMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('abbr')) {
      context.handle(
          _abbrMeta, abbr.isAcceptableOrUnknown(data['abbr']!, _abbrMeta));
    }
    if (data.containsKey('start_minute')) {
      context.handle(
          _startMinuteMeta,
          startMinute.isAcceptableOrUnknown(
              data['start_minute']!, _startMinuteMeta));
    }
    if (data.containsKey('end_minute')) {
      context.handle(_endMinuteMeta,
          endMinute.isAcceptableOrUnknown(data['end_minute']!, _endMinuteMeta));
    }
    if (data.containsKey('is_rest')) {
      context.handle(_isRestMeta,
          isRest.isAcceptableOrUnknown(data['is_rest']!, _isRestMeta));
    }
    if (data.containsKey('is_night')) {
      context.handle(_isNightMeta,
          isNight.isAcceptableOrUnknown(data['is_night']!, _isNightMeta));
    }
    if (data.containsKey('color')) {
      context.handle(
          _colorMeta, color.isAcceptableOrUnknown(data['color']!, _colorMeta));
    }
    if (data.containsKey('alarm_enabled')) {
      context.handle(
          _alarmEnabledMeta,
          alarmEnabled.isAcceptableOrUnknown(
              data['alarm_enabled']!, _alarmEnabledMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ShiftClassRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ShiftClassRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      scheduleId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}schedule_id'])!,
      order: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}order'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      abbr: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}abbr']),
      startMinute: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}start_minute']),
      endMinute: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}end_minute']),
      isRest: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_rest'])!,
      isNight: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_night'])!,
      color: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}color'])!,
      alarmEnabled: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}alarm_enabled'])!,
    );
  }

  @override
  $ShiftClassRowsTable createAlias(String alias) {
    return $ShiftClassRowsTable(attachedDatabase, alias);
  }
}

class ShiftClassRow extends DataClass implements Insertable<ShiftClassRow> {
  final int id;
  final int scheduleId;
  final int order;
  final String name;

  /// 日历格子里的 1~2 字简称；为空时按名称推断。
  final String? abbr;
  final int? startMinute;
  final int? endMinute;
  final bool isRest;

  /// 算不算夜班（统计页「夜班天数」的唯一判据）。
  ///
  /// 不从名字或「跨不跨午夜」推断：24 小时值班也跨午夜。内置模板按角色自动标，
  /// 用户自建班次在编辑器里手动开；老库升级后一律 0。
  final bool isNight;
  final int color;
  final bool alarmEnabled;
  const ShiftClassRow(
      {required this.id,
      required this.scheduleId,
      required this.order,
      required this.name,
      this.abbr,
      this.startMinute,
      this.endMinute,
      required this.isRest,
      required this.isNight,
      required this.color,
      required this.alarmEnabled});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['schedule_id'] = Variable<int>(scheduleId);
    map['order'] = Variable<int>(order);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || abbr != null) {
      map['abbr'] = Variable<String>(abbr);
    }
    if (!nullToAbsent || startMinute != null) {
      map['start_minute'] = Variable<int>(startMinute);
    }
    if (!nullToAbsent || endMinute != null) {
      map['end_minute'] = Variable<int>(endMinute);
    }
    map['is_rest'] = Variable<bool>(isRest);
    map['is_night'] = Variable<bool>(isNight);
    map['color'] = Variable<int>(color);
    map['alarm_enabled'] = Variable<bool>(alarmEnabled);
    return map;
  }

  ShiftClassRowsCompanion toCompanion(bool nullToAbsent) {
    return ShiftClassRowsCompanion(
      id: Value(id),
      scheduleId: Value(scheduleId),
      order: Value(order),
      name: Value(name),
      abbr: abbr == null && nullToAbsent ? const Value.absent() : Value(abbr),
      startMinute: startMinute == null && nullToAbsent
          ? const Value.absent()
          : Value(startMinute),
      endMinute: endMinute == null && nullToAbsent
          ? const Value.absent()
          : Value(endMinute),
      isRest: Value(isRest),
      isNight: Value(isNight),
      color: Value(color),
      alarmEnabled: Value(alarmEnabled),
    );
  }

  factory ShiftClassRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ShiftClassRow(
      id: serializer.fromJson<int>(json['id']),
      scheduleId: serializer.fromJson<int>(json['scheduleId']),
      order: serializer.fromJson<int>(json['order']),
      name: serializer.fromJson<String>(json['name']),
      abbr: serializer.fromJson<String?>(json['abbr']),
      startMinute: serializer.fromJson<int?>(json['startMinute']),
      endMinute: serializer.fromJson<int?>(json['endMinute']),
      isRest: serializer.fromJson<bool>(json['isRest']),
      isNight: serializer.fromJson<bool>(json['isNight']),
      color: serializer.fromJson<int>(json['color']),
      alarmEnabled: serializer.fromJson<bool>(json['alarmEnabled']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'scheduleId': serializer.toJson<int>(scheduleId),
      'order': serializer.toJson<int>(order),
      'name': serializer.toJson<String>(name),
      'abbr': serializer.toJson<String?>(abbr),
      'startMinute': serializer.toJson<int?>(startMinute),
      'endMinute': serializer.toJson<int?>(endMinute),
      'isRest': serializer.toJson<bool>(isRest),
      'isNight': serializer.toJson<bool>(isNight),
      'color': serializer.toJson<int>(color),
      'alarmEnabled': serializer.toJson<bool>(alarmEnabled),
    };
  }

  ShiftClassRow copyWith(
          {int? id,
          int? scheduleId,
          int? order,
          String? name,
          Value<String?> abbr = const Value.absent(),
          Value<int?> startMinute = const Value.absent(),
          Value<int?> endMinute = const Value.absent(),
          bool? isRest,
          bool? isNight,
          int? color,
          bool? alarmEnabled}) =>
      ShiftClassRow(
        id: id ?? this.id,
        scheduleId: scheduleId ?? this.scheduleId,
        order: order ?? this.order,
        name: name ?? this.name,
        abbr: abbr.present ? abbr.value : this.abbr,
        startMinute: startMinute.present ? startMinute.value : this.startMinute,
        endMinute: endMinute.present ? endMinute.value : this.endMinute,
        isRest: isRest ?? this.isRest,
        isNight: isNight ?? this.isNight,
        color: color ?? this.color,
        alarmEnabled: alarmEnabled ?? this.alarmEnabled,
      );
  ShiftClassRow copyWithCompanion(ShiftClassRowsCompanion data) {
    return ShiftClassRow(
      id: data.id.present ? data.id.value : this.id,
      scheduleId:
          data.scheduleId.present ? data.scheduleId.value : this.scheduleId,
      order: data.order.present ? data.order.value : this.order,
      name: data.name.present ? data.name.value : this.name,
      abbr: data.abbr.present ? data.abbr.value : this.abbr,
      startMinute:
          data.startMinute.present ? data.startMinute.value : this.startMinute,
      endMinute: data.endMinute.present ? data.endMinute.value : this.endMinute,
      isRest: data.isRest.present ? data.isRest.value : this.isRest,
      isNight: data.isNight.present ? data.isNight.value : this.isNight,
      color: data.color.present ? data.color.value : this.color,
      alarmEnabled: data.alarmEnabled.present
          ? data.alarmEnabled.value
          : this.alarmEnabled,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ShiftClassRow(')
          ..write('id: $id, ')
          ..write('scheduleId: $scheduleId, ')
          ..write('order: $order, ')
          ..write('name: $name, ')
          ..write('abbr: $abbr, ')
          ..write('startMinute: $startMinute, ')
          ..write('endMinute: $endMinute, ')
          ..write('isRest: $isRest, ')
          ..write('isNight: $isNight, ')
          ..write('color: $color, ')
          ..write('alarmEnabled: $alarmEnabled')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, scheduleId, order, name, abbr,
      startMinute, endMinute, isRest, isNight, color, alarmEnabled);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ShiftClassRow &&
          other.id == this.id &&
          other.scheduleId == this.scheduleId &&
          other.order == this.order &&
          other.name == this.name &&
          other.abbr == this.abbr &&
          other.startMinute == this.startMinute &&
          other.endMinute == this.endMinute &&
          other.isRest == this.isRest &&
          other.isNight == this.isNight &&
          other.color == this.color &&
          other.alarmEnabled == this.alarmEnabled);
}

class ShiftClassRowsCompanion extends UpdateCompanion<ShiftClassRow> {
  final Value<int> id;
  final Value<int> scheduleId;
  final Value<int> order;
  final Value<String> name;
  final Value<String?> abbr;
  final Value<int?> startMinute;
  final Value<int?> endMinute;
  final Value<bool> isRest;
  final Value<bool> isNight;
  final Value<int> color;
  final Value<bool> alarmEnabled;
  const ShiftClassRowsCompanion({
    this.id = const Value.absent(),
    this.scheduleId = const Value.absent(),
    this.order = const Value.absent(),
    this.name = const Value.absent(),
    this.abbr = const Value.absent(),
    this.startMinute = const Value.absent(),
    this.endMinute = const Value.absent(),
    this.isRest = const Value.absent(),
    this.isNight = const Value.absent(),
    this.color = const Value.absent(),
    this.alarmEnabled = const Value.absent(),
  });
  ShiftClassRowsCompanion.insert({
    this.id = const Value.absent(),
    required int scheduleId,
    required int order,
    required String name,
    this.abbr = const Value.absent(),
    this.startMinute = const Value.absent(),
    this.endMinute = const Value.absent(),
    this.isRest = const Value.absent(),
    this.isNight = const Value.absent(),
    this.color = const Value.absent(),
    this.alarmEnabled = const Value.absent(),
  })  : scheduleId = Value(scheduleId),
        order = Value(order),
        name = Value(name);
  static Insertable<ShiftClassRow> custom({
    Expression<int>? id,
    Expression<int>? scheduleId,
    Expression<int>? order,
    Expression<String>? name,
    Expression<String>? abbr,
    Expression<int>? startMinute,
    Expression<int>? endMinute,
    Expression<bool>? isRest,
    Expression<bool>? isNight,
    Expression<int>? color,
    Expression<bool>? alarmEnabled,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (scheduleId != null) 'schedule_id': scheduleId,
      if (order != null) 'order': order,
      if (name != null) 'name': name,
      if (abbr != null) 'abbr': abbr,
      if (startMinute != null) 'start_minute': startMinute,
      if (endMinute != null) 'end_minute': endMinute,
      if (isRest != null) 'is_rest': isRest,
      if (isNight != null) 'is_night': isNight,
      if (color != null) 'color': color,
      if (alarmEnabled != null) 'alarm_enabled': alarmEnabled,
    });
  }

  ShiftClassRowsCompanion copyWith(
      {Value<int>? id,
      Value<int>? scheduleId,
      Value<int>? order,
      Value<String>? name,
      Value<String?>? abbr,
      Value<int?>? startMinute,
      Value<int?>? endMinute,
      Value<bool>? isRest,
      Value<bool>? isNight,
      Value<int>? color,
      Value<bool>? alarmEnabled}) {
    return ShiftClassRowsCompanion(
      id: id ?? this.id,
      scheduleId: scheduleId ?? this.scheduleId,
      order: order ?? this.order,
      name: name ?? this.name,
      abbr: abbr ?? this.abbr,
      startMinute: startMinute ?? this.startMinute,
      endMinute: endMinute ?? this.endMinute,
      isRest: isRest ?? this.isRest,
      isNight: isNight ?? this.isNight,
      color: color ?? this.color,
      alarmEnabled: alarmEnabled ?? this.alarmEnabled,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (scheduleId.present) {
      map['schedule_id'] = Variable<int>(scheduleId.value);
    }
    if (order.present) {
      map['order'] = Variable<int>(order.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (abbr.present) {
      map['abbr'] = Variable<String>(abbr.value);
    }
    if (startMinute.present) {
      map['start_minute'] = Variable<int>(startMinute.value);
    }
    if (endMinute.present) {
      map['end_minute'] = Variable<int>(endMinute.value);
    }
    if (isRest.present) {
      map['is_rest'] = Variable<bool>(isRest.value);
    }
    if (isNight.present) {
      map['is_night'] = Variable<bool>(isNight.value);
    }
    if (color.present) {
      map['color'] = Variable<int>(color.value);
    }
    if (alarmEnabled.present) {
      map['alarm_enabled'] = Variable<bool>(alarmEnabled.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ShiftClassRowsCompanion(')
          ..write('id: $id, ')
          ..write('scheduleId: $scheduleId, ')
          ..write('order: $order, ')
          ..write('name: $name, ')
          ..write('abbr: $abbr, ')
          ..write('startMinute: $startMinute, ')
          ..write('endMinute: $endMinute, ')
          ..write('isRest: $isRest, ')
          ..write('isNight: $isNight, ')
          ..write('color: $color, ')
          ..write('alarmEnabled: $alarmEnabled')
          ..write(')'))
        .toString();
  }
}

class $ShiftCycleRowsTable extends ShiftCycleRows
    with TableInfo<$ShiftCycleRowsTable, ShiftCycleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ShiftCycleRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _scheduleIdMeta =
      const VerificationMeta('scheduleId');
  @override
  late final GeneratedColumn<int> scheduleId = GeneratedColumn<int>(
      'schedule_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _orderMeta = const VerificationMeta('order');
  @override
  late final GeneratedColumn<int> order = GeneratedColumn<int>(
      'order', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _classIdMeta =
      const VerificationMeta('classId');
  @override
  late final GeneratedColumn<int> classId = GeneratedColumn<int>(
      'class_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [id, scheduleId, order, classId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'shift_cycle_rows';
  @override
  VerificationContext validateIntegrity(Insertable<ShiftCycleRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('schedule_id')) {
      context.handle(
          _scheduleIdMeta,
          scheduleId.isAcceptableOrUnknown(
              data['schedule_id']!, _scheduleIdMeta));
    } else if (isInserting) {
      context.missing(_scheduleIdMeta);
    }
    if (data.containsKey('order')) {
      context.handle(
          _orderMeta, order.isAcceptableOrUnknown(data['order']!, _orderMeta));
    } else if (isInserting) {
      context.missing(_orderMeta);
    }
    if (data.containsKey('class_id')) {
      context.handle(_classIdMeta,
          classId.isAcceptableOrUnknown(data['class_id']!, _classIdMeta));
    } else if (isInserting) {
      context.missing(_classIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ShiftCycleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ShiftCycleRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      scheduleId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}schedule_id'])!,
      order: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}order'])!,
      classId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}class_id'])!,
    );
  }

  @override
  $ShiftCycleRowsTable createAlias(String alias) {
    return $ShiftCycleRowsTable(attachedDatabase, alias);
  }
}

class ShiftCycleRow extends DataClass implements Insertable<ShiftCycleRow> {
  final int id;
  final int scheduleId;
  final int order;
  final int classId;
  const ShiftCycleRow(
      {required this.id,
      required this.scheduleId,
      required this.order,
      required this.classId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['schedule_id'] = Variable<int>(scheduleId);
    map['order'] = Variable<int>(order);
    map['class_id'] = Variable<int>(classId);
    return map;
  }

  ShiftCycleRowsCompanion toCompanion(bool nullToAbsent) {
    return ShiftCycleRowsCompanion(
      id: Value(id),
      scheduleId: Value(scheduleId),
      order: Value(order),
      classId: Value(classId),
    );
  }

  factory ShiftCycleRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ShiftCycleRow(
      id: serializer.fromJson<int>(json['id']),
      scheduleId: serializer.fromJson<int>(json['scheduleId']),
      order: serializer.fromJson<int>(json['order']),
      classId: serializer.fromJson<int>(json['classId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'scheduleId': serializer.toJson<int>(scheduleId),
      'order': serializer.toJson<int>(order),
      'classId': serializer.toJson<int>(classId),
    };
  }

  ShiftCycleRow copyWith(
          {int? id, int? scheduleId, int? order, int? classId}) =>
      ShiftCycleRow(
        id: id ?? this.id,
        scheduleId: scheduleId ?? this.scheduleId,
        order: order ?? this.order,
        classId: classId ?? this.classId,
      );
  ShiftCycleRow copyWithCompanion(ShiftCycleRowsCompanion data) {
    return ShiftCycleRow(
      id: data.id.present ? data.id.value : this.id,
      scheduleId:
          data.scheduleId.present ? data.scheduleId.value : this.scheduleId,
      order: data.order.present ? data.order.value : this.order,
      classId: data.classId.present ? data.classId.value : this.classId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ShiftCycleRow(')
          ..write('id: $id, ')
          ..write('scheduleId: $scheduleId, ')
          ..write('order: $order, ')
          ..write('classId: $classId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, scheduleId, order, classId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ShiftCycleRow &&
          other.id == this.id &&
          other.scheduleId == this.scheduleId &&
          other.order == this.order &&
          other.classId == this.classId);
}

class ShiftCycleRowsCompanion extends UpdateCompanion<ShiftCycleRow> {
  final Value<int> id;
  final Value<int> scheduleId;
  final Value<int> order;
  final Value<int> classId;
  const ShiftCycleRowsCompanion({
    this.id = const Value.absent(),
    this.scheduleId = const Value.absent(),
    this.order = const Value.absent(),
    this.classId = const Value.absent(),
  });
  ShiftCycleRowsCompanion.insert({
    this.id = const Value.absent(),
    required int scheduleId,
    required int order,
    required int classId,
  })  : scheduleId = Value(scheduleId),
        order = Value(order),
        classId = Value(classId);
  static Insertable<ShiftCycleRow> custom({
    Expression<int>? id,
    Expression<int>? scheduleId,
    Expression<int>? order,
    Expression<int>? classId,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (scheduleId != null) 'schedule_id': scheduleId,
      if (order != null) 'order': order,
      if (classId != null) 'class_id': classId,
    });
  }

  ShiftCycleRowsCompanion copyWith(
      {Value<int>? id,
      Value<int>? scheduleId,
      Value<int>? order,
      Value<int>? classId}) {
    return ShiftCycleRowsCompanion(
      id: id ?? this.id,
      scheduleId: scheduleId ?? this.scheduleId,
      order: order ?? this.order,
      classId: classId ?? this.classId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (scheduleId.present) {
      map['schedule_id'] = Variable<int>(scheduleId.value);
    }
    if (order.present) {
      map['order'] = Variable<int>(order.value);
    }
    if (classId.present) {
      map['class_id'] = Variable<int>(classId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ShiftCycleRowsCompanion(')
          ..write('id: $id, ')
          ..write('scheduleId: $scheduleId, ')
          ..write('order: $order, ')
          ..write('classId: $classId')
          ..write(')'))
        .toString();
  }
}

class $ScheduleMonthSegmentRowsTable extends ScheduleMonthSegmentRows
    with TableInfo<$ScheduleMonthSegmentRowsTable, ScheduleMonthSegmentRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ScheduleMonthSegmentRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _scheduleIdMeta =
      const VerificationMeta('scheduleId');
  @override
  late final GeneratedColumn<int> scheduleId = GeneratedColumn<int>(
      'schedule_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _orderMeta = const VerificationMeta('order');
  @override
  late final GeneratedColumn<int> order = GeneratedColumn<int>(
      'order', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _startDayMeta =
      const VerificationMeta('startDay');
  @override
  late final GeneratedColumn<int> startDay = GeneratedColumn<int>(
      'start_day', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _classIdMeta =
      const VerificationMeta('classId');
  @override
  late final GeneratedColumn<int> classId = GeneratedColumn<int>(
      'class_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, scheduleId, order, startDay, classId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'schedule_month_segment_rows';
  @override
  VerificationContext validateIntegrity(
      Insertable<ScheduleMonthSegmentRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('schedule_id')) {
      context.handle(
          _scheduleIdMeta,
          scheduleId.isAcceptableOrUnknown(
              data['schedule_id']!, _scheduleIdMeta));
    } else if (isInserting) {
      context.missing(_scheduleIdMeta);
    }
    if (data.containsKey('order')) {
      context.handle(
          _orderMeta, order.isAcceptableOrUnknown(data['order']!, _orderMeta));
    } else if (isInserting) {
      context.missing(_orderMeta);
    }
    if (data.containsKey('start_day')) {
      context.handle(_startDayMeta,
          startDay.isAcceptableOrUnknown(data['start_day']!, _startDayMeta));
    } else if (isInserting) {
      context.missing(_startDayMeta);
    }
    if (data.containsKey('class_id')) {
      context.handle(_classIdMeta,
          classId.isAcceptableOrUnknown(data['class_id']!, _classIdMeta));
    } else if (isInserting) {
      context.missing(_classIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ScheduleMonthSegmentRow map(Map<String, dynamic> data,
      {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ScheduleMonthSegmentRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      scheduleId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}schedule_id'])!,
      order: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}order'])!,
      startDay: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}start_day'])!,
      classId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}class_id'])!,
    );
  }

  @override
  $ScheduleMonthSegmentRowsTable createAlias(String alias) {
    return $ScheduleMonthSegmentRowsTable(attachedDatabase, alias);
  }
}

class ScheduleMonthSegmentRow extends DataClass
    implements Insertable<ScheduleMonthSegmentRow> {
  final int id;
  final int scheduleId;
  final int order;

  /// 每月的第几天起（1..31）。第一段恒为 1。
  final int startDay;

  /// 指到 `shift_class_rows.id`。
  final int classId;
  const ScheduleMonthSegmentRow(
      {required this.id,
      required this.scheduleId,
      required this.order,
      required this.startDay,
      required this.classId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['schedule_id'] = Variable<int>(scheduleId);
    map['order'] = Variable<int>(order);
    map['start_day'] = Variable<int>(startDay);
    map['class_id'] = Variable<int>(classId);
    return map;
  }

  ScheduleMonthSegmentRowsCompanion toCompanion(bool nullToAbsent) {
    return ScheduleMonthSegmentRowsCompanion(
      id: Value(id),
      scheduleId: Value(scheduleId),
      order: Value(order),
      startDay: Value(startDay),
      classId: Value(classId),
    );
  }

  factory ScheduleMonthSegmentRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ScheduleMonthSegmentRow(
      id: serializer.fromJson<int>(json['id']),
      scheduleId: serializer.fromJson<int>(json['scheduleId']),
      order: serializer.fromJson<int>(json['order']),
      startDay: serializer.fromJson<int>(json['startDay']),
      classId: serializer.fromJson<int>(json['classId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'scheduleId': serializer.toJson<int>(scheduleId),
      'order': serializer.toJson<int>(order),
      'startDay': serializer.toJson<int>(startDay),
      'classId': serializer.toJson<int>(classId),
    };
  }

  ScheduleMonthSegmentRow copyWith(
          {int? id,
          int? scheduleId,
          int? order,
          int? startDay,
          int? classId}) =>
      ScheduleMonthSegmentRow(
        id: id ?? this.id,
        scheduleId: scheduleId ?? this.scheduleId,
        order: order ?? this.order,
        startDay: startDay ?? this.startDay,
        classId: classId ?? this.classId,
      );
  ScheduleMonthSegmentRow copyWithCompanion(
      ScheduleMonthSegmentRowsCompanion data) {
    return ScheduleMonthSegmentRow(
      id: data.id.present ? data.id.value : this.id,
      scheduleId:
          data.scheduleId.present ? data.scheduleId.value : this.scheduleId,
      order: data.order.present ? data.order.value : this.order,
      startDay: data.startDay.present ? data.startDay.value : this.startDay,
      classId: data.classId.present ? data.classId.value : this.classId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ScheduleMonthSegmentRow(')
          ..write('id: $id, ')
          ..write('scheduleId: $scheduleId, ')
          ..write('order: $order, ')
          ..write('startDay: $startDay, ')
          ..write('classId: $classId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, scheduleId, order, startDay, classId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScheduleMonthSegmentRow &&
          other.id == this.id &&
          other.scheduleId == this.scheduleId &&
          other.order == this.order &&
          other.startDay == this.startDay &&
          other.classId == this.classId);
}

class ScheduleMonthSegmentRowsCompanion
    extends UpdateCompanion<ScheduleMonthSegmentRow> {
  final Value<int> id;
  final Value<int> scheduleId;
  final Value<int> order;
  final Value<int> startDay;
  final Value<int> classId;
  const ScheduleMonthSegmentRowsCompanion({
    this.id = const Value.absent(),
    this.scheduleId = const Value.absent(),
    this.order = const Value.absent(),
    this.startDay = const Value.absent(),
    this.classId = const Value.absent(),
  });
  ScheduleMonthSegmentRowsCompanion.insert({
    this.id = const Value.absent(),
    required int scheduleId,
    required int order,
    required int startDay,
    required int classId,
  })  : scheduleId = Value(scheduleId),
        order = Value(order),
        startDay = Value(startDay),
        classId = Value(classId);
  static Insertable<ScheduleMonthSegmentRow> custom({
    Expression<int>? id,
    Expression<int>? scheduleId,
    Expression<int>? order,
    Expression<int>? startDay,
    Expression<int>? classId,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (scheduleId != null) 'schedule_id': scheduleId,
      if (order != null) 'order': order,
      if (startDay != null) 'start_day': startDay,
      if (classId != null) 'class_id': classId,
    });
  }

  ScheduleMonthSegmentRowsCompanion copyWith(
      {Value<int>? id,
      Value<int>? scheduleId,
      Value<int>? order,
      Value<int>? startDay,
      Value<int>? classId}) {
    return ScheduleMonthSegmentRowsCompanion(
      id: id ?? this.id,
      scheduleId: scheduleId ?? this.scheduleId,
      order: order ?? this.order,
      startDay: startDay ?? this.startDay,
      classId: classId ?? this.classId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (scheduleId.present) {
      map['schedule_id'] = Variable<int>(scheduleId.value);
    }
    if (order.present) {
      map['order'] = Variable<int>(order.value);
    }
    if (startDay.present) {
      map['start_day'] = Variable<int>(startDay.value);
    }
    if (classId.present) {
      map['class_id'] = Variable<int>(classId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ScheduleMonthSegmentRowsCompanion(')
          ..write('id: $id, ')
          ..write('scheduleId: $scheduleId, ')
          ..write('order: $order, ')
          ..write('startDay: $startDay, ')
          ..write('classId: $classId')
          ..write(')'))
        .toString();
  }
}

class $ShiftClassAlarmsTable extends ShiftClassAlarms
    with TableInfo<$ShiftClassAlarmsTable, ShiftClassAlarm> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ShiftClassAlarmsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _classIdMeta =
      const VerificationMeta('classId');
  @override
  late final GeneratedColumn<int> classId = GeneratedColumn<int>(
      'class_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _orderMeta = const VerificationMeta('order');
  @override
  late final GeneratedColumn<int> order = GeneratedColumn<int>(
      'order', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _minuteMeta = const VerificationMeta('minute');
  @override
  late final GeneratedColumn<int> minute = GeneratedColumn<int>(
      'minute', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
      'label', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _anchorMeta = const VerificationMeta('anchor');
  @override
  late final GeneratedColumn<int> anchor = GeneratedColumn<int>(
      'anchor', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  @override
  List<GeneratedColumn> get $columns => [classId, order, minute, label, anchor];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'shift_class_alarms';
  @override
  VerificationContext validateIntegrity(Insertable<ShiftClassAlarm> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('class_id')) {
      context.handle(_classIdMeta,
          classId.isAcceptableOrUnknown(data['class_id']!, _classIdMeta));
    } else if (isInserting) {
      context.missing(_classIdMeta);
    }
    if (data.containsKey('order')) {
      context.handle(
          _orderMeta, order.isAcceptableOrUnknown(data['order']!, _orderMeta));
    } else if (isInserting) {
      context.missing(_orderMeta);
    }
    if (data.containsKey('minute')) {
      context.handle(_minuteMeta,
          minute.isAcceptableOrUnknown(data['minute']!, _minuteMeta));
    } else if (isInserting) {
      context.missing(_minuteMeta);
    }
    if (data.containsKey('label')) {
      context.handle(
          _labelMeta, label.isAcceptableOrUnknown(data['label']!, _labelMeta));
    }
    if (data.containsKey('anchor')) {
      context.handle(_anchorMeta,
          anchor.isAcceptableOrUnknown(data['anchor']!, _anchorMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {classId, order};
  @override
  ShiftClassAlarm map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ShiftClassAlarm(
      classId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}class_id'])!,
      order: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}order'])!,
      minute: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}minute'])!,
      label: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}label']),
      anchor: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}anchor'])!,
    );
  }

  @override
  $ShiftClassAlarmsTable createAlias(String alias) {
    return $ShiftClassAlarmsTable(attachedDatabase, alias);
  }
}

class ShiftClassAlarm extends DataClass implements Insertable<ShiftClassAlarm> {
  final int classId;
  final int order;
  final int minute;
  final String? label;

  /// 触发锚点：0 = 固定钟点（[minute] 是钟面值），1 = 上班那一刻，2 = 下班那一刻。
  ///
  /// 老数据 / 老模板一律 0，与升级前逐条相同。用整数存而不是新表：每条闹钟
  /// 本来就只活在这一行上，锚点只是它自己的属性。
  final int anchor;
  const ShiftClassAlarm(
      {required this.classId,
      required this.order,
      required this.minute,
      this.label,
      required this.anchor});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['class_id'] = Variable<int>(classId);
    map['order'] = Variable<int>(order);
    map['minute'] = Variable<int>(minute);
    if (!nullToAbsent || label != null) {
      map['label'] = Variable<String>(label);
    }
    map['anchor'] = Variable<int>(anchor);
    return map;
  }

  ShiftClassAlarmsCompanion toCompanion(bool nullToAbsent) {
    return ShiftClassAlarmsCompanion(
      classId: Value(classId),
      order: Value(order),
      minute: Value(minute),
      label:
          label == null && nullToAbsent ? const Value.absent() : Value(label),
      anchor: Value(anchor),
    );
  }

  factory ShiftClassAlarm.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ShiftClassAlarm(
      classId: serializer.fromJson<int>(json['classId']),
      order: serializer.fromJson<int>(json['order']),
      minute: serializer.fromJson<int>(json['minute']),
      label: serializer.fromJson<String?>(json['label']),
      anchor: serializer.fromJson<int>(json['anchor']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'classId': serializer.toJson<int>(classId),
      'order': serializer.toJson<int>(order),
      'minute': serializer.toJson<int>(minute),
      'label': serializer.toJson<String?>(label),
      'anchor': serializer.toJson<int>(anchor),
    };
  }

  ShiftClassAlarm copyWith(
          {int? classId,
          int? order,
          int? minute,
          Value<String?> label = const Value.absent(),
          int? anchor}) =>
      ShiftClassAlarm(
        classId: classId ?? this.classId,
        order: order ?? this.order,
        minute: minute ?? this.minute,
        label: label.present ? label.value : this.label,
        anchor: anchor ?? this.anchor,
      );
  ShiftClassAlarm copyWithCompanion(ShiftClassAlarmsCompanion data) {
    return ShiftClassAlarm(
      classId: data.classId.present ? data.classId.value : this.classId,
      order: data.order.present ? data.order.value : this.order,
      minute: data.minute.present ? data.minute.value : this.minute,
      label: data.label.present ? data.label.value : this.label,
      anchor: data.anchor.present ? data.anchor.value : this.anchor,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ShiftClassAlarm(')
          ..write('classId: $classId, ')
          ..write('order: $order, ')
          ..write('minute: $minute, ')
          ..write('label: $label, ')
          ..write('anchor: $anchor')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(classId, order, minute, label, anchor);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ShiftClassAlarm &&
          other.classId == this.classId &&
          other.order == this.order &&
          other.minute == this.minute &&
          other.label == this.label &&
          other.anchor == this.anchor);
}

class ShiftClassAlarmsCompanion extends UpdateCompanion<ShiftClassAlarm> {
  final Value<int> classId;
  final Value<int> order;
  final Value<int> minute;
  final Value<String?> label;
  final Value<int> anchor;
  final Value<int> rowid;
  const ShiftClassAlarmsCompanion({
    this.classId = const Value.absent(),
    this.order = const Value.absent(),
    this.minute = const Value.absent(),
    this.label = const Value.absent(),
    this.anchor = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ShiftClassAlarmsCompanion.insert({
    required int classId,
    required int order,
    required int minute,
    this.label = const Value.absent(),
    this.anchor = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : classId = Value(classId),
        order = Value(order),
        minute = Value(minute);
  static Insertable<ShiftClassAlarm> custom({
    Expression<int>? classId,
    Expression<int>? order,
    Expression<int>? minute,
    Expression<String>? label,
    Expression<int>? anchor,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (classId != null) 'class_id': classId,
      if (order != null) 'order': order,
      if (minute != null) 'minute': minute,
      if (label != null) 'label': label,
      if (anchor != null) 'anchor': anchor,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ShiftClassAlarmsCompanion copyWith(
      {Value<int>? classId,
      Value<int>? order,
      Value<int>? minute,
      Value<String?>? label,
      Value<int>? anchor,
      Value<int>? rowid}) {
    return ShiftClassAlarmsCompanion(
      classId: classId ?? this.classId,
      order: order ?? this.order,
      minute: minute ?? this.minute,
      label: label ?? this.label,
      anchor: anchor ?? this.anchor,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (classId.present) {
      map['class_id'] = Variable<int>(classId.value);
    }
    if (order.present) {
      map['order'] = Variable<int>(order.value);
    }
    if (minute.present) {
      map['minute'] = Variable<int>(minute.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (anchor.present) {
      map['anchor'] = Variable<int>(anchor.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ShiftClassAlarmsCompanion(')
          ..write('classId: $classId, ')
          ..write('order: $order, ')
          ..write('minute: $minute, ')
          ..write('label: $label, ')
          ..write('anchor: $anchor, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ScheduleEventsTable extends ScheduleEvents
    with TableInfo<$ScheduleEventsTable, ScheduleEvent> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ScheduleEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<DateTime> date = GeneratedColumn<DateTime>(
      'date', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _timeMinuteMeta =
      const VerificationMeta('timeMinute');
  @override
  late final GeneratedColumn<int> timeMinute = GeneratedColumn<int>(
      'time_minute', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _advanceRemindMinutesMeta =
      const VerificationMeta('advanceRemindMinutes');
  @override
  late final GeneratedColumn<int> advanceRemindMinutes = GeneratedColumn<int>(
      'advance_remind_minutes', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _isCompletedMeta =
      const VerificationMeta('isCompleted');
  @override
  late final GeneratedColumn<bool> isCompleted = GeneratedColumn<bool>(
      'is_completed', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("is_completed" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _alarmEnabledMeta =
      const VerificationMeta('alarmEnabled');
  @override
  late final GeneratedColumn<bool> alarmEnabled = GeneratedColumn<bool>(
      'alarm_enabled', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("alarm_enabled" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _seriesIdMeta =
      const VerificationMeta('seriesId');
  @override
  late final GeneratedColumn<int> seriesId = GeneratedColumn<int>(
      'series_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        title,
        date,
        timeMinute,
        advanceRemindMinutes,
        isCompleted,
        alarmEnabled,
        seriesId,
        createdAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'schedule_events';
  @override
  VerificationContext validateIntegrity(Insertable<ScheduleEvent> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
          _dateMeta, date.isAcceptableOrUnknown(data['date']!, _dateMeta));
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('time_minute')) {
      context.handle(
          _timeMinuteMeta,
          timeMinute.isAcceptableOrUnknown(
              data['time_minute']!, _timeMinuteMeta));
    }
    if (data.containsKey('advance_remind_minutes')) {
      context.handle(
          _advanceRemindMinutesMeta,
          advanceRemindMinutes.isAcceptableOrUnknown(
              data['advance_remind_minutes']!, _advanceRemindMinutesMeta));
    }
    if (data.containsKey('is_completed')) {
      context.handle(
          _isCompletedMeta,
          isCompleted.isAcceptableOrUnknown(
              data['is_completed']!, _isCompletedMeta));
    }
    if (data.containsKey('alarm_enabled')) {
      context.handle(
          _alarmEnabledMeta,
          alarmEnabled.isAcceptableOrUnknown(
              data['alarm_enabled']!, _alarmEnabledMeta));
    }
    if (data.containsKey('series_id')) {
      context.handle(_seriesIdMeta,
          seriesId.isAcceptableOrUnknown(data['series_id']!, _seriesIdMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ScheduleEvent map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ScheduleEvent(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      date: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}date'])!,
      timeMinute: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}time_minute']),
      advanceRemindMinutes: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}advance_remind_minutes']),
      isCompleted: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_completed'])!,
      alarmEnabled: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}alarm_enabled'])!,
      seriesId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}series_id']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $ScheduleEventsTable createAlias(String alias) {
    return $ScheduleEventsTable(attachedDatabase, alias);
  }
}

class ScheduleEvent extends DataClass implements Insertable<ScheduleEvent> {
  final int id;
  final String title;
  final DateTime date;
  final int? timeMinute;
  final int? advanceRemindMinutes;
  final bool isCompleted;

  /// 到点是否走**闹钟**那条链路（全屏 + 循环铃声），而不是只弹一条通知。
  ///
  /// 与 [advanceRemindMinutes] 耦合：闹钟要有可响的时点，所以「不设提醒」的待办
  /// 不可能开着闹钟（界面上这两者联动，见 `schedule_screen.dart`）。
  final bool alarmEnabled;

  /// 重复待办：这条行是哪个系列的**某一次**（null = 一次性待办）。
  ///
  /// 不反过来在系列上存「当前行 id」—— 那是个要在新建 / 顺延 / 删除 / 跳过四条
  /// 路径上保持同步的指针，漏一条就指向一条不存在的行。而「当前那一条 = 这个系列
  /// 里未完成的那一条」是从数据本身推出来的，天然自愈。
  final int? seriesId;
  final DateTime createdAt;
  const ScheduleEvent(
      {required this.id,
      required this.title,
      required this.date,
      this.timeMinute,
      this.advanceRemindMinutes,
      required this.isCompleted,
      required this.alarmEnabled,
      this.seriesId,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['title'] = Variable<String>(title);
    map['date'] = Variable<DateTime>(date);
    if (!nullToAbsent || timeMinute != null) {
      map['time_minute'] = Variable<int>(timeMinute);
    }
    if (!nullToAbsent || advanceRemindMinutes != null) {
      map['advance_remind_minutes'] = Variable<int>(advanceRemindMinutes);
    }
    map['is_completed'] = Variable<bool>(isCompleted);
    map['alarm_enabled'] = Variable<bool>(alarmEnabled);
    if (!nullToAbsent || seriesId != null) {
      map['series_id'] = Variable<int>(seriesId);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  ScheduleEventsCompanion toCompanion(bool nullToAbsent) {
    return ScheduleEventsCompanion(
      id: Value(id),
      title: Value(title),
      date: Value(date),
      timeMinute: timeMinute == null && nullToAbsent
          ? const Value.absent()
          : Value(timeMinute),
      advanceRemindMinutes: advanceRemindMinutes == null && nullToAbsent
          ? const Value.absent()
          : Value(advanceRemindMinutes),
      isCompleted: Value(isCompleted),
      alarmEnabled: Value(alarmEnabled),
      seriesId: seriesId == null && nullToAbsent
          ? const Value.absent()
          : Value(seriesId),
      createdAt: Value(createdAt),
    );
  }

  factory ScheduleEvent.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ScheduleEvent(
      id: serializer.fromJson<int>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      date: serializer.fromJson<DateTime>(json['date']),
      timeMinute: serializer.fromJson<int?>(json['timeMinute']),
      advanceRemindMinutes:
          serializer.fromJson<int?>(json['advanceRemindMinutes']),
      isCompleted: serializer.fromJson<bool>(json['isCompleted']),
      alarmEnabled: serializer.fromJson<bool>(json['alarmEnabled']),
      seriesId: serializer.fromJson<int?>(json['seriesId']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'title': serializer.toJson<String>(title),
      'date': serializer.toJson<DateTime>(date),
      'timeMinute': serializer.toJson<int?>(timeMinute),
      'advanceRemindMinutes': serializer.toJson<int?>(advanceRemindMinutes),
      'isCompleted': serializer.toJson<bool>(isCompleted),
      'alarmEnabled': serializer.toJson<bool>(alarmEnabled),
      'seriesId': serializer.toJson<int?>(seriesId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  ScheduleEvent copyWith(
          {int? id,
          String? title,
          DateTime? date,
          Value<int?> timeMinute = const Value.absent(),
          Value<int?> advanceRemindMinutes = const Value.absent(),
          bool? isCompleted,
          bool? alarmEnabled,
          Value<int?> seriesId = const Value.absent(),
          DateTime? createdAt}) =>
      ScheduleEvent(
        id: id ?? this.id,
        title: title ?? this.title,
        date: date ?? this.date,
        timeMinute: timeMinute.present ? timeMinute.value : this.timeMinute,
        advanceRemindMinutes: advanceRemindMinutes.present
            ? advanceRemindMinutes.value
            : this.advanceRemindMinutes,
        isCompleted: isCompleted ?? this.isCompleted,
        alarmEnabled: alarmEnabled ?? this.alarmEnabled,
        seriesId: seriesId.present ? seriesId.value : this.seriesId,
        createdAt: createdAt ?? this.createdAt,
      );
  ScheduleEvent copyWithCompanion(ScheduleEventsCompanion data) {
    return ScheduleEvent(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      date: data.date.present ? data.date.value : this.date,
      timeMinute:
          data.timeMinute.present ? data.timeMinute.value : this.timeMinute,
      advanceRemindMinutes: data.advanceRemindMinutes.present
          ? data.advanceRemindMinutes.value
          : this.advanceRemindMinutes,
      isCompleted:
          data.isCompleted.present ? data.isCompleted.value : this.isCompleted,
      alarmEnabled: data.alarmEnabled.present
          ? data.alarmEnabled.value
          : this.alarmEnabled,
      seriesId: data.seriesId.present ? data.seriesId.value : this.seriesId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ScheduleEvent(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('date: $date, ')
          ..write('timeMinute: $timeMinute, ')
          ..write('advanceRemindMinutes: $advanceRemindMinutes, ')
          ..write('isCompleted: $isCompleted, ')
          ..write('alarmEnabled: $alarmEnabled, ')
          ..write('seriesId: $seriesId, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, title, date, timeMinute,
      advanceRemindMinutes, isCompleted, alarmEnabled, seriesId, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScheduleEvent &&
          other.id == this.id &&
          other.title == this.title &&
          other.date == this.date &&
          other.timeMinute == this.timeMinute &&
          other.advanceRemindMinutes == this.advanceRemindMinutes &&
          other.isCompleted == this.isCompleted &&
          other.alarmEnabled == this.alarmEnabled &&
          other.seriesId == this.seriesId &&
          other.createdAt == this.createdAt);
}

class ScheduleEventsCompanion extends UpdateCompanion<ScheduleEvent> {
  final Value<int> id;
  final Value<String> title;
  final Value<DateTime> date;
  final Value<int?> timeMinute;
  final Value<int?> advanceRemindMinutes;
  final Value<bool> isCompleted;
  final Value<bool> alarmEnabled;
  final Value<int?> seriesId;
  final Value<DateTime> createdAt;
  const ScheduleEventsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.date = const Value.absent(),
    this.timeMinute = const Value.absent(),
    this.advanceRemindMinutes = const Value.absent(),
    this.isCompleted = const Value.absent(),
    this.alarmEnabled = const Value.absent(),
    this.seriesId = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  ScheduleEventsCompanion.insert({
    this.id = const Value.absent(),
    required String title,
    required DateTime date,
    this.timeMinute = const Value.absent(),
    this.advanceRemindMinutes = const Value.absent(),
    this.isCompleted = const Value.absent(),
    this.alarmEnabled = const Value.absent(),
    this.seriesId = const Value.absent(),
    required DateTime createdAt,
  })  : title = Value(title),
        date = Value(date),
        createdAt = Value(createdAt);
  static Insertable<ScheduleEvent> custom({
    Expression<int>? id,
    Expression<String>? title,
    Expression<DateTime>? date,
    Expression<int>? timeMinute,
    Expression<int>? advanceRemindMinutes,
    Expression<bool>? isCompleted,
    Expression<bool>? alarmEnabled,
    Expression<int>? seriesId,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (date != null) 'date': date,
      if (timeMinute != null) 'time_minute': timeMinute,
      if (advanceRemindMinutes != null)
        'advance_remind_minutes': advanceRemindMinutes,
      if (isCompleted != null) 'is_completed': isCompleted,
      if (alarmEnabled != null) 'alarm_enabled': alarmEnabled,
      if (seriesId != null) 'series_id': seriesId,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  ScheduleEventsCompanion copyWith(
      {Value<int>? id,
      Value<String>? title,
      Value<DateTime>? date,
      Value<int?>? timeMinute,
      Value<int?>? advanceRemindMinutes,
      Value<bool>? isCompleted,
      Value<bool>? alarmEnabled,
      Value<int?>? seriesId,
      Value<DateTime>? createdAt}) {
    return ScheduleEventsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      date: date ?? this.date,
      timeMinute: timeMinute ?? this.timeMinute,
      advanceRemindMinutes: advanceRemindMinutes ?? this.advanceRemindMinutes,
      isCompleted: isCompleted ?? this.isCompleted,
      alarmEnabled: alarmEnabled ?? this.alarmEnabled,
      seriesId: seriesId ?? this.seriesId,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (date.present) {
      map['date'] = Variable<DateTime>(date.value);
    }
    if (timeMinute.present) {
      map['time_minute'] = Variable<int>(timeMinute.value);
    }
    if (advanceRemindMinutes.present) {
      map['advance_remind_minutes'] = Variable<int>(advanceRemindMinutes.value);
    }
    if (isCompleted.present) {
      map['is_completed'] = Variable<bool>(isCompleted.value);
    }
    if (alarmEnabled.present) {
      map['alarm_enabled'] = Variable<bool>(alarmEnabled.value);
    }
    if (seriesId.present) {
      map['series_id'] = Variable<int>(seriesId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ScheduleEventsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('date: $date, ')
          ..write('timeMinute: $timeMinute, ')
          ..write('advanceRemindMinutes: $advanceRemindMinutes, ')
          ..write('isCompleted: $isCompleted, ')
          ..write('alarmEnabled: $alarmEnabled, ')
          ..write('seriesId: $seriesId, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $CustomAlarmsTable extends CustomAlarms
    with TableInfo<$CustomAlarmsTable, CustomAlarm> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CustomAlarmsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _hourMeta = const VerificationMeta('hour');
  @override
  late final GeneratedColumn<int> hour = GeneratedColumn<int>(
      'hour', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _minuteMeta = const VerificationMeta('minute');
  @override
  late final GeneratedColumn<int> minute = GeneratedColumn<int>(
      'minute', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _repeatTypeMeta =
      const VerificationMeta('repeatType');
  @override
  late final GeneratedColumn<int> repeatType = GeneratedColumn<int>(
      'repeat_type', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(1));
  static const VerificationMeta _onceDateMeta =
      const VerificationMeta('onceDate');
  @override
  late final GeneratedColumn<DateTime> onceDate = GeneratedColumn<DateTime>(
      'once_date', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _weekdaysMeta =
      const VerificationMeta('weekdays');
  @override
  late final GeneratedColumn<int> weekdays = GeneratedColumn<int>(
      'weekdays', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _shiftNamesMeta =
      const VerificationMeta('shiftNames');
  @override
  late final GeneratedColumn<String> shiftNames = GeneratedColumn<String>(
      'shift_names', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _enabledMeta =
      const VerificationMeta('enabled');
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
      'enabled', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("enabled" IN (0, 1))'),
      defaultValue: const Constant(true));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        hour,
        minute,
        repeatType,
        onceDate,
        weekdays,
        title,
        shiftNames,
        enabled
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'custom_alarms';
  @override
  VerificationContext validateIntegrity(Insertable<CustomAlarm> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('hour')) {
      context.handle(
          _hourMeta, hour.isAcceptableOrUnknown(data['hour']!, _hourMeta));
    } else if (isInserting) {
      context.missing(_hourMeta);
    }
    if (data.containsKey('minute')) {
      context.handle(_minuteMeta,
          minute.isAcceptableOrUnknown(data['minute']!, _minuteMeta));
    } else if (isInserting) {
      context.missing(_minuteMeta);
    }
    if (data.containsKey('repeat_type')) {
      context.handle(
          _repeatTypeMeta,
          repeatType.isAcceptableOrUnknown(
              data['repeat_type']!, _repeatTypeMeta));
    }
    if (data.containsKey('once_date')) {
      context.handle(_onceDateMeta,
          onceDate.isAcceptableOrUnknown(data['once_date']!, _onceDateMeta));
    }
    if (data.containsKey('weekdays')) {
      context.handle(_weekdaysMeta,
          weekdays.isAcceptableOrUnknown(data['weekdays']!, _weekdaysMeta));
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    }
    if (data.containsKey('shift_names')) {
      context.handle(
          _shiftNamesMeta,
          shiftNames.isAcceptableOrUnknown(
              data['shift_names']!, _shiftNamesMeta));
    }
    if (data.containsKey('enabled')) {
      context.handle(_enabledMeta,
          enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CustomAlarm map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CustomAlarm(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      hour: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}hour'])!,
      minute: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}minute'])!,
      repeatType: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}repeat_type'])!,
      onceDate: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}once_date']),
      weekdays: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}weekdays'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      shiftNames: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}shift_names']),
      enabled: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}enabled'])!,
    );
  }

  @override
  $CustomAlarmsTable createAlias(String alias) {
    return $CustomAlarmsTable(attachedDatabase, alias);
  }
}

class CustomAlarm extends DataClass implements Insertable<CustomAlarm> {
  final int id;
  final int hour;
  final int minute;

  /// 0=一次性，1=每天，2=每周，3=按班次（看 [shiftNames]）。
  ///
  /// 这里那个默认值 1 是**建表时的**，与界面无关：界面新建时一律显式传值
  /// （v0.9.6 起新建默认 0=一次性，见 `alarm_screen.dart` 的 `_showAlarmDialog`），
  /// 只有绕开 `addCustomAlarm` 直接插行才会用到它。改它要动 schema 版本与迁移，
  /// 没必要 —— 别把这两个默认值当成一处。
  final int repeatType;

  /// 一次性闹钟的日期（repeatType=0 时用）。
  final DateTime? onceDate;

  /// 每周重复的星期几位掩码（1<<(weekday-1)），repeatType=2 时用。
  final int weekdays;

  /// 可选标题（如「起床」「大休出门」）。空串 = 没设，界面回落「自定义闹钟」。
  ///
  /// 与 `RecurringSeriesRows.title` 同为非空文本、默认空串：老库加列时由默认值
  /// 兜底，读的地方不用处理 null。
  final String title;

  /// 按班次重复（repeatType=3）选中的班次**名字**列表（JSON 数组，与
  /// `RecurringSeriesRows.shiftNames` 同一格式）。
  ///
  /// **按名字匹配不是偷懒**：班次 id 每套方案各自的、换表就全变；用户说的
  /// 「每次上夜班」在换了一套排班表之后仍应指同一件事，只要新表里有同名班次。
  final String? shiftNames;
  final bool enabled;
  const CustomAlarm(
      {required this.id,
      required this.hour,
      required this.minute,
      required this.repeatType,
      this.onceDate,
      required this.weekdays,
      required this.title,
      this.shiftNames,
      required this.enabled});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['hour'] = Variable<int>(hour);
    map['minute'] = Variable<int>(minute);
    map['repeat_type'] = Variable<int>(repeatType);
    if (!nullToAbsent || onceDate != null) {
      map['once_date'] = Variable<DateTime>(onceDate);
    }
    map['weekdays'] = Variable<int>(weekdays);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || shiftNames != null) {
      map['shift_names'] = Variable<String>(shiftNames);
    }
    map['enabled'] = Variable<bool>(enabled);
    return map;
  }

  CustomAlarmsCompanion toCompanion(bool nullToAbsent) {
    return CustomAlarmsCompanion(
      id: Value(id),
      hour: Value(hour),
      minute: Value(minute),
      repeatType: Value(repeatType),
      onceDate: onceDate == null && nullToAbsent
          ? const Value.absent()
          : Value(onceDate),
      weekdays: Value(weekdays),
      title: Value(title),
      shiftNames: shiftNames == null && nullToAbsent
          ? const Value.absent()
          : Value(shiftNames),
      enabled: Value(enabled),
    );
  }

  factory CustomAlarm.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CustomAlarm(
      id: serializer.fromJson<int>(json['id']),
      hour: serializer.fromJson<int>(json['hour']),
      minute: serializer.fromJson<int>(json['minute']),
      repeatType: serializer.fromJson<int>(json['repeatType']),
      onceDate: serializer.fromJson<DateTime?>(json['onceDate']),
      weekdays: serializer.fromJson<int>(json['weekdays']),
      title: serializer.fromJson<String>(json['title']),
      shiftNames: serializer.fromJson<String?>(json['shiftNames']),
      enabled: serializer.fromJson<bool>(json['enabled']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'hour': serializer.toJson<int>(hour),
      'minute': serializer.toJson<int>(minute),
      'repeatType': serializer.toJson<int>(repeatType),
      'onceDate': serializer.toJson<DateTime?>(onceDate),
      'weekdays': serializer.toJson<int>(weekdays),
      'title': serializer.toJson<String>(title),
      'shiftNames': serializer.toJson<String?>(shiftNames),
      'enabled': serializer.toJson<bool>(enabled),
    };
  }

  CustomAlarm copyWith(
          {int? id,
          int? hour,
          int? minute,
          int? repeatType,
          Value<DateTime?> onceDate = const Value.absent(),
          int? weekdays,
          String? title,
          Value<String?> shiftNames = const Value.absent(),
          bool? enabled}) =>
      CustomAlarm(
        id: id ?? this.id,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
        repeatType: repeatType ?? this.repeatType,
        onceDate: onceDate.present ? onceDate.value : this.onceDate,
        weekdays: weekdays ?? this.weekdays,
        title: title ?? this.title,
        shiftNames: shiftNames.present ? shiftNames.value : this.shiftNames,
        enabled: enabled ?? this.enabled,
      );
  CustomAlarm copyWithCompanion(CustomAlarmsCompanion data) {
    return CustomAlarm(
      id: data.id.present ? data.id.value : this.id,
      hour: data.hour.present ? data.hour.value : this.hour,
      minute: data.minute.present ? data.minute.value : this.minute,
      repeatType:
          data.repeatType.present ? data.repeatType.value : this.repeatType,
      onceDate: data.onceDate.present ? data.onceDate.value : this.onceDate,
      weekdays: data.weekdays.present ? data.weekdays.value : this.weekdays,
      title: data.title.present ? data.title.value : this.title,
      shiftNames:
          data.shiftNames.present ? data.shiftNames.value : this.shiftNames,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CustomAlarm(')
          ..write('id: $id, ')
          ..write('hour: $hour, ')
          ..write('minute: $minute, ')
          ..write('repeatType: $repeatType, ')
          ..write('onceDate: $onceDate, ')
          ..write('weekdays: $weekdays, ')
          ..write('title: $title, ')
          ..write('shiftNames: $shiftNames, ')
          ..write('enabled: $enabled')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, hour, minute, repeatType, onceDate,
      weekdays, title, shiftNames, enabled);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CustomAlarm &&
          other.id == this.id &&
          other.hour == this.hour &&
          other.minute == this.minute &&
          other.repeatType == this.repeatType &&
          other.onceDate == this.onceDate &&
          other.weekdays == this.weekdays &&
          other.title == this.title &&
          other.shiftNames == this.shiftNames &&
          other.enabled == this.enabled);
}

class CustomAlarmsCompanion extends UpdateCompanion<CustomAlarm> {
  final Value<int> id;
  final Value<int> hour;
  final Value<int> minute;
  final Value<int> repeatType;
  final Value<DateTime?> onceDate;
  final Value<int> weekdays;
  final Value<String> title;
  final Value<String?> shiftNames;
  final Value<bool> enabled;
  const CustomAlarmsCompanion({
    this.id = const Value.absent(),
    this.hour = const Value.absent(),
    this.minute = const Value.absent(),
    this.repeatType = const Value.absent(),
    this.onceDate = const Value.absent(),
    this.weekdays = const Value.absent(),
    this.title = const Value.absent(),
    this.shiftNames = const Value.absent(),
    this.enabled = const Value.absent(),
  });
  CustomAlarmsCompanion.insert({
    this.id = const Value.absent(),
    required int hour,
    required int minute,
    this.repeatType = const Value.absent(),
    this.onceDate = const Value.absent(),
    this.weekdays = const Value.absent(),
    this.title = const Value.absent(),
    this.shiftNames = const Value.absent(),
    this.enabled = const Value.absent(),
  })  : hour = Value(hour),
        minute = Value(minute);
  static Insertable<CustomAlarm> custom({
    Expression<int>? id,
    Expression<int>? hour,
    Expression<int>? minute,
    Expression<int>? repeatType,
    Expression<DateTime>? onceDate,
    Expression<int>? weekdays,
    Expression<String>? title,
    Expression<String>? shiftNames,
    Expression<bool>? enabled,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (hour != null) 'hour': hour,
      if (minute != null) 'minute': minute,
      if (repeatType != null) 'repeat_type': repeatType,
      if (onceDate != null) 'once_date': onceDate,
      if (weekdays != null) 'weekdays': weekdays,
      if (title != null) 'title': title,
      if (shiftNames != null) 'shift_names': shiftNames,
      if (enabled != null) 'enabled': enabled,
    });
  }

  CustomAlarmsCompanion copyWith(
      {Value<int>? id,
      Value<int>? hour,
      Value<int>? minute,
      Value<int>? repeatType,
      Value<DateTime?>? onceDate,
      Value<int>? weekdays,
      Value<String>? title,
      Value<String?>? shiftNames,
      Value<bool>? enabled}) {
    return CustomAlarmsCompanion(
      id: id ?? this.id,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      repeatType: repeatType ?? this.repeatType,
      onceDate: onceDate ?? this.onceDate,
      weekdays: weekdays ?? this.weekdays,
      title: title ?? this.title,
      shiftNames: shiftNames ?? this.shiftNames,
      enabled: enabled ?? this.enabled,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (hour.present) {
      map['hour'] = Variable<int>(hour.value);
    }
    if (minute.present) {
      map['minute'] = Variable<int>(minute.value);
    }
    if (repeatType.present) {
      map['repeat_type'] = Variable<int>(repeatType.value);
    }
    if (onceDate.present) {
      map['once_date'] = Variable<DateTime>(onceDate.value);
    }
    if (weekdays.present) {
      map['weekdays'] = Variable<int>(weekdays.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (shiftNames.present) {
      map['shift_names'] = Variable<String>(shiftNames.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CustomAlarmsCompanion(')
          ..write('id: $id, ')
          ..write('hour: $hour, ')
          ..write('minute: $minute, ')
          ..write('repeatType: $repeatType, ')
          ..write('onceDate: $onceDate, ')
          ..write('weekdays: $weekdays, ')
          ..write('title: $title, ')
          ..write('shiftNames: $shiftNames, ')
          ..write('enabled: $enabled')
          ..write(')'))
        .toString();
  }
}

class $ShiftAlarmOverridesTable extends ShiftAlarmOverrides
    with TableInfo<$ShiftAlarmOverridesTable, ShiftAlarmOverride> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ShiftAlarmOverridesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<int> day = GeneratedColumn<int>(
      'day', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _enabledMeta =
      const VerificationMeta('enabled');
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
      'enabled', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("enabled" IN (0, 1))'),
      defaultValue: const Constant(true));
  @override
  List<GeneratedColumn> get $columns => [day, enabled];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'shift_alarm_overrides';
  @override
  VerificationContext validateIntegrity(Insertable<ShiftAlarmOverride> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('day')) {
      context.handle(
          _dayMeta, day.isAcceptableOrUnknown(data['day']!, _dayMeta));
    }
    if (data.containsKey('enabled')) {
      context.handle(_enabledMeta,
          enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {day};
  @override
  ShiftAlarmOverride map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ShiftAlarmOverride(
      day: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}day'])!,
      enabled: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}enabled'])!,
    );
  }

  @override
  $ShiftAlarmOverridesTable createAlias(String alias) {
    return $ShiftAlarmOverridesTable(attachedDatabase, alias);
  }
}

class ShiftAlarmOverride extends DataClass
    implements Insertable<ShiftAlarmOverride> {
  final int day;
  final bool enabled;
  const ShiftAlarmOverride({required this.day, required this.enabled});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['day'] = Variable<int>(day);
    map['enabled'] = Variable<bool>(enabled);
    return map;
  }

  ShiftAlarmOverridesCompanion toCompanion(bool nullToAbsent) {
    return ShiftAlarmOverridesCompanion(
      day: Value(day),
      enabled: Value(enabled),
    );
  }

  factory ShiftAlarmOverride.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ShiftAlarmOverride(
      day: serializer.fromJson<int>(json['day']),
      enabled: serializer.fromJson<bool>(json['enabled']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'day': serializer.toJson<int>(day),
      'enabled': serializer.toJson<bool>(enabled),
    };
  }

  ShiftAlarmOverride copyWith({int? day, bool? enabled}) => ShiftAlarmOverride(
        day: day ?? this.day,
        enabled: enabled ?? this.enabled,
      );
  ShiftAlarmOverride copyWithCompanion(ShiftAlarmOverridesCompanion data) {
    return ShiftAlarmOverride(
      day: data.day.present ? data.day.value : this.day,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ShiftAlarmOverride(')
          ..write('day: $day, ')
          ..write('enabled: $enabled')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(day, enabled);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ShiftAlarmOverride &&
          other.day == this.day &&
          other.enabled == this.enabled);
}

class ShiftAlarmOverridesCompanion extends UpdateCompanion<ShiftAlarmOverride> {
  final Value<int> day;
  final Value<bool> enabled;
  const ShiftAlarmOverridesCompanion({
    this.day = const Value.absent(),
    this.enabled = const Value.absent(),
  });
  ShiftAlarmOverridesCompanion.insert({
    this.day = const Value.absent(),
    this.enabled = const Value.absent(),
  });
  static Insertable<ShiftAlarmOverride> custom({
    Expression<int>? day,
    Expression<bool>? enabled,
  }) {
    return RawValuesInsertable({
      if (day != null) 'day': day,
      if (enabled != null) 'enabled': enabled,
    });
  }

  ShiftAlarmOverridesCompanion copyWith(
      {Value<int>? day, Value<bool>? enabled}) {
    return ShiftAlarmOverridesCompanion(
      day: day ?? this.day,
      enabled: enabled ?? this.enabled,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (day.present) {
      map['day'] = Variable<int>(day.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ShiftAlarmOverridesCompanion(')
          ..write('day: $day, ')
          ..write('enabled: $enabled')
          ..write(')'))
        .toString();
  }
}

class $ShiftOverlayAlarmOverridesTable extends ShiftOverlayAlarmOverrides
    with
        TableInfo<$ShiftOverlayAlarmOverridesTable, ShiftOverlayAlarmOverride> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ShiftOverlayAlarmOverridesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _overlayIdMeta =
      const VerificationMeta('overlayId');
  @override
  late final GeneratedColumn<int> overlayId = GeneratedColumn<int>(
      'overlay_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<int> day = GeneratedColumn<int>(
      'day', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _enabledMeta =
      const VerificationMeta('enabled');
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
      'enabled', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("enabled" IN (0, 1))'),
      defaultValue: const Constant(true));
  @override
  List<GeneratedColumn> get $columns => [overlayId, day, enabled];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'shift_overlay_alarm_overrides';
  @override
  VerificationContext validateIntegrity(
      Insertable<ShiftOverlayAlarmOverride> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('overlay_id')) {
      context.handle(_overlayIdMeta,
          overlayId.isAcceptableOrUnknown(data['overlay_id']!, _overlayIdMeta));
    } else if (isInserting) {
      context.missing(_overlayIdMeta);
    }
    if (data.containsKey('day')) {
      context.handle(
          _dayMeta, day.isAcceptableOrUnknown(data['day']!, _dayMeta));
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('enabled')) {
      context.handle(_enabledMeta,
          enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {overlayId, day};
  @override
  ShiftOverlayAlarmOverride map(Map<String, dynamic> data,
      {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ShiftOverlayAlarmOverride(
      overlayId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}overlay_id'])!,
      day: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}day'])!,
      enabled: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}enabled'])!,
    );
  }

  @override
  $ShiftOverlayAlarmOverridesTable createAlias(String alias) {
    return $ShiftOverlayAlarmOverridesTable(attachedDatabase, alias);
  }
}

class ShiftOverlayAlarmOverride extends DataClass
    implements Insertable<ShiftOverlayAlarmOverride> {
  final int overlayId;
  final int day;
  final bool enabled;
  const ShiftOverlayAlarmOverride(
      {required this.overlayId, required this.day, required this.enabled});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['overlay_id'] = Variable<int>(overlayId);
    map['day'] = Variable<int>(day);
    map['enabled'] = Variable<bool>(enabled);
    return map;
  }

  ShiftOverlayAlarmOverridesCompanion toCompanion(bool nullToAbsent) {
    return ShiftOverlayAlarmOverridesCompanion(
      overlayId: Value(overlayId),
      day: Value(day),
      enabled: Value(enabled),
    );
  }

  factory ShiftOverlayAlarmOverride.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ShiftOverlayAlarmOverride(
      overlayId: serializer.fromJson<int>(json['overlayId']),
      day: serializer.fromJson<int>(json['day']),
      enabled: serializer.fromJson<bool>(json['enabled']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'overlayId': serializer.toJson<int>(overlayId),
      'day': serializer.toJson<int>(day),
      'enabled': serializer.toJson<bool>(enabled),
    };
  }

  ShiftOverlayAlarmOverride copyWith(
          {int? overlayId, int? day, bool? enabled}) =>
      ShiftOverlayAlarmOverride(
        overlayId: overlayId ?? this.overlayId,
        day: day ?? this.day,
        enabled: enabled ?? this.enabled,
      );
  ShiftOverlayAlarmOverride copyWithCompanion(
      ShiftOverlayAlarmOverridesCompanion data) {
    return ShiftOverlayAlarmOverride(
      overlayId: data.overlayId.present ? data.overlayId.value : this.overlayId,
      day: data.day.present ? data.day.value : this.day,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ShiftOverlayAlarmOverride(')
          ..write('overlayId: $overlayId, ')
          ..write('day: $day, ')
          ..write('enabled: $enabled')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(overlayId, day, enabled);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ShiftOverlayAlarmOverride &&
          other.overlayId == this.overlayId &&
          other.day == this.day &&
          other.enabled == this.enabled);
}

class ShiftOverlayAlarmOverridesCompanion
    extends UpdateCompanion<ShiftOverlayAlarmOverride> {
  final Value<int> overlayId;
  final Value<int> day;
  final Value<bool> enabled;
  final Value<int> rowid;
  const ShiftOverlayAlarmOverridesCompanion({
    this.overlayId = const Value.absent(),
    this.day = const Value.absent(),
    this.enabled = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ShiftOverlayAlarmOverridesCompanion.insert({
    required int overlayId,
    required int day,
    this.enabled = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : overlayId = Value(overlayId),
        day = Value(day);
  static Insertable<ShiftOverlayAlarmOverride> custom({
    Expression<int>? overlayId,
    Expression<int>? day,
    Expression<bool>? enabled,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (overlayId != null) 'overlay_id': overlayId,
      if (day != null) 'day': day,
      if (enabled != null) 'enabled': enabled,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ShiftOverlayAlarmOverridesCompanion copyWith(
      {Value<int>? overlayId,
      Value<int>? day,
      Value<bool>? enabled,
      Value<int>? rowid}) {
    return ShiftOverlayAlarmOverridesCompanion(
      overlayId: overlayId ?? this.overlayId,
      day: day ?? this.day,
      enabled: enabled ?? this.enabled,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (overlayId.present) {
      map['overlay_id'] = Variable<int>(overlayId.value);
    }
    if (day.present) {
      map['day'] = Variable<int>(day.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ShiftOverlayAlarmOverridesCompanion(')
          ..write('overlayId: $overlayId, ')
          ..write('day: $day, ')
          ..write('enabled: $enabled, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ShiftDayOverridesTable extends ShiftDayOverrides
    with TableInfo<$ShiftDayOverridesTable, ShiftDayOverride> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ShiftDayOverridesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _scheduleIdMeta =
      const VerificationMeta('scheduleId');
  @override
  late final GeneratedColumn<int> scheduleId = GeneratedColumn<int>(
      'schedule_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<int> day = GeneratedColumn<int>(
      'day', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _classIdMeta =
      const VerificationMeta('classId');
  @override
  late final GeneratedColumn<int> classId = GeneratedColumn<int>(
      'class_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [scheduleId, day, classId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'shift_day_overrides';
  @override
  VerificationContext validateIntegrity(Insertable<ShiftDayOverride> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('schedule_id')) {
      context.handle(
          _scheduleIdMeta,
          scheduleId.isAcceptableOrUnknown(
              data['schedule_id']!, _scheduleIdMeta));
    } else if (isInserting) {
      context.missing(_scheduleIdMeta);
    }
    if (data.containsKey('day')) {
      context.handle(
          _dayMeta, day.isAcceptableOrUnknown(data['day']!, _dayMeta));
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('class_id')) {
      context.handle(_classIdMeta,
          classId.isAcceptableOrUnknown(data['class_id']!, _classIdMeta));
    } else if (isInserting) {
      context.missing(_classIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {scheduleId, day};
  @override
  ShiftDayOverride map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ShiftDayOverride(
      scheduleId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}schedule_id'])!,
      day: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}day'])!,
      classId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}class_id'])!,
    );
  }

  @override
  $ShiftDayOverridesTable createAlias(String alias) {
    return $ShiftDayOverridesTable(attachedDatabase, alias);
  }
}

class ShiftDayOverride extends DataClass
    implements Insertable<ShiftDayOverride> {
  final int scheduleId;
  final int day;
  final int classId;
  const ShiftDayOverride(
      {required this.scheduleId, required this.day, required this.classId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['schedule_id'] = Variable<int>(scheduleId);
    map['day'] = Variable<int>(day);
    map['class_id'] = Variable<int>(classId);
    return map;
  }

  ShiftDayOverridesCompanion toCompanion(bool nullToAbsent) {
    return ShiftDayOverridesCompanion(
      scheduleId: Value(scheduleId),
      day: Value(day),
      classId: Value(classId),
    );
  }

  factory ShiftDayOverride.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ShiftDayOverride(
      scheduleId: serializer.fromJson<int>(json['scheduleId']),
      day: serializer.fromJson<int>(json['day']),
      classId: serializer.fromJson<int>(json['classId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'scheduleId': serializer.toJson<int>(scheduleId),
      'day': serializer.toJson<int>(day),
      'classId': serializer.toJson<int>(classId),
    };
  }

  ShiftDayOverride copyWith({int? scheduleId, int? day, int? classId}) =>
      ShiftDayOverride(
        scheduleId: scheduleId ?? this.scheduleId,
        day: day ?? this.day,
        classId: classId ?? this.classId,
      );
  ShiftDayOverride copyWithCompanion(ShiftDayOverridesCompanion data) {
    return ShiftDayOverride(
      scheduleId:
          data.scheduleId.present ? data.scheduleId.value : this.scheduleId,
      day: data.day.present ? data.day.value : this.day,
      classId: data.classId.present ? data.classId.value : this.classId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ShiftDayOverride(')
          ..write('scheduleId: $scheduleId, ')
          ..write('day: $day, ')
          ..write('classId: $classId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(scheduleId, day, classId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ShiftDayOverride &&
          other.scheduleId == this.scheduleId &&
          other.day == this.day &&
          other.classId == this.classId);
}

class ShiftDayOverridesCompanion extends UpdateCompanion<ShiftDayOverride> {
  final Value<int> scheduleId;
  final Value<int> day;
  final Value<int> classId;
  final Value<int> rowid;
  const ShiftDayOverridesCompanion({
    this.scheduleId = const Value.absent(),
    this.day = const Value.absent(),
    this.classId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ShiftDayOverridesCompanion.insert({
    required int scheduleId,
    required int day,
    required int classId,
    this.rowid = const Value.absent(),
  })  : scheduleId = Value(scheduleId),
        day = Value(day),
        classId = Value(classId);
  static Insertable<ShiftDayOverride> custom({
    Expression<int>? scheduleId,
    Expression<int>? day,
    Expression<int>? classId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (scheduleId != null) 'schedule_id': scheduleId,
      if (day != null) 'day': day,
      if (classId != null) 'class_id': classId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ShiftDayOverridesCompanion copyWith(
      {Value<int>? scheduleId,
      Value<int>? day,
      Value<int>? classId,
      Value<int>? rowid}) {
    return ShiftDayOverridesCompanion(
      scheduleId: scheduleId ?? this.scheduleId,
      day: day ?? this.day,
      classId: classId ?? this.classId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (scheduleId.present) {
      map['schedule_id'] = Variable<int>(scheduleId.value);
    }
    if (day.present) {
      map['day'] = Variable<int>(day.value);
    }
    if (classId.present) {
      map['class_id'] = Variable<int>(classId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ShiftDayOverridesCompanion(')
          ..write('scheduleId: $scheduleId, ')
          ..write('day: $day, ')
          ..write('classId: $classId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ShiftDayExtrasTable extends ShiftDayExtras
    with TableInfo<$ShiftDayExtrasTable, ShiftDayExtra> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ShiftDayExtrasTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _scheduleIdMeta =
      const VerificationMeta('scheduleId');
  @override
  late final GeneratedColumn<int> scheduleId = GeneratedColumn<int>(
      'schedule_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<int> day = GeneratedColumn<int>(
      'day', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<int> kind = GeneratedColumn<int>(
      'kind', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _minutesMeta =
      const VerificationMeta('minutes');
  @override
  late final GeneratedColumn<int> minutes = GeneratedColumn<int>(
      'minutes', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _leaveKindMeta =
      const VerificationMeta('leaveKind');
  @override
  late final GeneratedColumn<String> leaveKind = GeneratedColumn<String>(
      'leave_kind', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
      'note', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _daysMeta = const VerificationMeta('days');
  @override
  late final GeneratedColumn<int> days = GeneratedColumn<int>(
      'days', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  @override
  List<GeneratedColumn> get $columns =>
      [scheduleId, day, kind, minutes, leaveKind, note, days];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'shift_day_extras';
  @override
  VerificationContext validateIntegrity(Insertable<ShiftDayExtra> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('schedule_id')) {
      context.handle(
          _scheduleIdMeta,
          scheduleId.isAcceptableOrUnknown(
              data['schedule_id']!, _scheduleIdMeta));
    }
    if (data.containsKey('day')) {
      context.handle(
          _dayMeta, day.isAcceptableOrUnknown(data['day']!, _dayMeta));
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
          _kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('minutes')) {
      context.handle(_minutesMeta,
          minutes.isAcceptableOrUnknown(data['minutes']!, _minutesMeta));
    } else if (isInserting) {
      context.missing(_minutesMeta);
    }
    if (data.containsKey('leave_kind')) {
      context.handle(_leaveKindMeta,
          leaveKind.isAcceptableOrUnknown(data['leave_kind']!, _leaveKindMeta));
    }
    if (data.containsKey('note')) {
      context.handle(
          _noteMeta, note.isAcceptableOrUnknown(data['note']!, _noteMeta));
    }
    if (data.containsKey('days')) {
      context.handle(
          _daysMeta, days.isAcceptableOrUnknown(data['days']!, _daysMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {scheduleId, day, kind};
  @override
  ShiftDayExtra map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ShiftDayExtra(
      scheduleId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}schedule_id'])!,
      day: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}day'])!,
      kind: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}kind'])!,
      minutes: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}minutes'])!,
      leaveKind: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}leave_kind']),
      note: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}note']),
      days: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}days'])!,
    );
  }

  @override
  $ShiftDayExtrasTable createAlias(String alias) {
    return $ShiftDayExtrasTable(attachedDatabase, alias);
  }
}

class ShiftDayExtra extends DataClass implements Insertable<ShiftDayExtra> {
  final int scheduleId;
  final int day;
  final int kind;
  final int minutes;

  /// 请假类型**键**（见 `domain/day_extra.dart` 顶部）：内置五类用英文键，
  /// 自定义存 `custom:<名字>`。加班行这一列恒为 null。
  ///
  /// 存键而不是外键表：类型是「写这条记录时的事实」，用户以后删掉自定义类型，
  /// 历史记录也得照样读得出来 —— 外键会把它变成空白。
  final String? leaveKind;

  /// 备注（请假 / 加班各自一行各一份）。v17 新增。
  final String? note;

  /// 年假天数（v25 新增）：年假按天计，每个被勾选的日期 1 天（分钟列写 1440）；
  /// 旧记录 / 非年假为 0。
  final int days;
  const ShiftDayExtra(
      {required this.scheduleId,
      required this.day,
      required this.kind,
      required this.minutes,
      this.leaveKind,
      this.note,
      required this.days});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['schedule_id'] = Variable<int>(scheduleId);
    map['day'] = Variable<int>(day);
    map['kind'] = Variable<int>(kind);
    map['minutes'] = Variable<int>(minutes);
    if (!nullToAbsent || leaveKind != null) {
      map['leave_kind'] = Variable<String>(leaveKind);
    }
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    map['days'] = Variable<int>(days);
    return map;
  }

  ShiftDayExtrasCompanion toCompanion(bool nullToAbsent) {
    return ShiftDayExtrasCompanion(
      scheduleId: Value(scheduleId),
      day: Value(day),
      kind: Value(kind),
      minutes: Value(minutes),
      leaveKind: leaveKind == null && nullToAbsent
          ? const Value.absent()
          : Value(leaveKind),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      days: Value(days),
    );
  }

  factory ShiftDayExtra.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ShiftDayExtra(
      scheduleId: serializer.fromJson<int>(json['scheduleId']),
      day: serializer.fromJson<int>(json['day']),
      kind: serializer.fromJson<int>(json['kind']),
      minutes: serializer.fromJson<int>(json['minutes']),
      leaveKind: serializer.fromJson<String?>(json['leaveKind']),
      note: serializer.fromJson<String?>(json['note']),
      days: serializer.fromJson<int>(json['days']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'scheduleId': serializer.toJson<int>(scheduleId),
      'day': serializer.toJson<int>(day),
      'kind': serializer.toJson<int>(kind),
      'minutes': serializer.toJson<int>(minutes),
      'leaveKind': serializer.toJson<String?>(leaveKind),
      'note': serializer.toJson<String?>(note),
      'days': serializer.toJson<int>(days),
    };
  }

  ShiftDayExtra copyWith(
          {int? scheduleId,
          int? day,
          int? kind,
          int? minutes,
          Value<String?> leaveKind = const Value.absent(),
          Value<String?> note = const Value.absent(),
          int? days}) =>
      ShiftDayExtra(
        scheduleId: scheduleId ?? this.scheduleId,
        day: day ?? this.day,
        kind: kind ?? this.kind,
        minutes: minutes ?? this.minutes,
        leaveKind: leaveKind.present ? leaveKind.value : this.leaveKind,
        note: note.present ? note.value : this.note,
        days: days ?? this.days,
      );
  ShiftDayExtra copyWithCompanion(ShiftDayExtrasCompanion data) {
    return ShiftDayExtra(
      scheduleId:
          data.scheduleId.present ? data.scheduleId.value : this.scheduleId,
      day: data.day.present ? data.day.value : this.day,
      kind: data.kind.present ? data.kind.value : this.kind,
      minutes: data.minutes.present ? data.minutes.value : this.minutes,
      leaveKind: data.leaveKind.present ? data.leaveKind.value : this.leaveKind,
      note: data.note.present ? data.note.value : this.note,
      days: data.days.present ? data.days.value : this.days,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ShiftDayExtra(')
          ..write('scheduleId: $scheduleId, ')
          ..write('day: $day, ')
          ..write('kind: $kind, ')
          ..write('minutes: $minutes, ')
          ..write('leaveKind: $leaveKind, ')
          ..write('note: $note, ')
          ..write('days: $days')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(scheduleId, day, kind, minutes, leaveKind, note, days);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ShiftDayExtra &&
          other.scheduleId == this.scheduleId &&
          other.day == this.day &&
          other.kind == this.kind &&
          other.minutes == this.minutes &&
          other.leaveKind == this.leaveKind &&
          other.note == this.note &&
          other.days == this.days);
}

class ShiftDayExtrasCompanion extends UpdateCompanion<ShiftDayExtra> {
  final Value<int> scheduleId;
  final Value<int> day;
  final Value<int> kind;
  final Value<int> minutes;
  final Value<String?> leaveKind;
  final Value<String?> note;
  final Value<int> days;
  final Value<int> rowid;
  const ShiftDayExtrasCompanion({
    this.scheduleId = const Value.absent(),
    this.day = const Value.absent(),
    this.kind = const Value.absent(),
    this.minutes = const Value.absent(),
    this.leaveKind = const Value.absent(),
    this.note = const Value.absent(),
    this.days = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ShiftDayExtrasCompanion.insert({
    this.scheduleId = const Value.absent(),
    required int day,
    required int kind,
    required int minutes,
    this.leaveKind = const Value.absent(),
    this.note = const Value.absent(),
    this.days = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : day = Value(day),
        kind = Value(kind),
        minutes = Value(minutes);
  static Insertable<ShiftDayExtra> custom({
    Expression<int>? scheduleId,
    Expression<int>? day,
    Expression<int>? kind,
    Expression<int>? minutes,
    Expression<String>? leaveKind,
    Expression<String>? note,
    Expression<int>? days,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (scheduleId != null) 'schedule_id': scheduleId,
      if (day != null) 'day': day,
      if (kind != null) 'kind': kind,
      if (minutes != null) 'minutes': minutes,
      if (leaveKind != null) 'leave_kind': leaveKind,
      if (note != null) 'note': note,
      if (days != null) 'days': days,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ShiftDayExtrasCompanion copyWith(
      {Value<int>? scheduleId,
      Value<int>? day,
      Value<int>? kind,
      Value<int>? minutes,
      Value<String?>? leaveKind,
      Value<String?>? note,
      Value<int>? days,
      Value<int>? rowid}) {
    return ShiftDayExtrasCompanion(
      scheduleId: scheduleId ?? this.scheduleId,
      day: day ?? this.day,
      kind: kind ?? this.kind,
      minutes: minutes ?? this.minutes,
      leaveKind: leaveKind ?? this.leaveKind,
      note: note ?? this.note,
      days: days ?? this.days,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (scheduleId.present) {
      map['schedule_id'] = Variable<int>(scheduleId.value);
    }
    if (day.present) {
      map['day'] = Variable<int>(day.value);
    }
    if (kind.present) {
      map['kind'] = Variable<int>(kind.value);
    }
    if (minutes.present) {
      map['minutes'] = Variable<int>(minutes.value);
    }
    if (leaveKind.present) {
      map['leave_kind'] = Variable<String>(leaveKind.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (days.present) {
      map['days'] = Variable<int>(days.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ShiftDayExtrasCompanion(')
          ..write('scheduleId: $scheduleId, ')
          ..write('day: $day, ')
          ..write('kind: $kind, ')
          ..write('minutes: $minutes, ')
          ..write('leaveKind: $leaveKind, ')
          ..write('note: $note, ')
          ..write('days: $days, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ShiftDayNotesTable extends ShiftDayNotes
    with TableInfo<$ShiftDayNotesTable, ShiftDayNote> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ShiftDayNotesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _scheduleIdMeta =
      const VerificationMeta('scheduleId');
  @override
  late final GeneratedColumn<int> scheduleId = GeneratedColumn<int>(
      'schedule_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<int> day = GeneratedColumn<int>(
      'day', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
      'note', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [scheduleId, day, note];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'shift_day_notes';
  @override
  VerificationContext validateIntegrity(Insertable<ShiftDayNote> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('schedule_id')) {
      context.handle(
          _scheduleIdMeta,
          scheduleId.isAcceptableOrUnknown(
              data['schedule_id']!, _scheduleIdMeta));
    }
    if (data.containsKey('day')) {
      context.handle(
          _dayMeta, day.isAcceptableOrUnknown(data['day']!, _dayMeta));
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
          _noteMeta, note.isAcceptableOrUnknown(data['note']!, _noteMeta));
    } else if (isInserting) {
      context.missing(_noteMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {scheduleId, day};
  @override
  ShiftDayNote map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ShiftDayNote(
      scheduleId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}schedule_id'])!,
      day: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}day'])!,
      note: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}note'])!,
    );
  }

  @override
  $ShiftDayNotesTable createAlias(String alias) {
    return $ShiftDayNotesTable(attachedDatabase, alias);
  }
}

class ShiftDayNote extends DataClass implements Insertable<ShiftDayNote> {
  final int scheduleId;
  final int day;

  /// 备注正文（已 trim；写入侧空串直接删行）。
  final String note;
  const ShiftDayNote(
      {required this.scheduleId, required this.day, required this.note});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['schedule_id'] = Variable<int>(scheduleId);
    map['day'] = Variable<int>(day);
    map['note'] = Variable<String>(note);
    return map;
  }

  ShiftDayNotesCompanion toCompanion(bool nullToAbsent) {
    return ShiftDayNotesCompanion(
      scheduleId: Value(scheduleId),
      day: Value(day),
      note: Value(note),
    );
  }

  factory ShiftDayNote.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ShiftDayNote(
      scheduleId: serializer.fromJson<int>(json['scheduleId']),
      day: serializer.fromJson<int>(json['day']),
      note: serializer.fromJson<String>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'scheduleId': serializer.toJson<int>(scheduleId),
      'day': serializer.toJson<int>(day),
      'note': serializer.toJson<String>(note),
    };
  }

  ShiftDayNote copyWith({int? scheduleId, int? day, String? note}) =>
      ShiftDayNote(
        scheduleId: scheduleId ?? this.scheduleId,
        day: day ?? this.day,
        note: note ?? this.note,
      );
  ShiftDayNote copyWithCompanion(ShiftDayNotesCompanion data) {
    return ShiftDayNote(
      scheduleId:
          data.scheduleId.present ? data.scheduleId.value : this.scheduleId,
      day: data.day.present ? data.day.value : this.day,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ShiftDayNote(')
          ..write('scheduleId: $scheduleId, ')
          ..write('day: $day, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(scheduleId, day, note);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ShiftDayNote &&
          other.scheduleId == this.scheduleId &&
          other.day == this.day &&
          other.note == this.note);
}

class ShiftDayNotesCompanion extends UpdateCompanion<ShiftDayNote> {
  final Value<int> scheduleId;
  final Value<int> day;
  final Value<String> note;
  final Value<int> rowid;
  const ShiftDayNotesCompanion({
    this.scheduleId = const Value.absent(),
    this.day = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ShiftDayNotesCompanion.insert({
    this.scheduleId = const Value.absent(),
    required int day,
    required String note,
    this.rowid = const Value.absent(),
  })  : day = Value(day),
        note = Value(note);
  static Insertable<ShiftDayNote> custom({
    Expression<int>? scheduleId,
    Expression<int>? day,
    Expression<String>? note,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (scheduleId != null) 'schedule_id': scheduleId,
      if (day != null) 'day': day,
      if (note != null) 'note': note,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ShiftDayNotesCompanion copyWith(
      {Value<int>? scheduleId,
      Value<int>? day,
      Value<String>? note,
      Value<int>? rowid}) {
    return ShiftDayNotesCompanion(
      scheduleId: scheduleId ?? this.scheduleId,
      day: day ?? this.day,
      note: note ?? this.note,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (scheduleId.present) {
      map['schedule_id'] = Variable<int>(scheduleId.value);
    }
    if (day.present) {
      map['day'] = Variable<int>(day.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ShiftDayNotesCompanion(')
          ..write('scheduleId: $scheduleId, ')
          ..write('day: $day, ')
          ..write('note: $note, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CustomTemplatesTable extends CustomTemplates
    with TableInfo<$CustomTemplatesTable, CustomTemplate> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CustomTemplatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _classesMeta =
      const VerificationMeta('classes');
  @override
  late final GeneratedColumn<String> classes = GeneratedColumn<String>(
      'classes', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _cycleMeta = const VerificationMeta('cycle');
  @override
  late final GeneratedColumn<String> cycle = GeneratedColumn<String>(
      'cycle', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _teamCountMeta =
      const VerificationMeta('teamCount');
  @override
  late final GeneratedColumn<int> teamCount = GeneratedColumn<int>(
      'team_count', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _teamOffsetsMeta =
      const VerificationMeta('teamOffsets');
  @override
  late final GeneratedColumn<String> teamOffsets = GeneratedColumn<String>(
      'team_offsets', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _monthlyMeta =
      const VerificationMeta('monthly');
  @override
  late final GeneratedColumn<bool> monthly = GeneratedColumn<bool>(
      'monthly', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("monthly" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _monthSegmentsMeta =
      const VerificationMeta('monthSegments');
  @override
  late final GeneratedColumn<String> monthSegments = GeneratedColumn<String>(
      'month_segments', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _teamSegOffsetsMeta =
      const VerificationMeta('teamSegOffsets');
  @override
  late final GeneratedColumn<String> teamSegOffsets = GeneratedColumn<String>(
      'team_seg_offsets', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _overlaysMeta =
      const VerificationMeta('overlays');
  @override
  late final GeneratedColumn<String> overlays = GeneratedColumn<String>(
      'overlays', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        name,
        classes,
        cycle,
        teamCount,
        teamOffsets,
        monthly,
        monthSegments,
        teamSegOffsets,
        overlays,
        createdAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'custom_templates';
  @override
  VerificationContext validateIntegrity(Insertable<CustomTemplate> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('classes')) {
      context.handle(_classesMeta,
          classes.isAcceptableOrUnknown(data['classes']!, _classesMeta));
    } else if (isInserting) {
      context.missing(_classesMeta);
    }
    if (data.containsKey('cycle')) {
      context.handle(
          _cycleMeta, cycle.isAcceptableOrUnknown(data['cycle']!, _cycleMeta));
    } else if (isInserting) {
      context.missing(_cycleMeta);
    }
    if (data.containsKey('team_count')) {
      context.handle(_teamCountMeta,
          teamCount.isAcceptableOrUnknown(data['team_count']!, _teamCountMeta));
    } else if (isInserting) {
      context.missing(_teamCountMeta);
    }
    if (data.containsKey('team_offsets')) {
      context.handle(
          _teamOffsetsMeta,
          teamOffsets.isAcceptableOrUnknown(
              data['team_offsets']!, _teamOffsetsMeta));
    } else if (isInserting) {
      context.missing(_teamOffsetsMeta);
    }
    if (data.containsKey('monthly')) {
      context.handle(_monthlyMeta,
          monthly.isAcceptableOrUnknown(data['monthly']!, _monthlyMeta));
    }
    if (data.containsKey('month_segments')) {
      context.handle(
          _monthSegmentsMeta,
          monthSegments.isAcceptableOrUnknown(
              data['month_segments']!, _monthSegmentsMeta));
    }
    if (data.containsKey('team_seg_offsets')) {
      context.handle(
          _teamSegOffsetsMeta,
          teamSegOffsets.isAcceptableOrUnknown(
              data['team_seg_offsets']!, _teamSegOffsetsMeta));
    }
    if (data.containsKey('overlays')) {
      context.handle(_overlaysMeta,
          overlays.isAcceptableOrUnknown(data['overlays']!, _overlaysMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CustomTemplate map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CustomTemplate(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      classes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}classes'])!,
      cycle: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}cycle'])!,
      teamCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}team_count'])!,
      teamOffsets: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}team_offsets'])!,
      monthly: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}monthly'])!,
      monthSegments: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}month_segments'])!,
      teamSegOffsets: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}team_seg_offsets'])!,
      overlays: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}overlays'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $CustomTemplatesTable createAlias(String alias) {
    return $CustomTemplatesTable(attachedDatabase, alias);
  }
}

class CustomTemplate extends DataClass implements Insertable<CustomTemplate> {
  final int id;
  final String name;

  /// 班次定义数组（JSON；见 `encodeTemplateClasses`）。**不含班次 id**。
  final String classes;

  /// 周期下标序列（逗号分隔；见 `encodeTemplateCycle`）。
  final String cycle;
  final int teamCount;

  /// 班组错位（逗号分隔）。保存时已归一化成「我们班组在第 0 位、错位 0」。
  final String teamOffsets;

  /// 这套模板走按月锚定吗。默认 0 —— 老模板读回来一律还是周期模板。
  final bool monthly;

  /// 按月切法（`startDay:classIndex` 逗号分隔）。**存的是下标**，与 [cycle] 同一
  /// 条约定：模板里的班次没有稳定身份（见 [classes]）。
  final String monthSegments;

  /// 班组的**段**偏移（逗号分隔）。与 [teamOffsets] 一样已归一化。
  final String teamSegOffsets;

  /// 组合模板：跟主方案一起保存的叠加排班配置（JSON，见 `encodeTemplateOverlays`）。
  ///
  /// v23 新增；老模板的行由默认空串兜底，读回来就是「没有叠加」的普通模板。
  final String overlays;
  final DateTime createdAt;
  const CustomTemplate(
      {required this.id,
      required this.name,
      required this.classes,
      required this.cycle,
      required this.teamCount,
      required this.teamOffsets,
      required this.monthly,
      required this.monthSegments,
      required this.teamSegOffsets,
      required this.overlays,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['classes'] = Variable<String>(classes);
    map['cycle'] = Variable<String>(cycle);
    map['team_count'] = Variable<int>(teamCount);
    map['team_offsets'] = Variable<String>(teamOffsets);
    map['monthly'] = Variable<bool>(monthly);
    map['month_segments'] = Variable<String>(monthSegments);
    map['team_seg_offsets'] = Variable<String>(teamSegOffsets);
    map['overlays'] = Variable<String>(overlays);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  CustomTemplatesCompanion toCompanion(bool nullToAbsent) {
    return CustomTemplatesCompanion(
      id: Value(id),
      name: Value(name),
      classes: Value(classes),
      cycle: Value(cycle),
      teamCount: Value(teamCount),
      teamOffsets: Value(teamOffsets),
      monthly: Value(monthly),
      monthSegments: Value(monthSegments),
      teamSegOffsets: Value(teamSegOffsets),
      overlays: Value(overlays),
      createdAt: Value(createdAt),
    );
  }

  factory CustomTemplate.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CustomTemplate(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      classes: serializer.fromJson<String>(json['classes']),
      cycle: serializer.fromJson<String>(json['cycle']),
      teamCount: serializer.fromJson<int>(json['teamCount']),
      teamOffsets: serializer.fromJson<String>(json['teamOffsets']),
      monthly: serializer.fromJson<bool>(json['monthly']),
      monthSegments: serializer.fromJson<String>(json['monthSegments']),
      teamSegOffsets: serializer.fromJson<String>(json['teamSegOffsets']),
      overlays: serializer.fromJson<String>(json['overlays']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'classes': serializer.toJson<String>(classes),
      'cycle': serializer.toJson<String>(cycle),
      'teamCount': serializer.toJson<int>(teamCount),
      'teamOffsets': serializer.toJson<String>(teamOffsets),
      'monthly': serializer.toJson<bool>(monthly),
      'monthSegments': serializer.toJson<String>(monthSegments),
      'teamSegOffsets': serializer.toJson<String>(teamSegOffsets),
      'overlays': serializer.toJson<String>(overlays),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  CustomTemplate copyWith(
          {int? id,
          String? name,
          String? classes,
          String? cycle,
          int? teamCount,
          String? teamOffsets,
          bool? monthly,
          String? monthSegments,
          String? teamSegOffsets,
          String? overlays,
          DateTime? createdAt}) =>
      CustomTemplate(
        id: id ?? this.id,
        name: name ?? this.name,
        classes: classes ?? this.classes,
        cycle: cycle ?? this.cycle,
        teamCount: teamCount ?? this.teamCount,
        teamOffsets: teamOffsets ?? this.teamOffsets,
        monthly: monthly ?? this.monthly,
        monthSegments: monthSegments ?? this.monthSegments,
        teamSegOffsets: teamSegOffsets ?? this.teamSegOffsets,
        overlays: overlays ?? this.overlays,
        createdAt: createdAt ?? this.createdAt,
      );
  CustomTemplate copyWithCompanion(CustomTemplatesCompanion data) {
    return CustomTemplate(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      classes: data.classes.present ? data.classes.value : this.classes,
      cycle: data.cycle.present ? data.cycle.value : this.cycle,
      teamCount: data.teamCount.present ? data.teamCount.value : this.teamCount,
      teamOffsets:
          data.teamOffsets.present ? data.teamOffsets.value : this.teamOffsets,
      monthly: data.monthly.present ? data.monthly.value : this.monthly,
      monthSegments: data.monthSegments.present
          ? data.monthSegments.value
          : this.monthSegments,
      teamSegOffsets: data.teamSegOffsets.present
          ? data.teamSegOffsets.value
          : this.teamSegOffsets,
      overlays: data.overlays.present ? data.overlays.value : this.overlays,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CustomTemplate(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('classes: $classes, ')
          ..write('cycle: $cycle, ')
          ..write('teamCount: $teamCount, ')
          ..write('teamOffsets: $teamOffsets, ')
          ..write('monthly: $monthly, ')
          ..write('monthSegments: $monthSegments, ')
          ..write('teamSegOffsets: $teamSegOffsets, ')
          ..write('overlays: $overlays, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, classes, cycle, teamCount,
      teamOffsets, monthly, monthSegments, teamSegOffsets, overlays, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CustomTemplate &&
          other.id == this.id &&
          other.name == this.name &&
          other.classes == this.classes &&
          other.cycle == this.cycle &&
          other.teamCount == this.teamCount &&
          other.teamOffsets == this.teamOffsets &&
          other.monthly == this.monthly &&
          other.monthSegments == this.monthSegments &&
          other.teamSegOffsets == this.teamSegOffsets &&
          other.overlays == this.overlays &&
          other.createdAt == this.createdAt);
}

class CustomTemplatesCompanion extends UpdateCompanion<CustomTemplate> {
  final Value<int> id;
  final Value<String> name;
  final Value<String> classes;
  final Value<String> cycle;
  final Value<int> teamCount;
  final Value<String> teamOffsets;
  final Value<bool> monthly;
  final Value<String> monthSegments;
  final Value<String> teamSegOffsets;
  final Value<String> overlays;
  final Value<DateTime> createdAt;
  const CustomTemplatesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.classes = const Value.absent(),
    this.cycle = const Value.absent(),
    this.teamCount = const Value.absent(),
    this.teamOffsets = const Value.absent(),
    this.monthly = const Value.absent(),
    this.monthSegments = const Value.absent(),
    this.teamSegOffsets = const Value.absent(),
    this.overlays = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  CustomTemplatesCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    required String classes,
    required String cycle,
    required int teamCount,
    required String teamOffsets,
    this.monthly = const Value.absent(),
    this.monthSegments = const Value.absent(),
    this.teamSegOffsets = const Value.absent(),
    this.overlays = const Value.absent(),
    required DateTime createdAt,
  })  : name = Value(name),
        classes = Value(classes),
        cycle = Value(cycle),
        teamCount = Value(teamCount),
        teamOffsets = Value(teamOffsets),
        createdAt = Value(createdAt);
  static Insertable<CustomTemplate> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? classes,
    Expression<String>? cycle,
    Expression<int>? teamCount,
    Expression<String>? teamOffsets,
    Expression<bool>? monthly,
    Expression<String>? monthSegments,
    Expression<String>? teamSegOffsets,
    Expression<String>? overlays,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (classes != null) 'classes': classes,
      if (cycle != null) 'cycle': cycle,
      if (teamCount != null) 'team_count': teamCount,
      if (teamOffsets != null) 'team_offsets': teamOffsets,
      if (monthly != null) 'monthly': monthly,
      if (monthSegments != null) 'month_segments': monthSegments,
      if (teamSegOffsets != null) 'team_seg_offsets': teamSegOffsets,
      if (overlays != null) 'overlays': overlays,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  CustomTemplatesCompanion copyWith(
      {Value<int>? id,
      Value<String>? name,
      Value<String>? classes,
      Value<String>? cycle,
      Value<int>? teamCount,
      Value<String>? teamOffsets,
      Value<bool>? monthly,
      Value<String>? monthSegments,
      Value<String>? teamSegOffsets,
      Value<String>? overlays,
      Value<DateTime>? createdAt}) {
    return CustomTemplatesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      classes: classes ?? this.classes,
      cycle: cycle ?? this.cycle,
      teamCount: teamCount ?? this.teamCount,
      teamOffsets: teamOffsets ?? this.teamOffsets,
      monthly: monthly ?? this.monthly,
      monthSegments: monthSegments ?? this.monthSegments,
      teamSegOffsets: teamSegOffsets ?? this.teamSegOffsets,
      overlays: overlays ?? this.overlays,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (classes.present) {
      map['classes'] = Variable<String>(classes.value);
    }
    if (cycle.present) {
      map['cycle'] = Variable<String>(cycle.value);
    }
    if (teamCount.present) {
      map['team_count'] = Variable<int>(teamCount.value);
    }
    if (teamOffsets.present) {
      map['team_offsets'] = Variable<String>(teamOffsets.value);
    }
    if (monthly.present) {
      map['monthly'] = Variable<bool>(monthly.value);
    }
    if (monthSegments.present) {
      map['month_segments'] = Variable<String>(monthSegments.value);
    }
    if (teamSegOffsets.present) {
      map['team_seg_offsets'] = Variable<String>(teamSegOffsets.value);
    }
    if (overlays.present) {
      map['overlays'] = Variable<String>(overlays.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CustomTemplatesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('classes: $classes, ')
          ..write('cycle: $cycle, ')
          ..write('teamCount: $teamCount, ')
          ..write('teamOffsets: $teamOffsets, ')
          ..write('monthly: $monthly, ')
          ..write('monthSegments: $monthSegments, ')
          ..write('teamSegOffsets: $teamSegOffsets, ')
          ..write('overlays: $overlays, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $RecurringSeriesRowsTable extends RecurringSeriesRows
    with TableInfo<$RecurringSeriesRowsTable, RecurringSeriesRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecurringSeriesRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _timeMinuteMeta =
      const VerificationMeta('timeMinute');
  @override
  late final GeneratedColumn<int> timeMinute = GeneratedColumn<int>(
      'time_minute', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _advanceRemindMinutesMeta =
      const VerificationMeta('advanceRemindMinutes');
  @override
  late final GeneratedColumn<int> advanceRemindMinutes = GeneratedColumn<int>(
      'advance_remind_minutes', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _alarmEnabledMeta =
      const VerificationMeta('alarmEnabled');
  @override
  late final GeneratedColumn<bool> alarmEnabled = GeneratedColumn<bool>(
      'alarm_enabled', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("alarm_enabled" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _repeatTypeMeta =
      const VerificationMeta('repeatType');
  @override
  late final GeneratedColumn<int> repeatType = GeneratedColumn<int>(
      'repeat_type', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _weekdaysMeta =
      const VerificationMeta('weekdays');
  @override
  late final GeneratedColumn<int> weekdays = GeneratedColumn<int>(
      'weekdays', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _monthDaysMeta =
      const VerificationMeta('monthDays');
  @override
  late final GeneratedColumn<int> monthDays = GeneratedColumn<int>(
      'month_days', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _shiftNamesMeta =
      const VerificationMeta('shiftNames');
  @override
  late final GeneratedColumn<String> shiftNames = GeneratedColumn<String>(
      'shift_names', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _startDateMeta =
      const VerificationMeta('startDate');
  @override
  late final GeneratedColumn<DateTime> startDate = GeneratedColumn<DateTime>(
      'start_date', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _skipThroughMeta =
      const VerificationMeta('skipThrough');
  @override
  late final GeneratedColumn<int> skipThrough = GeneratedColumn<int>(
      'skip_through', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _enabledMeta =
      const VerificationMeta('enabled');
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
      'enabled', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("enabled" IN (0, 1))'),
      defaultValue: const Constant(true));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        title,
        timeMinute,
        advanceRemindMinutes,
        alarmEnabled,
        repeatType,
        weekdays,
        monthDays,
        shiftNames,
        startDate,
        skipThrough,
        enabled,
        createdAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recurring_series_rows';
  @override
  VerificationContext validateIntegrity(Insertable<RecurringSeriesRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('time_minute')) {
      context.handle(
          _timeMinuteMeta,
          timeMinute.isAcceptableOrUnknown(
              data['time_minute']!, _timeMinuteMeta));
    }
    if (data.containsKey('advance_remind_minutes')) {
      context.handle(
          _advanceRemindMinutesMeta,
          advanceRemindMinutes.isAcceptableOrUnknown(
              data['advance_remind_minutes']!, _advanceRemindMinutesMeta));
    }
    if (data.containsKey('alarm_enabled')) {
      context.handle(
          _alarmEnabledMeta,
          alarmEnabled.isAcceptableOrUnknown(
              data['alarm_enabled']!, _alarmEnabledMeta));
    }
    if (data.containsKey('repeat_type')) {
      context.handle(
          _repeatTypeMeta,
          repeatType.isAcceptableOrUnknown(
              data['repeat_type']!, _repeatTypeMeta));
    }
    if (data.containsKey('weekdays')) {
      context.handle(_weekdaysMeta,
          weekdays.isAcceptableOrUnknown(data['weekdays']!, _weekdaysMeta));
    }
    if (data.containsKey('month_days')) {
      context.handle(_monthDaysMeta,
          monthDays.isAcceptableOrUnknown(data['month_days']!, _monthDaysMeta));
    }
    if (data.containsKey('shift_names')) {
      context.handle(
          _shiftNamesMeta,
          shiftNames.isAcceptableOrUnknown(
              data['shift_names']!, _shiftNamesMeta));
    }
    if (data.containsKey('start_date')) {
      context.handle(_startDateMeta,
          startDate.isAcceptableOrUnknown(data['start_date']!, _startDateMeta));
    } else if (isInserting) {
      context.missing(_startDateMeta);
    }
    if (data.containsKey('skip_through')) {
      context.handle(
          _skipThroughMeta,
          skipThrough.isAcceptableOrUnknown(
              data['skip_through']!, _skipThroughMeta));
    }
    if (data.containsKey('enabled')) {
      context.handle(_enabledMeta,
          enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RecurringSeriesRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecurringSeriesRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      timeMinute: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}time_minute']),
      advanceRemindMinutes: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}advance_remind_minutes']),
      alarmEnabled: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}alarm_enabled'])!,
      repeatType: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}repeat_type'])!,
      weekdays: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}weekdays'])!,
      monthDays: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}month_days'])!,
      shiftNames: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}shift_names']),
      startDate: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}start_date'])!,
      skipThrough: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}skip_through']),
      enabled: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}enabled'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $RecurringSeriesRowsTable createAlias(String alias) {
    return $RecurringSeriesRowsTable(attachedDatabase, alias);
  }
}

class RecurringSeriesRow extends DataClass
    implements Insertable<RecurringSeriesRow> {
  final int id;
  final String title;

  /// 分钟自午夜；空 = 全天。
  final int? timeMinute;

  /// 提醒档位；空 = 不提醒。语义与 `ScheduleEvents.advanceRemindMinutes` 一致。
  final int? advanceRemindMinutes;
  final bool alarmEnabled;

  /// 0 = 每天，1 = 每周（看 [weekdays]），2 = 每月（看 [monthDays]），
  /// 3 = 按班次（看 [shiftNames]）。
  final int repeatType;

  /// 每周：`1 << (weekday - 1)`，周一 = 1。与 `CustomAlarms.weekdays` 同一约定。
  final int weekdays;

  /// 每月：1..31 的**位掩码**（`1 << (day - 1)`，与 [weekdays] 同一套路）。
  /// 该月没有这一天时取该月最后一天；多个选中日夹到月末后会去重。
  ///
  /// v15 之前这里是单日的 `month_day`，那一版的行在迁移里换算成掩码。
  final int monthDays;

  /// 按班次：选中的班次**名字**列表（JSON 数组），按名字匹配 —— 换排班表后只要
  /// 新表里有同名班次就继续生效。空 / null = 未选。
  final String? shiftNames;

  /// 首次生效日（纯日期，`dateOnly` 口径）。这一天之前不产生任何发生日。
  final DateTime startDate;

  /// 「这次不要了」记到哪天为止（自 epoch 天数，与 `dayNumber` 同口径）。
  ///
  /// 没有它就会出现「删不掉」：在列表里删掉当前那条之后，生成器一看「没有未完成
  /// 的行、而这次的发生日还在今天之前」，下一次打开 App 又把它补出来。
  final int? skipThrough;

  /// 停用：不再生成、不再顺延、不再排提醒；**已经出现的那条留着**（那是用户还没
  /// 做的一件事，替他删掉他就再也看不见了）。
  final bool enabled;
  final DateTime createdAt;
  const RecurringSeriesRow(
      {required this.id,
      required this.title,
      this.timeMinute,
      this.advanceRemindMinutes,
      required this.alarmEnabled,
      required this.repeatType,
      required this.weekdays,
      required this.monthDays,
      this.shiftNames,
      required this.startDate,
      this.skipThrough,
      required this.enabled,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || timeMinute != null) {
      map['time_minute'] = Variable<int>(timeMinute);
    }
    if (!nullToAbsent || advanceRemindMinutes != null) {
      map['advance_remind_minutes'] = Variable<int>(advanceRemindMinutes);
    }
    map['alarm_enabled'] = Variable<bool>(alarmEnabled);
    map['repeat_type'] = Variable<int>(repeatType);
    map['weekdays'] = Variable<int>(weekdays);
    map['month_days'] = Variable<int>(monthDays);
    if (!nullToAbsent || shiftNames != null) {
      map['shift_names'] = Variable<String>(shiftNames);
    }
    map['start_date'] = Variable<DateTime>(startDate);
    if (!nullToAbsent || skipThrough != null) {
      map['skip_through'] = Variable<int>(skipThrough);
    }
    map['enabled'] = Variable<bool>(enabled);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  RecurringSeriesRowsCompanion toCompanion(bool nullToAbsent) {
    return RecurringSeriesRowsCompanion(
      id: Value(id),
      title: Value(title),
      timeMinute: timeMinute == null && nullToAbsent
          ? const Value.absent()
          : Value(timeMinute),
      advanceRemindMinutes: advanceRemindMinutes == null && nullToAbsent
          ? const Value.absent()
          : Value(advanceRemindMinutes),
      alarmEnabled: Value(alarmEnabled),
      repeatType: Value(repeatType),
      weekdays: Value(weekdays),
      monthDays: Value(monthDays),
      shiftNames: shiftNames == null && nullToAbsent
          ? const Value.absent()
          : Value(shiftNames),
      startDate: Value(startDate),
      skipThrough: skipThrough == null && nullToAbsent
          ? const Value.absent()
          : Value(skipThrough),
      enabled: Value(enabled),
      createdAt: Value(createdAt),
    );
  }

  factory RecurringSeriesRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecurringSeriesRow(
      id: serializer.fromJson<int>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      timeMinute: serializer.fromJson<int?>(json['timeMinute']),
      advanceRemindMinutes:
          serializer.fromJson<int?>(json['advanceRemindMinutes']),
      alarmEnabled: serializer.fromJson<bool>(json['alarmEnabled']),
      repeatType: serializer.fromJson<int>(json['repeatType']),
      weekdays: serializer.fromJson<int>(json['weekdays']),
      monthDays: serializer.fromJson<int>(json['monthDays']),
      shiftNames: serializer.fromJson<String?>(json['shiftNames']),
      startDate: serializer.fromJson<DateTime>(json['startDate']),
      skipThrough: serializer.fromJson<int?>(json['skipThrough']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'title': serializer.toJson<String>(title),
      'timeMinute': serializer.toJson<int?>(timeMinute),
      'advanceRemindMinutes': serializer.toJson<int?>(advanceRemindMinutes),
      'alarmEnabled': serializer.toJson<bool>(alarmEnabled),
      'repeatType': serializer.toJson<int>(repeatType),
      'weekdays': serializer.toJson<int>(weekdays),
      'monthDays': serializer.toJson<int>(monthDays),
      'shiftNames': serializer.toJson<String?>(shiftNames),
      'startDate': serializer.toJson<DateTime>(startDate),
      'skipThrough': serializer.toJson<int?>(skipThrough),
      'enabled': serializer.toJson<bool>(enabled),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  RecurringSeriesRow copyWith(
          {int? id,
          String? title,
          Value<int?> timeMinute = const Value.absent(),
          Value<int?> advanceRemindMinutes = const Value.absent(),
          bool? alarmEnabled,
          int? repeatType,
          int? weekdays,
          int? monthDays,
          Value<String?> shiftNames = const Value.absent(),
          DateTime? startDate,
          Value<int?> skipThrough = const Value.absent(),
          bool? enabled,
          DateTime? createdAt}) =>
      RecurringSeriesRow(
        id: id ?? this.id,
        title: title ?? this.title,
        timeMinute: timeMinute.present ? timeMinute.value : this.timeMinute,
        advanceRemindMinutes: advanceRemindMinutes.present
            ? advanceRemindMinutes.value
            : this.advanceRemindMinutes,
        alarmEnabled: alarmEnabled ?? this.alarmEnabled,
        repeatType: repeatType ?? this.repeatType,
        weekdays: weekdays ?? this.weekdays,
        monthDays: monthDays ?? this.monthDays,
        shiftNames: shiftNames.present ? shiftNames.value : this.shiftNames,
        startDate: startDate ?? this.startDate,
        skipThrough: skipThrough.present ? skipThrough.value : this.skipThrough,
        enabled: enabled ?? this.enabled,
        createdAt: createdAt ?? this.createdAt,
      );
  RecurringSeriesRow copyWithCompanion(RecurringSeriesRowsCompanion data) {
    return RecurringSeriesRow(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      timeMinute:
          data.timeMinute.present ? data.timeMinute.value : this.timeMinute,
      advanceRemindMinutes: data.advanceRemindMinutes.present
          ? data.advanceRemindMinutes.value
          : this.advanceRemindMinutes,
      alarmEnabled: data.alarmEnabled.present
          ? data.alarmEnabled.value
          : this.alarmEnabled,
      repeatType:
          data.repeatType.present ? data.repeatType.value : this.repeatType,
      weekdays: data.weekdays.present ? data.weekdays.value : this.weekdays,
      monthDays: data.monthDays.present ? data.monthDays.value : this.monthDays,
      shiftNames:
          data.shiftNames.present ? data.shiftNames.value : this.shiftNames,
      startDate: data.startDate.present ? data.startDate.value : this.startDate,
      skipThrough:
          data.skipThrough.present ? data.skipThrough.value : this.skipThrough,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecurringSeriesRow(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('timeMinute: $timeMinute, ')
          ..write('advanceRemindMinutes: $advanceRemindMinutes, ')
          ..write('alarmEnabled: $alarmEnabled, ')
          ..write('repeatType: $repeatType, ')
          ..write('weekdays: $weekdays, ')
          ..write('monthDays: $monthDays, ')
          ..write('shiftNames: $shiftNames, ')
          ..write('startDate: $startDate, ')
          ..write('skipThrough: $skipThrough, ')
          ..write('enabled: $enabled, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      title,
      timeMinute,
      advanceRemindMinutes,
      alarmEnabled,
      repeatType,
      weekdays,
      monthDays,
      shiftNames,
      startDate,
      skipThrough,
      enabled,
      createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecurringSeriesRow &&
          other.id == this.id &&
          other.title == this.title &&
          other.timeMinute == this.timeMinute &&
          other.advanceRemindMinutes == this.advanceRemindMinutes &&
          other.alarmEnabled == this.alarmEnabled &&
          other.repeatType == this.repeatType &&
          other.weekdays == this.weekdays &&
          other.monthDays == this.monthDays &&
          other.shiftNames == this.shiftNames &&
          other.startDate == this.startDate &&
          other.skipThrough == this.skipThrough &&
          other.enabled == this.enabled &&
          other.createdAt == this.createdAt);
}

class RecurringSeriesRowsCompanion extends UpdateCompanion<RecurringSeriesRow> {
  final Value<int> id;
  final Value<String> title;
  final Value<int?> timeMinute;
  final Value<int?> advanceRemindMinutes;
  final Value<bool> alarmEnabled;
  final Value<int> repeatType;
  final Value<int> weekdays;
  final Value<int> monthDays;
  final Value<String?> shiftNames;
  final Value<DateTime> startDate;
  final Value<int?> skipThrough;
  final Value<bool> enabled;
  final Value<DateTime> createdAt;
  const RecurringSeriesRowsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.timeMinute = const Value.absent(),
    this.advanceRemindMinutes = const Value.absent(),
    this.alarmEnabled = const Value.absent(),
    this.repeatType = const Value.absent(),
    this.weekdays = const Value.absent(),
    this.monthDays = const Value.absent(),
    this.shiftNames = const Value.absent(),
    this.startDate = const Value.absent(),
    this.skipThrough = const Value.absent(),
    this.enabled = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  RecurringSeriesRowsCompanion.insert({
    this.id = const Value.absent(),
    required String title,
    this.timeMinute = const Value.absent(),
    this.advanceRemindMinutes = const Value.absent(),
    this.alarmEnabled = const Value.absent(),
    this.repeatType = const Value.absent(),
    this.weekdays = const Value.absent(),
    this.monthDays = const Value.absent(),
    this.shiftNames = const Value.absent(),
    required DateTime startDate,
    this.skipThrough = const Value.absent(),
    this.enabled = const Value.absent(),
    required DateTime createdAt,
  })  : title = Value(title),
        startDate = Value(startDate),
        createdAt = Value(createdAt);
  static Insertable<RecurringSeriesRow> custom({
    Expression<int>? id,
    Expression<String>? title,
    Expression<int>? timeMinute,
    Expression<int>? advanceRemindMinutes,
    Expression<bool>? alarmEnabled,
    Expression<int>? repeatType,
    Expression<int>? weekdays,
    Expression<int>? monthDays,
    Expression<String>? shiftNames,
    Expression<DateTime>? startDate,
    Expression<int>? skipThrough,
    Expression<bool>? enabled,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (timeMinute != null) 'time_minute': timeMinute,
      if (advanceRemindMinutes != null)
        'advance_remind_minutes': advanceRemindMinutes,
      if (alarmEnabled != null) 'alarm_enabled': alarmEnabled,
      if (repeatType != null) 'repeat_type': repeatType,
      if (weekdays != null) 'weekdays': weekdays,
      if (monthDays != null) 'month_days': monthDays,
      if (shiftNames != null) 'shift_names': shiftNames,
      if (startDate != null) 'start_date': startDate,
      if (skipThrough != null) 'skip_through': skipThrough,
      if (enabled != null) 'enabled': enabled,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  RecurringSeriesRowsCompanion copyWith(
      {Value<int>? id,
      Value<String>? title,
      Value<int?>? timeMinute,
      Value<int?>? advanceRemindMinutes,
      Value<bool>? alarmEnabled,
      Value<int>? repeatType,
      Value<int>? weekdays,
      Value<int>? monthDays,
      Value<String?>? shiftNames,
      Value<DateTime>? startDate,
      Value<int?>? skipThrough,
      Value<bool>? enabled,
      Value<DateTime>? createdAt}) {
    return RecurringSeriesRowsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      timeMinute: timeMinute ?? this.timeMinute,
      advanceRemindMinutes: advanceRemindMinutes ?? this.advanceRemindMinutes,
      alarmEnabled: alarmEnabled ?? this.alarmEnabled,
      repeatType: repeatType ?? this.repeatType,
      weekdays: weekdays ?? this.weekdays,
      monthDays: monthDays ?? this.monthDays,
      shiftNames: shiftNames ?? this.shiftNames,
      startDate: startDate ?? this.startDate,
      skipThrough: skipThrough ?? this.skipThrough,
      enabled: enabled ?? this.enabled,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (timeMinute.present) {
      map['time_minute'] = Variable<int>(timeMinute.value);
    }
    if (advanceRemindMinutes.present) {
      map['advance_remind_minutes'] = Variable<int>(advanceRemindMinutes.value);
    }
    if (alarmEnabled.present) {
      map['alarm_enabled'] = Variable<bool>(alarmEnabled.value);
    }
    if (repeatType.present) {
      map['repeat_type'] = Variable<int>(repeatType.value);
    }
    if (weekdays.present) {
      map['weekdays'] = Variable<int>(weekdays.value);
    }
    if (monthDays.present) {
      map['month_days'] = Variable<int>(monthDays.value);
    }
    if (shiftNames.present) {
      map['shift_names'] = Variable<String>(shiftNames.value);
    }
    if (startDate.present) {
      map['start_date'] = Variable<DateTime>(startDate.value);
    }
    if (skipThrough.present) {
      map['skip_through'] = Variable<int>(skipThrough.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecurringSeriesRowsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('timeMinute: $timeMinute, ')
          ..write('advanceRemindMinutes: $advanceRemindMinutes, ')
          ..write('alarmEnabled: $alarmEnabled, ')
          ..write('repeatType: $repeatType, ')
          ..write('weekdays: $weekdays, ')
          ..write('monthDays: $monthDays, ')
          ..write('shiftNames: $shiftNames, ')
          ..write('startDate: $startDate, ')
          ..write('skipThrough: $skipThrough, ')
          ..write('enabled: $enabled, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $SalaryProcessesTable extends SalaryProcesses
    with TableInfo<$SalaryProcessesTable, SalaryProcessesData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SalaryProcessesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _unitPriceCentsMeta =
      const VerificationMeta('unitPriceCents');
  @override
  late final GeneratedColumn<int> unitPriceCents = GeneratedColumn<int>(
      'unit_price_cents', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _sortOrderMeta =
      const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
      'sort_order', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  @override
  List<GeneratedColumn> get $columns => [id, name, unitPriceCents, sortOrder];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'salary_processes';
  @override
  VerificationContext validateIntegrity(
      Insertable<SalaryProcessesData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('unit_price_cents')) {
      context.handle(
          _unitPriceCentsMeta,
          unitPriceCents.isAcceptableOrUnknown(
              data['unit_price_cents']!, _unitPriceCentsMeta));
    } else if (isInserting) {
      context.missing(_unitPriceCentsMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(_sortOrderMeta,
          sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SalaryProcessesData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SalaryProcessesData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      unitPriceCents: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}unit_price_cents'])!,
      sortOrder: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}sort_order'])!,
    );
  }

  @override
  $SalaryProcessesTable createAlias(String alias) {
    return $SalaryProcessesTable(attachedDatabase, alias);
  }
}

class SalaryProcessesData extends DataClass
    implements Insertable<SalaryProcessesData> {
  final int id;
  final String name;
  final int unitPriceCents;
  final int sortOrder;
  const SalaryProcessesData(
      {required this.id,
      required this.name,
      required this.unitPriceCents,
      required this.sortOrder});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['unit_price_cents'] = Variable<int>(unitPriceCents);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  SalaryProcessesCompanion toCompanion(bool nullToAbsent) {
    return SalaryProcessesCompanion(
      id: Value(id),
      name: Value(name),
      unitPriceCents: Value(unitPriceCents),
      sortOrder: Value(sortOrder),
    );
  }

  factory SalaryProcessesData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SalaryProcessesData(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      unitPriceCents: serializer.fromJson<int>(json['unitPriceCents']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'unitPriceCents': serializer.toJson<int>(unitPriceCents),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  SalaryProcessesData copyWith(
          {int? id, String? name, int? unitPriceCents, int? sortOrder}) =>
      SalaryProcessesData(
        id: id ?? this.id,
        name: name ?? this.name,
        unitPriceCents: unitPriceCents ?? this.unitPriceCents,
        sortOrder: sortOrder ?? this.sortOrder,
      );
  SalaryProcessesData copyWithCompanion(SalaryProcessesCompanion data) {
    return SalaryProcessesData(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      unitPriceCents: data.unitPriceCents.present
          ? data.unitPriceCents.value
          : this.unitPriceCents,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SalaryProcessesData(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('unitPriceCents: $unitPriceCents, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, unitPriceCents, sortOrder);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SalaryProcessesData &&
          other.id == this.id &&
          other.name == this.name &&
          other.unitPriceCents == this.unitPriceCents &&
          other.sortOrder == this.sortOrder);
}

class SalaryProcessesCompanion extends UpdateCompanion<SalaryProcessesData> {
  final Value<int> id;
  final Value<String> name;
  final Value<int> unitPriceCents;
  final Value<int> sortOrder;
  const SalaryProcessesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.unitPriceCents = const Value.absent(),
    this.sortOrder = const Value.absent(),
  });
  SalaryProcessesCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    required int unitPriceCents,
    this.sortOrder = const Value.absent(),
  })  : name = Value(name),
        unitPriceCents = Value(unitPriceCents);
  static Insertable<SalaryProcessesData> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<int>? unitPriceCents,
    Expression<int>? sortOrder,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (unitPriceCents != null) 'unit_price_cents': unitPriceCents,
      if (sortOrder != null) 'sort_order': sortOrder,
    });
  }

  SalaryProcessesCompanion copyWith(
      {Value<int>? id,
      Value<String>? name,
      Value<int>? unitPriceCents,
      Value<int>? sortOrder}) {
    return SalaryProcessesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      unitPriceCents: unitPriceCents ?? this.unitPriceCents,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (unitPriceCents.present) {
      map['unit_price_cents'] = Variable<int>(unitPriceCents.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SalaryProcessesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('unitPriceCents: $unitPriceCents, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }
}

class $SalaryPieceEntriesTable extends SalaryPieceEntries
    with TableInfo<$SalaryPieceEntriesTable, SalaryPieceEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SalaryPieceEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _processIdMeta =
      const VerificationMeta('processId');
  @override
  late final GeneratedColumn<int> processId = GeneratedColumn<int>(
      'process_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<int> day = GeneratedColumn<int>(
      'day', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _processNameMeta =
      const VerificationMeta('processName');
  @override
  late final GeneratedColumn<String> processName = GeneratedColumn<String>(
      'process_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _unitPriceCentsMeta =
      const VerificationMeta('unitPriceCents');
  @override
  late final GeneratedColumn<int> unitPriceCents = GeneratedColumn<int>(
      'unit_price_cents', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _countMeta = const VerificationMeta('count');
  @override
  late final GeneratedColumn<int> count = GeneratedColumn<int>(
      'count', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
      'note', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns =>
      [id, processId, day, processName, unitPriceCents, count, note];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'salary_piece_entries';
  @override
  VerificationContext validateIntegrity(Insertable<SalaryPieceEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('process_id')) {
      context.handle(_processIdMeta,
          processId.isAcceptableOrUnknown(data['process_id']!, _processIdMeta));
    }
    if (data.containsKey('day')) {
      context.handle(
          _dayMeta, day.isAcceptableOrUnknown(data['day']!, _dayMeta));
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('process_name')) {
      context.handle(
          _processNameMeta,
          processName.isAcceptableOrUnknown(
              data['process_name']!, _processNameMeta));
    } else if (isInserting) {
      context.missing(_processNameMeta);
    }
    if (data.containsKey('unit_price_cents')) {
      context.handle(
          _unitPriceCentsMeta,
          unitPriceCents.isAcceptableOrUnknown(
              data['unit_price_cents']!, _unitPriceCentsMeta));
    } else if (isInserting) {
      context.missing(_unitPriceCentsMeta);
    }
    if (data.containsKey('count')) {
      context.handle(
          _countMeta, count.isAcceptableOrUnknown(data['count']!, _countMeta));
    } else if (isInserting) {
      context.missing(_countMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
          _noteMeta, note.isAcceptableOrUnknown(data['note']!, _noteMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SalaryPieceEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SalaryPieceEntry(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      processId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}process_id']),
      day: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}day'])!,
      processName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}process_name'])!,
      unitPriceCents: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}unit_price_cents'])!,
      count: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}count'])!,
      note: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}note']),
    );
  }

  @override
  $SalaryPieceEntriesTable createAlias(String alias) {
    return $SalaryPieceEntriesTable(attachedDatabase, alias);
  }
}

class SalaryPieceEntry extends DataClass
    implements Insertable<SalaryPieceEntry> {
  final int id;
  final int? processId;
  final int day;
  final String processName;
  final int unitPriceCents;
  final int count;
  final String? note;
  const SalaryPieceEntry(
      {required this.id,
      this.processId,
      required this.day,
      required this.processName,
      required this.unitPriceCents,
      required this.count,
      this.note});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || processId != null) {
      map['process_id'] = Variable<int>(processId);
    }
    map['day'] = Variable<int>(day);
    map['process_name'] = Variable<String>(processName);
    map['unit_price_cents'] = Variable<int>(unitPriceCents);
    map['count'] = Variable<int>(count);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    return map;
  }

  SalaryPieceEntriesCompanion toCompanion(bool nullToAbsent) {
    return SalaryPieceEntriesCompanion(
      id: Value(id),
      processId: processId == null && nullToAbsent
          ? const Value.absent()
          : Value(processId),
      day: Value(day),
      processName: Value(processName),
      unitPriceCents: Value(unitPriceCents),
      count: Value(count),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
    );
  }

  factory SalaryPieceEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SalaryPieceEntry(
      id: serializer.fromJson<int>(json['id']),
      processId: serializer.fromJson<int?>(json['processId']),
      day: serializer.fromJson<int>(json['day']),
      processName: serializer.fromJson<String>(json['processName']),
      unitPriceCents: serializer.fromJson<int>(json['unitPriceCents']),
      count: serializer.fromJson<int>(json['count']),
      note: serializer.fromJson<String?>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'processId': serializer.toJson<int?>(processId),
      'day': serializer.toJson<int>(day),
      'processName': serializer.toJson<String>(processName),
      'unitPriceCents': serializer.toJson<int>(unitPriceCents),
      'count': serializer.toJson<int>(count),
      'note': serializer.toJson<String?>(note),
    };
  }

  SalaryPieceEntry copyWith(
          {int? id,
          Value<int?> processId = const Value.absent(),
          int? day,
          String? processName,
          int? unitPriceCents,
          int? count,
          Value<String?> note = const Value.absent()}) =>
      SalaryPieceEntry(
        id: id ?? this.id,
        processId: processId.present ? processId.value : this.processId,
        day: day ?? this.day,
        processName: processName ?? this.processName,
        unitPriceCents: unitPriceCents ?? this.unitPriceCents,
        count: count ?? this.count,
        note: note.present ? note.value : this.note,
      );
  SalaryPieceEntry copyWithCompanion(SalaryPieceEntriesCompanion data) {
    return SalaryPieceEntry(
      id: data.id.present ? data.id.value : this.id,
      processId: data.processId.present ? data.processId.value : this.processId,
      day: data.day.present ? data.day.value : this.day,
      processName:
          data.processName.present ? data.processName.value : this.processName,
      unitPriceCents: data.unitPriceCents.present
          ? data.unitPriceCents.value
          : this.unitPriceCents,
      count: data.count.present ? data.count.value : this.count,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SalaryPieceEntry(')
          ..write('id: $id, ')
          ..write('processId: $processId, ')
          ..write('day: $day, ')
          ..write('processName: $processName, ')
          ..write('unitPriceCents: $unitPriceCents, ')
          ..write('count: $count, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, processId, day, processName, unitPriceCents, count, note);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SalaryPieceEntry &&
          other.id == this.id &&
          other.processId == this.processId &&
          other.day == this.day &&
          other.processName == this.processName &&
          other.unitPriceCents == this.unitPriceCents &&
          other.count == this.count &&
          other.note == this.note);
}

class SalaryPieceEntriesCompanion extends UpdateCompanion<SalaryPieceEntry> {
  final Value<int> id;
  final Value<int?> processId;
  final Value<int> day;
  final Value<String> processName;
  final Value<int> unitPriceCents;
  final Value<int> count;
  final Value<String?> note;
  const SalaryPieceEntriesCompanion({
    this.id = const Value.absent(),
    this.processId = const Value.absent(),
    this.day = const Value.absent(),
    this.processName = const Value.absent(),
    this.unitPriceCents = const Value.absent(),
    this.count = const Value.absent(),
    this.note = const Value.absent(),
  });
  SalaryPieceEntriesCompanion.insert({
    this.id = const Value.absent(),
    this.processId = const Value.absent(),
    required int day,
    required String processName,
    required int unitPriceCents,
    required int count,
    this.note = const Value.absent(),
  })  : day = Value(day),
        processName = Value(processName),
        unitPriceCents = Value(unitPriceCents),
        count = Value(count);
  static Insertable<SalaryPieceEntry> custom({
    Expression<int>? id,
    Expression<int>? processId,
    Expression<int>? day,
    Expression<String>? processName,
    Expression<int>? unitPriceCents,
    Expression<int>? count,
    Expression<String>? note,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (processId != null) 'process_id': processId,
      if (day != null) 'day': day,
      if (processName != null) 'process_name': processName,
      if (unitPriceCents != null) 'unit_price_cents': unitPriceCents,
      if (count != null) 'count': count,
      if (note != null) 'note': note,
    });
  }

  SalaryPieceEntriesCompanion copyWith(
      {Value<int>? id,
      Value<int?>? processId,
      Value<int>? day,
      Value<String>? processName,
      Value<int>? unitPriceCents,
      Value<int>? count,
      Value<String?>? note}) {
    return SalaryPieceEntriesCompanion(
      id: id ?? this.id,
      processId: processId ?? this.processId,
      day: day ?? this.day,
      processName: processName ?? this.processName,
      unitPriceCents: unitPriceCents ?? this.unitPriceCents,
      count: count ?? this.count,
      note: note ?? this.note,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (processId.present) {
      map['process_id'] = Variable<int>(processId.value);
    }
    if (day.present) {
      map['day'] = Variable<int>(day.value);
    }
    if (processName.present) {
      map['process_name'] = Variable<String>(processName.value);
    }
    if (unitPriceCents.present) {
      map['unit_price_cents'] = Variable<int>(unitPriceCents.value);
    }
    if (count.present) {
      map['count'] = Variable<int>(count.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SalaryPieceEntriesCompanion(')
          ..write('id: $id, ')
          ..write('processId: $processId, ')
          ..write('day: $day, ')
          ..write('processName: $processName, ')
          ..write('unitPriceCents: $unitPriceCents, ')
          ..write('count: $count, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ShiftScheduleRowsTable shiftScheduleRows =
      $ShiftScheduleRowsTable(this);
  late final $ScheduleSpanRowsTable scheduleSpanRows =
      $ScheduleSpanRowsTable(this);
  late final $ScheduleOverlayRowsTable scheduleOverlayRows =
      $ScheduleOverlayRowsTable(this);
  late final $ShiftManualShiftRowsTable shiftManualShiftRows =
      $ShiftManualShiftRowsTable(this);
  late final $ShiftClassRowsTable shiftClassRows = $ShiftClassRowsTable(this);
  late final $ShiftCycleRowsTable shiftCycleRows = $ShiftCycleRowsTable(this);
  late final $ScheduleMonthSegmentRowsTable scheduleMonthSegmentRows =
      $ScheduleMonthSegmentRowsTable(this);
  late final $ShiftClassAlarmsTable shiftClassAlarms =
      $ShiftClassAlarmsTable(this);
  late final $ScheduleEventsTable scheduleEvents = $ScheduleEventsTable(this);
  late final $CustomAlarmsTable customAlarms = $CustomAlarmsTable(this);
  late final $ShiftAlarmOverridesTable shiftAlarmOverrides =
      $ShiftAlarmOverridesTable(this);
  late final $ShiftOverlayAlarmOverridesTable shiftOverlayAlarmOverrides =
      $ShiftOverlayAlarmOverridesTable(this);
  late final $ShiftDayOverridesTable shiftDayOverrides =
      $ShiftDayOverridesTable(this);
  late final $ShiftDayExtrasTable shiftDayExtras = $ShiftDayExtrasTable(this);
  late final $ShiftDayNotesTable shiftDayNotes = $ShiftDayNotesTable(this);
  late final $CustomTemplatesTable customTemplates =
      $CustomTemplatesTable(this);
  late final $RecurringSeriesRowsTable recurringSeriesRows =
      $RecurringSeriesRowsTable(this);
  late final $SalaryProcessesTable salaryProcesses =
      $SalaryProcessesTable(this);
  late final $SalaryPieceEntriesTable salaryPieceEntries =
      $SalaryPieceEntriesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        shiftScheduleRows,
        scheduleSpanRows,
        scheduleOverlayRows,
        shiftManualShiftRows,
        shiftClassRows,
        shiftCycleRows,
        scheduleMonthSegmentRows,
        shiftClassAlarms,
        scheduleEvents,
        customAlarms,
        shiftAlarmOverrides,
        shiftOverlayAlarmOverrides,
        shiftDayOverrides,
        shiftDayExtras,
        shiftDayNotes,
        customTemplates,
        recurringSeriesRows,
        salaryProcesses,
        salaryPieceEntries
      ];
}

typedef $$ShiftScheduleRowsTableCreateCompanionBuilder
    = ShiftScheduleRowsCompanion Function({
  Value<int> id,
  required String name,
  required DateTime anchorDate,
  Value<bool> isCurrent,
  Value<int> teamCount,
  Value<String> teamNames,
  Value<int> ourTeamIndex,
  Value<String> teamOffsets,
  Value<bool> monthly,
  Value<String> teamSegOffsets,
});
typedef $$ShiftScheduleRowsTableUpdateCompanionBuilder
    = ShiftScheduleRowsCompanion Function({
  Value<int> id,
  Value<String> name,
  Value<DateTime> anchorDate,
  Value<bool> isCurrent,
  Value<int> teamCount,
  Value<String> teamNames,
  Value<int> ourTeamIndex,
  Value<String> teamOffsets,
  Value<bool> monthly,
  Value<String> teamSegOffsets,
});

class $$ShiftScheduleRowsTableFilterComposer
    extends Composer<_$AppDatabase, $ShiftScheduleRowsTable> {
  $$ShiftScheduleRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get anchorDate => $composableBuilder(
      column: $table.anchorDate, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isCurrent => $composableBuilder(
      column: $table.isCurrent, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get teamCount => $composableBuilder(
      column: $table.teamCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get teamNames => $composableBuilder(
      column: $table.teamNames, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get ourTeamIndex => $composableBuilder(
      column: $table.ourTeamIndex, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get teamOffsets => $composableBuilder(
      column: $table.teamOffsets, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get monthly => $composableBuilder(
      column: $table.monthly, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get teamSegOffsets => $composableBuilder(
      column: $table.teamSegOffsets,
      builder: (column) => ColumnFilters(column));
}

class $$ShiftScheduleRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $ShiftScheduleRowsTable> {
  $$ShiftScheduleRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get anchorDate => $composableBuilder(
      column: $table.anchorDate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isCurrent => $composableBuilder(
      column: $table.isCurrent, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get teamCount => $composableBuilder(
      column: $table.teamCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get teamNames => $composableBuilder(
      column: $table.teamNames, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get ourTeamIndex => $composableBuilder(
      column: $table.ourTeamIndex,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get teamOffsets => $composableBuilder(
      column: $table.teamOffsets, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get monthly => $composableBuilder(
      column: $table.monthly, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get teamSegOffsets => $composableBuilder(
      column: $table.teamSegOffsets,
      builder: (column) => ColumnOrderings(column));
}

class $$ShiftScheduleRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ShiftScheduleRowsTable> {
  $$ShiftScheduleRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<DateTime> get anchorDate => $composableBuilder(
      column: $table.anchorDate, builder: (column) => column);

  GeneratedColumn<bool> get isCurrent =>
      $composableBuilder(column: $table.isCurrent, builder: (column) => column);

  GeneratedColumn<int> get teamCount =>
      $composableBuilder(column: $table.teamCount, builder: (column) => column);

  GeneratedColumn<String> get teamNames =>
      $composableBuilder(column: $table.teamNames, builder: (column) => column);

  GeneratedColumn<int> get ourTeamIndex => $composableBuilder(
      column: $table.ourTeamIndex, builder: (column) => column);

  GeneratedColumn<String> get teamOffsets => $composableBuilder(
      column: $table.teamOffsets, builder: (column) => column);

  GeneratedColumn<bool> get monthly =>
      $composableBuilder(column: $table.monthly, builder: (column) => column);

  GeneratedColumn<String> get teamSegOffsets => $composableBuilder(
      column: $table.teamSegOffsets, builder: (column) => column);
}

class $$ShiftScheduleRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ShiftScheduleRowsTable,
    ShiftScheduleRow,
    $$ShiftScheduleRowsTableFilterComposer,
    $$ShiftScheduleRowsTableOrderingComposer,
    $$ShiftScheduleRowsTableAnnotationComposer,
    $$ShiftScheduleRowsTableCreateCompanionBuilder,
    $$ShiftScheduleRowsTableUpdateCompanionBuilder,
    (
      ShiftScheduleRow,
      BaseReferences<_$AppDatabase, $ShiftScheduleRowsTable, ShiftScheduleRow>
    ),
    ShiftScheduleRow,
    PrefetchHooks Function()> {
  $$ShiftScheduleRowsTableTableManager(
      _$AppDatabase db, $ShiftScheduleRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ShiftScheduleRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ShiftScheduleRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ShiftScheduleRowsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<DateTime> anchorDate = const Value.absent(),
            Value<bool> isCurrent = const Value.absent(),
            Value<int> teamCount = const Value.absent(),
            Value<String> teamNames = const Value.absent(),
            Value<int> ourTeamIndex = const Value.absent(),
            Value<String> teamOffsets = const Value.absent(),
            Value<bool> monthly = const Value.absent(),
            Value<String> teamSegOffsets = const Value.absent(),
          }) =>
              ShiftScheduleRowsCompanion(
            id: id,
            name: name,
            anchorDate: anchorDate,
            isCurrent: isCurrent,
            teamCount: teamCount,
            teamNames: teamNames,
            ourTeamIndex: ourTeamIndex,
            teamOffsets: teamOffsets,
            monthly: monthly,
            teamSegOffsets: teamSegOffsets,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String name,
            required DateTime anchorDate,
            Value<bool> isCurrent = const Value.absent(),
            Value<int> teamCount = const Value.absent(),
            Value<String> teamNames = const Value.absent(),
            Value<int> ourTeamIndex = const Value.absent(),
            Value<String> teamOffsets = const Value.absent(),
            Value<bool> monthly = const Value.absent(),
            Value<String> teamSegOffsets = const Value.absent(),
          }) =>
              ShiftScheduleRowsCompanion.insert(
            id: id,
            name: name,
            anchorDate: anchorDate,
            isCurrent: isCurrent,
            teamCount: teamCount,
            teamNames: teamNames,
            ourTeamIndex: ourTeamIndex,
            teamOffsets: teamOffsets,
            monthly: monthly,
            teamSegOffsets: teamSegOffsets,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$ShiftScheduleRowsTable, ShiftScheduleRow>(
                        table),
                    BaseReferences<_$AppDatabase, $ShiftScheduleRowsTable,
                        ShiftScheduleRow>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ShiftScheduleRowsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $ShiftScheduleRowsTable,
    ShiftScheduleRow,
    $$ShiftScheduleRowsTableFilterComposer,
    $$ShiftScheduleRowsTableOrderingComposer,
    $$ShiftScheduleRowsTableAnnotationComposer,
    $$ShiftScheduleRowsTableCreateCompanionBuilder,
    $$ShiftScheduleRowsTableUpdateCompanionBuilder,
    (
      ShiftScheduleRow,
      BaseReferences<_$AppDatabase, $ShiftScheduleRowsTable, ShiftScheduleRow>
    ),
    ShiftScheduleRow,
    PrefetchHooks Function()>;
typedef $$ScheduleSpanRowsTableCreateCompanionBuilder
    = ScheduleSpanRowsCompanion Function({
  Value<int> id,
  required int scheduleId,
  Value<DateTime?> startDate,
  Value<DateTime?> endDate,
});
typedef $$ScheduleSpanRowsTableUpdateCompanionBuilder
    = ScheduleSpanRowsCompanion Function({
  Value<int> id,
  Value<int> scheduleId,
  Value<DateTime?> startDate,
  Value<DateTime?> endDate,
});

class $$ScheduleSpanRowsTableFilterComposer
    extends Composer<_$AppDatabase, $ScheduleSpanRowsTable> {
  $$ScheduleSpanRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get startDate => $composableBuilder(
      column: $table.startDate, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get endDate => $composableBuilder(
      column: $table.endDate, builder: (column) => ColumnFilters(column));
}

class $$ScheduleSpanRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $ScheduleSpanRowsTable> {
  $$ScheduleSpanRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get startDate => $composableBuilder(
      column: $table.startDate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get endDate => $composableBuilder(
      column: $table.endDate, builder: (column) => ColumnOrderings(column));
}

class $$ScheduleSpanRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ScheduleSpanRowsTable> {
  $$ScheduleSpanRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => column);

  GeneratedColumn<DateTime> get startDate =>
      $composableBuilder(column: $table.startDate, builder: (column) => column);

  GeneratedColumn<DateTime> get endDate =>
      $composableBuilder(column: $table.endDate, builder: (column) => column);
}

class $$ScheduleSpanRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ScheduleSpanRowsTable,
    ScheduleSpanRow,
    $$ScheduleSpanRowsTableFilterComposer,
    $$ScheduleSpanRowsTableOrderingComposer,
    $$ScheduleSpanRowsTableAnnotationComposer,
    $$ScheduleSpanRowsTableCreateCompanionBuilder,
    $$ScheduleSpanRowsTableUpdateCompanionBuilder,
    (
      ScheduleSpanRow,
      BaseReferences<_$AppDatabase, $ScheduleSpanRowsTable, ScheduleSpanRow>
    ),
    ScheduleSpanRow,
    PrefetchHooks Function()> {
  $$ScheduleSpanRowsTableTableManager(
      _$AppDatabase db, $ScheduleSpanRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ScheduleSpanRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ScheduleSpanRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ScheduleSpanRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> scheduleId = const Value.absent(),
            Value<DateTime?> startDate = const Value.absent(),
            Value<DateTime?> endDate = const Value.absent(),
          }) =>
              ScheduleSpanRowsCompanion(
            id: id,
            scheduleId: scheduleId,
            startDate: startDate,
            endDate: endDate,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int scheduleId,
            Value<DateTime?> startDate = const Value.absent(),
            Value<DateTime?> endDate = const Value.absent(),
          }) =>
              ScheduleSpanRowsCompanion.insert(
            id: id,
            scheduleId: scheduleId,
            startDate: startDate,
            endDate: endDate,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$ScheduleSpanRowsTable, ScheduleSpanRow>(table),
                    BaseReferences<_$AppDatabase, $ScheduleSpanRowsTable,
                        ScheduleSpanRow>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ScheduleSpanRowsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $ScheduleSpanRowsTable,
    ScheduleSpanRow,
    $$ScheduleSpanRowsTableFilterComposer,
    $$ScheduleSpanRowsTableOrderingComposer,
    $$ScheduleSpanRowsTableAnnotationComposer,
    $$ScheduleSpanRowsTableCreateCompanionBuilder,
    $$ScheduleSpanRowsTableUpdateCompanionBuilder,
    (
      ScheduleSpanRow,
      BaseReferences<_$AppDatabase, $ScheduleSpanRowsTable, ScheduleSpanRow>
    ),
    ScheduleSpanRow,
    PrefetchHooks Function()>;
typedef $$ScheduleOverlayRowsTableCreateCompanionBuilder
    = ScheduleOverlayRowsCompanion Function({
  Value<int> id,
  required int scheduleId,
  Value<String?> label,
  Value<int?> color,
  Value<int> sortOrder,
  Value<bool> enabled,
  Value<DateTime?> startDate,
  Value<DateTime?> endDate,
});
typedef $$ScheduleOverlayRowsTableUpdateCompanionBuilder
    = ScheduleOverlayRowsCompanion Function({
  Value<int> id,
  Value<int> scheduleId,
  Value<String?> label,
  Value<int?> color,
  Value<int> sortOrder,
  Value<bool> enabled,
  Value<DateTime?> startDate,
  Value<DateTime?> endDate,
});

class $$ScheduleOverlayRowsTableFilterComposer
    extends Composer<_$AppDatabase, $ScheduleOverlayRowsTable> {
  $$ScheduleOverlayRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get label => $composableBuilder(
      column: $table.label, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get color => $composableBuilder(
      column: $table.color, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder => $composableBuilder(
      column: $table.sortOrder, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get enabled => $composableBuilder(
      column: $table.enabled, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get startDate => $composableBuilder(
      column: $table.startDate, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get endDate => $composableBuilder(
      column: $table.endDate, builder: (column) => ColumnFilters(column));
}

class $$ScheduleOverlayRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $ScheduleOverlayRowsTable> {
  $$ScheduleOverlayRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get label => $composableBuilder(
      column: $table.label, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get color => $composableBuilder(
      column: $table.color, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder => $composableBuilder(
      column: $table.sortOrder, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get enabled => $composableBuilder(
      column: $table.enabled, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get startDate => $composableBuilder(
      column: $table.startDate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get endDate => $composableBuilder(
      column: $table.endDate, builder: (column) => ColumnOrderings(column));
}

class $$ScheduleOverlayRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ScheduleOverlayRowsTable> {
  $$ScheduleOverlayRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => column);

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<int> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<DateTime> get startDate =>
      $composableBuilder(column: $table.startDate, builder: (column) => column);

  GeneratedColumn<DateTime> get endDate =>
      $composableBuilder(column: $table.endDate, builder: (column) => column);
}

class $$ScheduleOverlayRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ScheduleOverlayRowsTable,
    ScheduleOverlayRow,
    $$ScheduleOverlayRowsTableFilterComposer,
    $$ScheduleOverlayRowsTableOrderingComposer,
    $$ScheduleOverlayRowsTableAnnotationComposer,
    $$ScheduleOverlayRowsTableCreateCompanionBuilder,
    $$ScheduleOverlayRowsTableUpdateCompanionBuilder,
    (
      ScheduleOverlayRow,
      BaseReferences<_$AppDatabase, $ScheduleOverlayRowsTable,
          ScheduleOverlayRow>
    ),
    ScheduleOverlayRow,
    PrefetchHooks Function()> {
  $$ScheduleOverlayRowsTableTableManager(
      _$AppDatabase db, $ScheduleOverlayRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ScheduleOverlayRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ScheduleOverlayRowsTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ScheduleOverlayRowsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> scheduleId = const Value.absent(),
            Value<String?> label = const Value.absent(),
            Value<int?> color = const Value.absent(),
            Value<int> sortOrder = const Value.absent(),
            Value<bool> enabled = const Value.absent(),
            Value<DateTime?> startDate = const Value.absent(),
            Value<DateTime?> endDate = const Value.absent(),
          }) =>
              ScheduleOverlayRowsCompanion(
            id: id,
            scheduleId: scheduleId,
            label: label,
            color: color,
            sortOrder: sortOrder,
            enabled: enabled,
            startDate: startDate,
            endDate: endDate,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int scheduleId,
            Value<String?> label = const Value.absent(),
            Value<int?> color = const Value.absent(),
            Value<int> sortOrder = const Value.absent(),
            Value<bool> enabled = const Value.absent(),
            Value<DateTime?> startDate = const Value.absent(),
            Value<DateTime?> endDate = const Value.absent(),
          }) =>
              ScheduleOverlayRowsCompanion.insert(
            id: id,
            scheduleId: scheduleId,
            label: label,
            color: color,
            sortOrder: sortOrder,
            enabled: enabled,
            startDate: startDate,
            endDate: endDate,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$ScheduleOverlayRowsTable, ScheduleOverlayRow>(
                        table),
                    BaseReferences<_$AppDatabase, $ScheduleOverlayRowsTable,
                        ScheduleOverlayRow>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ScheduleOverlayRowsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $ScheduleOverlayRowsTable,
    ScheduleOverlayRow,
    $$ScheduleOverlayRowsTableFilterComposer,
    $$ScheduleOverlayRowsTableOrderingComposer,
    $$ScheduleOverlayRowsTableAnnotationComposer,
    $$ScheduleOverlayRowsTableCreateCompanionBuilder,
    $$ScheduleOverlayRowsTableUpdateCompanionBuilder,
    (
      ScheduleOverlayRow,
      BaseReferences<_$AppDatabase, $ScheduleOverlayRowsTable,
          ScheduleOverlayRow>
    ),
    ScheduleOverlayRow,
    PrefetchHooks Function()>;
typedef $$ShiftManualShiftRowsTableCreateCompanionBuilder
    = ShiftManualShiftRowsCompanion Function({
  Value<int> day,
  required String name,
  Value<String?> abbr,
  required int startMinute,
  required int endMinute,
  Value<int> color,
  Value<bool> isNight,
  Value<bool> alarmStart,
  Value<bool> alarmEnd,
  Value<bool> alarmEnabled,
});
typedef $$ShiftManualShiftRowsTableUpdateCompanionBuilder
    = ShiftManualShiftRowsCompanion Function({
  Value<int> day,
  Value<String> name,
  Value<String?> abbr,
  Value<int> startMinute,
  Value<int> endMinute,
  Value<int> color,
  Value<bool> isNight,
  Value<bool> alarmStart,
  Value<bool> alarmEnd,
  Value<bool> alarmEnabled,
});

class $$ShiftManualShiftRowsTableFilterComposer
    extends Composer<_$AppDatabase, $ShiftManualShiftRowsTable> {
  $$ShiftManualShiftRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get day => $composableBuilder(
      column: $table.day, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get abbr => $composableBuilder(
      column: $table.abbr, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get startMinute => $composableBuilder(
      column: $table.startMinute, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get endMinute => $composableBuilder(
      column: $table.endMinute, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get color => $composableBuilder(
      column: $table.color, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isNight => $composableBuilder(
      column: $table.isNight, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get alarmStart => $composableBuilder(
      column: $table.alarmStart, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get alarmEnd => $composableBuilder(
      column: $table.alarmEnd, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get alarmEnabled => $composableBuilder(
      column: $table.alarmEnabled, builder: (column) => ColumnFilters(column));
}

class $$ShiftManualShiftRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $ShiftManualShiftRowsTable> {
  $$ShiftManualShiftRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get day => $composableBuilder(
      column: $table.day, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get abbr => $composableBuilder(
      column: $table.abbr, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get startMinute => $composableBuilder(
      column: $table.startMinute, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get endMinute => $composableBuilder(
      column: $table.endMinute, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get color => $composableBuilder(
      column: $table.color, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isNight => $composableBuilder(
      column: $table.isNight, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get alarmStart => $composableBuilder(
      column: $table.alarmStart, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get alarmEnd => $composableBuilder(
      column: $table.alarmEnd, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get alarmEnabled => $composableBuilder(
      column: $table.alarmEnabled,
      builder: (column) => ColumnOrderings(column));
}

class $$ShiftManualShiftRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ShiftManualShiftRowsTable> {
  $$ShiftManualShiftRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get abbr =>
      $composableBuilder(column: $table.abbr, builder: (column) => column);

  GeneratedColumn<int> get startMinute => $composableBuilder(
      column: $table.startMinute, builder: (column) => column);

  GeneratedColumn<int> get endMinute =>
      $composableBuilder(column: $table.endMinute, builder: (column) => column);

  GeneratedColumn<int> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<bool> get isNight =>
      $composableBuilder(column: $table.isNight, builder: (column) => column);

  GeneratedColumn<bool> get alarmStart => $composableBuilder(
      column: $table.alarmStart, builder: (column) => column);

  GeneratedColumn<bool> get alarmEnd =>
      $composableBuilder(column: $table.alarmEnd, builder: (column) => column);

  GeneratedColumn<bool> get alarmEnabled => $composableBuilder(
      column: $table.alarmEnabled, builder: (column) => column);
}

class $$ShiftManualShiftRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ShiftManualShiftRowsTable,
    ShiftManualShiftRow,
    $$ShiftManualShiftRowsTableFilterComposer,
    $$ShiftManualShiftRowsTableOrderingComposer,
    $$ShiftManualShiftRowsTableAnnotationComposer,
    $$ShiftManualShiftRowsTableCreateCompanionBuilder,
    $$ShiftManualShiftRowsTableUpdateCompanionBuilder,
    (
      ShiftManualShiftRow,
      BaseReferences<_$AppDatabase, $ShiftManualShiftRowsTable,
          ShiftManualShiftRow>
    ),
    ShiftManualShiftRow,
    PrefetchHooks Function()> {
  $$ShiftManualShiftRowsTableTableManager(
      _$AppDatabase db, $ShiftManualShiftRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ShiftManualShiftRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ShiftManualShiftRowsTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ShiftManualShiftRowsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> day = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String?> abbr = const Value.absent(),
            Value<int> startMinute = const Value.absent(),
            Value<int> endMinute = const Value.absent(),
            Value<int> color = const Value.absent(),
            Value<bool> isNight = const Value.absent(),
            Value<bool> alarmStart = const Value.absent(),
            Value<bool> alarmEnd = const Value.absent(),
            Value<bool> alarmEnabled = const Value.absent(),
          }) =>
              ShiftManualShiftRowsCompanion(
            day: day,
            name: name,
            abbr: abbr,
            startMinute: startMinute,
            endMinute: endMinute,
            color: color,
            isNight: isNight,
            alarmStart: alarmStart,
            alarmEnd: alarmEnd,
            alarmEnabled: alarmEnabled,
          ),
          createCompanionCallback: ({
            Value<int> day = const Value.absent(),
            required String name,
            Value<String?> abbr = const Value.absent(),
            required int startMinute,
            required int endMinute,
            Value<int> color = const Value.absent(),
            Value<bool> isNight = const Value.absent(),
            Value<bool> alarmStart = const Value.absent(),
            Value<bool> alarmEnd = const Value.absent(),
            Value<bool> alarmEnabled = const Value.absent(),
          }) =>
              ShiftManualShiftRowsCompanion.insert(
            day: day,
            name: name,
            abbr: abbr,
            startMinute: startMinute,
            endMinute: endMinute,
            color: color,
            isNight: isNight,
            alarmStart: alarmStart,
            alarmEnd: alarmEnd,
            alarmEnabled: alarmEnabled,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$ShiftManualShiftRowsTable,
                        ShiftManualShiftRow>(table),
                    BaseReferences<_$AppDatabase, $ShiftManualShiftRowsTable,
                        ShiftManualShiftRow>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ShiftManualShiftRowsTableProcessedTableManager
    = ProcessedTableManager<
        _$AppDatabase,
        $ShiftManualShiftRowsTable,
        ShiftManualShiftRow,
        $$ShiftManualShiftRowsTableFilterComposer,
        $$ShiftManualShiftRowsTableOrderingComposer,
        $$ShiftManualShiftRowsTableAnnotationComposer,
        $$ShiftManualShiftRowsTableCreateCompanionBuilder,
        $$ShiftManualShiftRowsTableUpdateCompanionBuilder,
        (
          ShiftManualShiftRow,
          BaseReferences<_$AppDatabase, $ShiftManualShiftRowsTable,
              ShiftManualShiftRow>
        ),
        ShiftManualShiftRow,
        PrefetchHooks Function()>;
typedef $$ShiftClassRowsTableCreateCompanionBuilder = ShiftClassRowsCompanion
    Function({
  Value<int> id,
  required int scheduleId,
  required int order,
  required String name,
  Value<String?> abbr,
  Value<int?> startMinute,
  Value<int?> endMinute,
  Value<bool> isRest,
  Value<bool> isNight,
  Value<int> color,
  Value<bool> alarmEnabled,
});
typedef $$ShiftClassRowsTableUpdateCompanionBuilder = ShiftClassRowsCompanion
    Function({
  Value<int> id,
  Value<int> scheduleId,
  Value<int> order,
  Value<String> name,
  Value<String?> abbr,
  Value<int?> startMinute,
  Value<int?> endMinute,
  Value<bool> isRest,
  Value<bool> isNight,
  Value<int> color,
  Value<bool> alarmEnabled,
});

class $$ShiftClassRowsTableFilterComposer
    extends Composer<_$AppDatabase, $ShiftClassRowsTable> {
  $$ShiftClassRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get order => $composableBuilder(
      column: $table.order, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get abbr => $composableBuilder(
      column: $table.abbr, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get startMinute => $composableBuilder(
      column: $table.startMinute, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get endMinute => $composableBuilder(
      column: $table.endMinute, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isRest => $composableBuilder(
      column: $table.isRest, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isNight => $composableBuilder(
      column: $table.isNight, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get color => $composableBuilder(
      column: $table.color, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get alarmEnabled => $composableBuilder(
      column: $table.alarmEnabled, builder: (column) => ColumnFilters(column));
}

class $$ShiftClassRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $ShiftClassRowsTable> {
  $$ShiftClassRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get order => $composableBuilder(
      column: $table.order, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get abbr => $composableBuilder(
      column: $table.abbr, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get startMinute => $composableBuilder(
      column: $table.startMinute, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get endMinute => $composableBuilder(
      column: $table.endMinute, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isRest => $composableBuilder(
      column: $table.isRest, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isNight => $composableBuilder(
      column: $table.isNight, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get color => $composableBuilder(
      column: $table.color, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get alarmEnabled => $composableBuilder(
      column: $table.alarmEnabled,
      builder: (column) => ColumnOrderings(column));
}

class $$ShiftClassRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ShiftClassRowsTable> {
  $$ShiftClassRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => column);

  GeneratedColumn<int> get order =>
      $composableBuilder(column: $table.order, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get abbr =>
      $composableBuilder(column: $table.abbr, builder: (column) => column);

  GeneratedColumn<int> get startMinute => $composableBuilder(
      column: $table.startMinute, builder: (column) => column);

  GeneratedColumn<int> get endMinute =>
      $composableBuilder(column: $table.endMinute, builder: (column) => column);

  GeneratedColumn<bool> get isRest =>
      $composableBuilder(column: $table.isRest, builder: (column) => column);

  GeneratedColumn<bool> get isNight =>
      $composableBuilder(column: $table.isNight, builder: (column) => column);

  GeneratedColumn<int> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<bool> get alarmEnabled => $composableBuilder(
      column: $table.alarmEnabled, builder: (column) => column);
}

class $$ShiftClassRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ShiftClassRowsTable,
    ShiftClassRow,
    $$ShiftClassRowsTableFilterComposer,
    $$ShiftClassRowsTableOrderingComposer,
    $$ShiftClassRowsTableAnnotationComposer,
    $$ShiftClassRowsTableCreateCompanionBuilder,
    $$ShiftClassRowsTableUpdateCompanionBuilder,
    (
      ShiftClassRow,
      BaseReferences<_$AppDatabase, $ShiftClassRowsTable, ShiftClassRow>
    ),
    ShiftClassRow,
    PrefetchHooks Function()> {
  $$ShiftClassRowsTableTableManager(
      _$AppDatabase db, $ShiftClassRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ShiftClassRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ShiftClassRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ShiftClassRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> scheduleId = const Value.absent(),
            Value<int> order = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String?> abbr = const Value.absent(),
            Value<int?> startMinute = const Value.absent(),
            Value<int?> endMinute = const Value.absent(),
            Value<bool> isRest = const Value.absent(),
            Value<bool> isNight = const Value.absent(),
            Value<int> color = const Value.absent(),
            Value<bool> alarmEnabled = const Value.absent(),
          }) =>
              ShiftClassRowsCompanion(
            id: id,
            scheduleId: scheduleId,
            order: order,
            name: name,
            abbr: abbr,
            startMinute: startMinute,
            endMinute: endMinute,
            isRest: isRest,
            isNight: isNight,
            color: color,
            alarmEnabled: alarmEnabled,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int scheduleId,
            required int order,
            required String name,
            Value<String?> abbr = const Value.absent(),
            Value<int?> startMinute = const Value.absent(),
            Value<int?> endMinute = const Value.absent(),
            Value<bool> isRest = const Value.absent(),
            Value<bool> isNight = const Value.absent(),
            Value<int> color = const Value.absent(),
            Value<bool> alarmEnabled = const Value.absent(),
          }) =>
              ShiftClassRowsCompanion.insert(
            id: id,
            scheduleId: scheduleId,
            order: order,
            name: name,
            abbr: abbr,
            startMinute: startMinute,
            endMinute: endMinute,
            isRest: isRest,
            isNight: isNight,
            color: color,
            alarmEnabled: alarmEnabled,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$ShiftClassRowsTable, ShiftClassRow>(table),
                    BaseReferences<_$AppDatabase, $ShiftClassRowsTable,
                        ShiftClassRow>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ShiftClassRowsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $ShiftClassRowsTable,
    ShiftClassRow,
    $$ShiftClassRowsTableFilterComposer,
    $$ShiftClassRowsTableOrderingComposer,
    $$ShiftClassRowsTableAnnotationComposer,
    $$ShiftClassRowsTableCreateCompanionBuilder,
    $$ShiftClassRowsTableUpdateCompanionBuilder,
    (
      ShiftClassRow,
      BaseReferences<_$AppDatabase, $ShiftClassRowsTable, ShiftClassRow>
    ),
    ShiftClassRow,
    PrefetchHooks Function()>;
typedef $$ShiftCycleRowsTableCreateCompanionBuilder = ShiftCycleRowsCompanion
    Function({
  Value<int> id,
  required int scheduleId,
  required int order,
  required int classId,
});
typedef $$ShiftCycleRowsTableUpdateCompanionBuilder = ShiftCycleRowsCompanion
    Function({
  Value<int> id,
  Value<int> scheduleId,
  Value<int> order,
  Value<int> classId,
});

class $$ShiftCycleRowsTableFilterComposer
    extends Composer<_$AppDatabase, $ShiftCycleRowsTable> {
  $$ShiftCycleRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get order => $composableBuilder(
      column: $table.order, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get classId => $composableBuilder(
      column: $table.classId, builder: (column) => ColumnFilters(column));
}

class $$ShiftCycleRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $ShiftCycleRowsTable> {
  $$ShiftCycleRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get order => $composableBuilder(
      column: $table.order, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get classId => $composableBuilder(
      column: $table.classId, builder: (column) => ColumnOrderings(column));
}

class $$ShiftCycleRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ShiftCycleRowsTable> {
  $$ShiftCycleRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => column);

  GeneratedColumn<int> get order =>
      $composableBuilder(column: $table.order, builder: (column) => column);

  GeneratedColumn<int> get classId =>
      $composableBuilder(column: $table.classId, builder: (column) => column);
}

class $$ShiftCycleRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ShiftCycleRowsTable,
    ShiftCycleRow,
    $$ShiftCycleRowsTableFilterComposer,
    $$ShiftCycleRowsTableOrderingComposer,
    $$ShiftCycleRowsTableAnnotationComposer,
    $$ShiftCycleRowsTableCreateCompanionBuilder,
    $$ShiftCycleRowsTableUpdateCompanionBuilder,
    (
      ShiftCycleRow,
      BaseReferences<_$AppDatabase, $ShiftCycleRowsTable, ShiftCycleRow>
    ),
    ShiftCycleRow,
    PrefetchHooks Function()> {
  $$ShiftCycleRowsTableTableManager(
      _$AppDatabase db, $ShiftCycleRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ShiftCycleRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ShiftCycleRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ShiftCycleRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> scheduleId = const Value.absent(),
            Value<int> order = const Value.absent(),
            Value<int> classId = const Value.absent(),
          }) =>
              ShiftCycleRowsCompanion(
            id: id,
            scheduleId: scheduleId,
            order: order,
            classId: classId,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int scheduleId,
            required int order,
            required int classId,
          }) =>
              ShiftCycleRowsCompanion.insert(
            id: id,
            scheduleId: scheduleId,
            order: order,
            classId: classId,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$ShiftCycleRowsTable, ShiftCycleRow>(table),
                    BaseReferences<_$AppDatabase, $ShiftCycleRowsTable,
                        ShiftCycleRow>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ShiftCycleRowsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $ShiftCycleRowsTable,
    ShiftCycleRow,
    $$ShiftCycleRowsTableFilterComposer,
    $$ShiftCycleRowsTableOrderingComposer,
    $$ShiftCycleRowsTableAnnotationComposer,
    $$ShiftCycleRowsTableCreateCompanionBuilder,
    $$ShiftCycleRowsTableUpdateCompanionBuilder,
    (
      ShiftCycleRow,
      BaseReferences<_$AppDatabase, $ShiftCycleRowsTable, ShiftCycleRow>
    ),
    ShiftCycleRow,
    PrefetchHooks Function()>;
typedef $$ScheduleMonthSegmentRowsTableCreateCompanionBuilder
    = ScheduleMonthSegmentRowsCompanion Function({
  Value<int> id,
  required int scheduleId,
  required int order,
  required int startDay,
  required int classId,
});
typedef $$ScheduleMonthSegmentRowsTableUpdateCompanionBuilder
    = ScheduleMonthSegmentRowsCompanion Function({
  Value<int> id,
  Value<int> scheduleId,
  Value<int> order,
  Value<int> startDay,
  Value<int> classId,
});

class $$ScheduleMonthSegmentRowsTableFilterComposer
    extends Composer<_$AppDatabase, $ScheduleMonthSegmentRowsTable> {
  $$ScheduleMonthSegmentRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get order => $composableBuilder(
      column: $table.order, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get startDay => $composableBuilder(
      column: $table.startDay, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get classId => $composableBuilder(
      column: $table.classId, builder: (column) => ColumnFilters(column));
}

class $$ScheduleMonthSegmentRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $ScheduleMonthSegmentRowsTable> {
  $$ScheduleMonthSegmentRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get order => $composableBuilder(
      column: $table.order, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get startDay => $composableBuilder(
      column: $table.startDay, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get classId => $composableBuilder(
      column: $table.classId, builder: (column) => ColumnOrderings(column));
}

class $$ScheduleMonthSegmentRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ScheduleMonthSegmentRowsTable> {
  $$ScheduleMonthSegmentRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => column);

  GeneratedColumn<int> get order =>
      $composableBuilder(column: $table.order, builder: (column) => column);

  GeneratedColumn<int> get startDay =>
      $composableBuilder(column: $table.startDay, builder: (column) => column);

  GeneratedColumn<int> get classId =>
      $composableBuilder(column: $table.classId, builder: (column) => column);
}

class $$ScheduleMonthSegmentRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ScheduleMonthSegmentRowsTable,
    ScheduleMonthSegmentRow,
    $$ScheduleMonthSegmentRowsTableFilterComposer,
    $$ScheduleMonthSegmentRowsTableOrderingComposer,
    $$ScheduleMonthSegmentRowsTableAnnotationComposer,
    $$ScheduleMonthSegmentRowsTableCreateCompanionBuilder,
    $$ScheduleMonthSegmentRowsTableUpdateCompanionBuilder,
    (
      ScheduleMonthSegmentRow,
      BaseReferences<_$AppDatabase, $ScheduleMonthSegmentRowsTable,
          ScheduleMonthSegmentRow>
    ),
    ScheduleMonthSegmentRow,
    PrefetchHooks Function()> {
  $$ScheduleMonthSegmentRowsTableTableManager(
      _$AppDatabase db, $ScheduleMonthSegmentRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ScheduleMonthSegmentRowsTableFilterComposer(
                  $db: db, $table: table),
          createOrderingComposer: () =>
              $$ScheduleMonthSegmentRowsTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ScheduleMonthSegmentRowsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> scheduleId = const Value.absent(),
            Value<int> order = const Value.absent(),
            Value<int> startDay = const Value.absent(),
            Value<int> classId = const Value.absent(),
          }) =>
              ScheduleMonthSegmentRowsCompanion(
            id: id,
            scheduleId: scheduleId,
            order: order,
            startDay: startDay,
            classId: classId,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int scheduleId,
            required int order,
            required int startDay,
            required int classId,
          }) =>
              ScheduleMonthSegmentRowsCompanion.insert(
            id: id,
            scheduleId: scheduleId,
            order: order,
            startDay: startDay,
            classId: classId,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$ScheduleMonthSegmentRowsTable,
                        ScheduleMonthSegmentRow>(table),
                    BaseReferences<
                        _$AppDatabase,
                        $ScheduleMonthSegmentRowsTable,
                        ScheduleMonthSegmentRow>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ScheduleMonthSegmentRowsTableProcessedTableManager
    = ProcessedTableManager<
        _$AppDatabase,
        $ScheduleMonthSegmentRowsTable,
        ScheduleMonthSegmentRow,
        $$ScheduleMonthSegmentRowsTableFilterComposer,
        $$ScheduleMonthSegmentRowsTableOrderingComposer,
        $$ScheduleMonthSegmentRowsTableAnnotationComposer,
        $$ScheduleMonthSegmentRowsTableCreateCompanionBuilder,
        $$ScheduleMonthSegmentRowsTableUpdateCompanionBuilder,
        (
          ScheduleMonthSegmentRow,
          BaseReferences<_$AppDatabase, $ScheduleMonthSegmentRowsTable,
              ScheduleMonthSegmentRow>
        ),
        ScheduleMonthSegmentRow,
        PrefetchHooks Function()>;
typedef $$ShiftClassAlarmsTableCreateCompanionBuilder
    = ShiftClassAlarmsCompanion Function({
  required int classId,
  required int order,
  required int minute,
  Value<String?> label,
  Value<int> anchor,
  Value<int> rowid,
});
typedef $$ShiftClassAlarmsTableUpdateCompanionBuilder
    = ShiftClassAlarmsCompanion Function({
  Value<int> classId,
  Value<int> order,
  Value<int> minute,
  Value<String?> label,
  Value<int> anchor,
  Value<int> rowid,
});

class $$ShiftClassAlarmsTableFilterComposer
    extends Composer<_$AppDatabase, $ShiftClassAlarmsTable> {
  $$ShiftClassAlarmsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get classId => $composableBuilder(
      column: $table.classId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get order => $composableBuilder(
      column: $table.order, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get minute => $composableBuilder(
      column: $table.minute, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get label => $composableBuilder(
      column: $table.label, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get anchor => $composableBuilder(
      column: $table.anchor, builder: (column) => ColumnFilters(column));
}

class $$ShiftClassAlarmsTableOrderingComposer
    extends Composer<_$AppDatabase, $ShiftClassAlarmsTable> {
  $$ShiftClassAlarmsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get classId => $composableBuilder(
      column: $table.classId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get order => $composableBuilder(
      column: $table.order, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get minute => $composableBuilder(
      column: $table.minute, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get label => $composableBuilder(
      column: $table.label, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get anchor => $composableBuilder(
      column: $table.anchor, builder: (column) => ColumnOrderings(column));
}

class $$ShiftClassAlarmsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ShiftClassAlarmsTable> {
  $$ShiftClassAlarmsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get classId =>
      $composableBuilder(column: $table.classId, builder: (column) => column);

  GeneratedColumn<int> get order =>
      $composableBuilder(column: $table.order, builder: (column) => column);

  GeneratedColumn<int> get minute =>
      $composableBuilder(column: $table.minute, builder: (column) => column);

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<int> get anchor =>
      $composableBuilder(column: $table.anchor, builder: (column) => column);
}

class $$ShiftClassAlarmsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ShiftClassAlarmsTable,
    ShiftClassAlarm,
    $$ShiftClassAlarmsTableFilterComposer,
    $$ShiftClassAlarmsTableOrderingComposer,
    $$ShiftClassAlarmsTableAnnotationComposer,
    $$ShiftClassAlarmsTableCreateCompanionBuilder,
    $$ShiftClassAlarmsTableUpdateCompanionBuilder,
    (
      ShiftClassAlarm,
      BaseReferences<_$AppDatabase, $ShiftClassAlarmsTable, ShiftClassAlarm>
    ),
    ShiftClassAlarm,
    PrefetchHooks Function()> {
  $$ShiftClassAlarmsTableTableManager(
      _$AppDatabase db, $ShiftClassAlarmsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ShiftClassAlarmsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ShiftClassAlarmsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ShiftClassAlarmsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> classId = const Value.absent(),
            Value<int> order = const Value.absent(),
            Value<int> minute = const Value.absent(),
            Value<String?> label = const Value.absent(),
            Value<int> anchor = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ShiftClassAlarmsCompanion(
            classId: classId,
            order: order,
            minute: minute,
            label: label,
            anchor: anchor,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required int classId,
            required int order,
            required int minute,
            Value<String?> label = const Value.absent(),
            Value<int> anchor = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ShiftClassAlarmsCompanion.insert(
            classId: classId,
            order: order,
            minute: minute,
            label: label,
            anchor: anchor,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$ShiftClassAlarmsTable, ShiftClassAlarm>(table),
                    BaseReferences<_$AppDatabase, $ShiftClassAlarmsTable,
                        ShiftClassAlarm>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ShiftClassAlarmsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $ShiftClassAlarmsTable,
    ShiftClassAlarm,
    $$ShiftClassAlarmsTableFilterComposer,
    $$ShiftClassAlarmsTableOrderingComposer,
    $$ShiftClassAlarmsTableAnnotationComposer,
    $$ShiftClassAlarmsTableCreateCompanionBuilder,
    $$ShiftClassAlarmsTableUpdateCompanionBuilder,
    (
      ShiftClassAlarm,
      BaseReferences<_$AppDatabase, $ShiftClassAlarmsTable, ShiftClassAlarm>
    ),
    ShiftClassAlarm,
    PrefetchHooks Function()>;
typedef $$ScheduleEventsTableCreateCompanionBuilder = ScheduleEventsCompanion
    Function({
  Value<int> id,
  required String title,
  required DateTime date,
  Value<int?> timeMinute,
  Value<int?> advanceRemindMinutes,
  Value<bool> isCompleted,
  Value<bool> alarmEnabled,
  Value<int?> seriesId,
  required DateTime createdAt,
});
typedef $$ScheduleEventsTableUpdateCompanionBuilder = ScheduleEventsCompanion
    Function({
  Value<int> id,
  Value<String> title,
  Value<DateTime> date,
  Value<int?> timeMinute,
  Value<int?> advanceRemindMinutes,
  Value<bool> isCompleted,
  Value<bool> alarmEnabled,
  Value<int?> seriesId,
  Value<DateTime> createdAt,
});

class $$ScheduleEventsTableFilterComposer
    extends Composer<_$AppDatabase, $ScheduleEventsTable> {
  $$ScheduleEventsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get date => $composableBuilder(
      column: $table.date, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get timeMinute => $composableBuilder(
      column: $table.timeMinute, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get advanceRemindMinutes => $composableBuilder(
      column: $table.advanceRemindMinutes,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isCompleted => $composableBuilder(
      column: $table.isCompleted, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get alarmEnabled => $composableBuilder(
      column: $table.alarmEnabled, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get seriesId => $composableBuilder(
      column: $table.seriesId, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$ScheduleEventsTableOrderingComposer
    extends Composer<_$AppDatabase, $ScheduleEventsTable> {
  $$ScheduleEventsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get date => $composableBuilder(
      column: $table.date, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get timeMinute => $composableBuilder(
      column: $table.timeMinute, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get advanceRemindMinutes => $composableBuilder(
      column: $table.advanceRemindMinutes,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isCompleted => $composableBuilder(
      column: $table.isCompleted, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get alarmEnabled => $composableBuilder(
      column: $table.alarmEnabled,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get seriesId => $composableBuilder(
      column: $table.seriesId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$ScheduleEventsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ScheduleEventsTable> {
  $$ScheduleEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<DateTime> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<int> get timeMinute => $composableBuilder(
      column: $table.timeMinute, builder: (column) => column);

  GeneratedColumn<int> get advanceRemindMinutes => $composableBuilder(
      column: $table.advanceRemindMinutes, builder: (column) => column);

  GeneratedColumn<bool> get isCompleted => $composableBuilder(
      column: $table.isCompleted, builder: (column) => column);

  GeneratedColumn<bool> get alarmEnabled => $composableBuilder(
      column: $table.alarmEnabled, builder: (column) => column);

  GeneratedColumn<int> get seriesId =>
      $composableBuilder(column: $table.seriesId, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$ScheduleEventsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ScheduleEventsTable,
    ScheduleEvent,
    $$ScheduleEventsTableFilterComposer,
    $$ScheduleEventsTableOrderingComposer,
    $$ScheduleEventsTableAnnotationComposer,
    $$ScheduleEventsTableCreateCompanionBuilder,
    $$ScheduleEventsTableUpdateCompanionBuilder,
    (
      ScheduleEvent,
      BaseReferences<_$AppDatabase, $ScheduleEventsTable, ScheduleEvent>
    ),
    ScheduleEvent,
    PrefetchHooks Function()> {
  $$ScheduleEventsTableTableManager(
      _$AppDatabase db, $ScheduleEventsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ScheduleEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ScheduleEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ScheduleEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<DateTime> date = const Value.absent(),
            Value<int?> timeMinute = const Value.absent(),
            Value<int?> advanceRemindMinutes = const Value.absent(),
            Value<bool> isCompleted = const Value.absent(),
            Value<bool> alarmEnabled = const Value.absent(),
            Value<int?> seriesId = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
          }) =>
              ScheduleEventsCompanion(
            id: id,
            title: title,
            date: date,
            timeMinute: timeMinute,
            advanceRemindMinutes: advanceRemindMinutes,
            isCompleted: isCompleted,
            alarmEnabled: alarmEnabled,
            seriesId: seriesId,
            createdAt: createdAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String title,
            required DateTime date,
            Value<int?> timeMinute = const Value.absent(),
            Value<int?> advanceRemindMinutes = const Value.absent(),
            Value<bool> isCompleted = const Value.absent(),
            Value<bool> alarmEnabled = const Value.absent(),
            Value<int?> seriesId = const Value.absent(),
            required DateTime createdAt,
          }) =>
              ScheduleEventsCompanion.insert(
            id: id,
            title: title,
            date: date,
            timeMinute: timeMinute,
            advanceRemindMinutes: advanceRemindMinutes,
            isCompleted: isCompleted,
            alarmEnabled: alarmEnabled,
            seriesId: seriesId,
            createdAt: createdAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$ScheduleEventsTable, ScheduleEvent>(table),
                    BaseReferences<_$AppDatabase, $ScheduleEventsTable,
                        ScheduleEvent>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ScheduleEventsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $ScheduleEventsTable,
    ScheduleEvent,
    $$ScheduleEventsTableFilterComposer,
    $$ScheduleEventsTableOrderingComposer,
    $$ScheduleEventsTableAnnotationComposer,
    $$ScheduleEventsTableCreateCompanionBuilder,
    $$ScheduleEventsTableUpdateCompanionBuilder,
    (
      ScheduleEvent,
      BaseReferences<_$AppDatabase, $ScheduleEventsTable, ScheduleEvent>
    ),
    ScheduleEvent,
    PrefetchHooks Function()>;
typedef $$CustomAlarmsTableCreateCompanionBuilder = CustomAlarmsCompanion
    Function({
  Value<int> id,
  required int hour,
  required int minute,
  Value<int> repeatType,
  Value<DateTime?> onceDate,
  Value<int> weekdays,
  Value<String> title,
  Value<String?> shiftNames,
  Value<bool> enabled,
});
typedef $$CustomAlarmsTableUpdateCompanionBuilder = CustomAlarmsCompanion
    Function({
  Value<int> id,
  Value<int> hour,
  Value<int> minute,
  Value<int> repeatType,
  Value<DateTime?> onceDate,
  Value<int> weekdays,
  Value<String> title,
  Value<String?> shiftNames,
  Value<bool> enabled,
});

class $$CustomAlarmsTableFilterComposer
    extends Composer<_$AppDatabase, $CustomAlarmsTable> {
  $$CustomAlarmsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get hour => $composableBuilder(
      column: $table.hour, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get minute => $composableBuilder(
      column: $table.minute, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get repeatType => $composableBuilder(
      column: $table.repeatType, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get onceDate => $composableBuilder(
      column: $table.onceDate, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get weekdays => $composableBuilder(
      column: $table.weekdays, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get shiftNames => $composableBuilder(
      column: $table.shiftNames, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get enabled => $composableBuilder(
      column: $table.enabled, builder: (column) => ColumnFilters(column));
}

class $$CustomAlarmsTableOrderingComposer
    extends Composer<_$AppDatabase, $CustomAlarmsTable> {
  $$CustomAlarmsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get hour => $composableBuilder(
      column: $table.hour, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get minute => $composableBuilder(
      column: $table.minute, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get repeatType => $composableBuilder(
      column: $table.repeatType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get onceDate => $composableBuilder(
      column: $table.onceDate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get weekdays => $composableBuilder(
      column: $table.weekdays, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get shiftNames => $composableBuilder(
      column: $table.shiftNames, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get enabled => $composableBuilder(
      column: $table.enabled, builder: (column) => ColumnOrderings(column));
}

class $$CustomAlarmsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CustomAlarmsTable> {
  $$CustomAlarmsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get hour =>
      $composableBuilder(column: $table.hour, builder: (column) => column);

  GeneratedColumn<int> get minute =>
      $composableBuilder(column: $table.minute, builder: (column) => column);

  GeneratedColumn<int> get repeatType => $composableBuilder(
      column: $table.repeatType, builder: (column) => column);

  GeneratedColumn<DateTime> get onceDate =>
      $composableBuilder(column: $table.onceDate, builder: (column) => column);

  GeneratedColumn<int> get weekdays =>
      $composableBuilder(column: $table.weekdays, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get shiftNames => $composableBuilder(
      column: $table.shiftNames, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);
}

class $$CustomAlarmsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $CustomAlarmsTable,
    CustomAlarm,
    $$CustomAlarmsTableFilterComposer,
    $$CustomAlarmsTableOrderingComposer,
    $$CustomAlarmsTableAnnotationComposer,
    $$CustomAlarmsTableCreateCompanionBuilder,
    $$CustomAlarmsTableUpdateCompanionBuilder,
    (
      CustomAlarm,
      BaseReferences<_$AppDatabase, $CustomAlarmsTable, CustomAlarm>
    ),
    CustomAlarm,
    PrefetchHooks Function()> {
  $$CustomAlarmsTableTableManager(_$AppDatabase db, $CustomAlarmsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CustomAlarmsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CustomAlarmsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CustomAlarmsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> hour = const Value.absent(),
            Value<int> minute = const Value.absent(),
            Value<int> repeatType = const Value.absent(),
            Value<DateTime?> onceDate = const Value.absent(),
            Value<int> weekdays = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<String?> shiftNames = const Value.absent(),
            Value<bool> enabled = const Value.absent(),
          }) =>
              CustomAlarmsCompanion(
            id: id,
            hour: hour,
            minute: minute,
            repeatType: repeatType,
            onceDate: onceDate,
            weekdays: weekdays,
            title: title,
            shiftNames: shiftNames,
            enabled: enabled,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int hour,
            required int minute,
            Value<int> repeatType = const Value.absent(),
            Value<DateTime?> onceDate = const Value.absent(),
            Value<int> weekdays = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<String?> shiftNames = const Value.absent(),
            Value<bool> enabled = const Value.absent(),
          }) =>
              CustomAlarmsCompanion.insert(
            id: id,
            hour: hour,
            minute: minute,
            repeatType: repeatType,
            onceDate: onceDate,
            weekdays: weekdays,
            title: title,
            shiftNames: shiftNames,
            enabled: enabled,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$CustomAlarmsTable, CustomAlarm>(table),
                    BaseReferences<_$AppDatabase, $CustomAlarmsTable,
                        CustomAlarm>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$CustomAlarmsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $CustomAlarmsTable,
    CustomAlarm,
    $$CustomAlarmsTableFilterComposer,
    $$CustomAlarmsTableOrderingComposer,
    $$CustomAlarmsTableAnnotationComposer,
    $$CustomAlarmsTableCreateCompanionBuilder,
    $$CustomAlarmsTableUpdateCompanionBuilder,
    (
      CustomAlarm,
      BaseReferences<_$AppDatabase, $CustomAlarmsTable, CustomAlarm>
    ),
    CustomAlarm,
    PrefetchHooks Function()>;
typedef $$ShiftAlarmOverridesTableCreateCompanionBuilder
    = ShiftAlarmOverridesCompanion Function({
  Value<int> day,
  Value<bool> enabled,
});
typedef $$ShiftAlarmOverridesTableUpdateCompanionBuilder
    = ShiftAlarmOverridesCompanion Function({
  Value<int> day,
  Value<bool> enabled,
});

class $$ShiftAlarmOverridesTableFilterComposer
    extends Composer<_$AppDatabase, $ShiftAlarmOverridesTable> {
  $$ShiftAlarmOverridesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get day => $composableBuilder(
      column: $table.day, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get enabled => $composableBuilder(
      column: $table.enabled, builder: (column) => ColumnFilters(column));
}

class $$ShiftAlarmOverridesTableOrderingComposer
    extends Composer<_$AppDatabase, $ShiftAlarmOverridesTable> {
  $$ShiftAlarmOverridesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get day => $composableBuilder(
      column: $table.day, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get enabled => $composableBuilder(
      column: $table.enabled, builder: (column) => ColumnOrderings(column));
}

class $$ShiftAlarmOverridesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ShiftAlarmOverridesTable> {
  $$ShiftAlarmOverridesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);
}

class $$ShiftAlarmOverridesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ShiftAlarmOverridesTable,
    ShiftAlarmOverride,
    $$ShiftAlarmOverridesTableFilterComposer,
    $$ShiftAlarmOverridesTableOrderingComposer,
    $$ShiftAlarmOverridesTableAnnotationComposer,
    $$ShiftAlarmOverridesTableCreateCompanionBuilder,
    $$ShiftAlarmOverridesTableUpdateCompanionBuilder,
    (
      ShiftAlarmOverride,
      BaseReferences<_$AppDatabase, $ShiftAlarmOverridesTable,
          ShiftAlarmOverride>
    ),
    ShiftAlarmOverride,
    PrefetchHooks Function()> {
  $$ShiftAlarmOverridesTableTableManager(
      _$AppDatabase db, $ShiftAlarmOverridesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ShiftAlarmOverridesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ShiftAlarmOverridesTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ShiftAlarmOverridesTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> day = const Value.absent(),
            Value<bool> enabled = const Value.absent(),
          }) =>
              ShiftAlarmOverridesCompanion(
            day: day,
            enabled: enabled,
          ),
          createCompanionCallback: ({
            Value<int> day = const Value.absent(),
            Value<bool> enabled = const Value.absent(),
          }) =>
              ShiftAlarmOverridesCompanion.insert(
            day: day,
            enabled: enabled,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$ShiftAlarmOverridesTable, ShiftAlarmOverride>(
                        table),
                    BaseReferences<_$AppDatabase, $ShiftAlarmOverridesTable,
                        ShiftAlarmOverride>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ShiftAlarmOverridesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $ShiftAlarmOverridesTable,
    ShiftAlarmOverride,
    $$ShiftAlarmOverridesTableFilterComposer,
    $$ShiftAlarmOverridesTableOrderingComposer,
    $$ShiftAlarmOverridesTableAnnotationComposer,
    $$ShiftAlarmOverridesTableCreateCompanionBuilder,
    $$ShiftAlarmOverridesTableUpdateCompanionBuilder,
    (
      ShiftAlarmOverride,
      BaseReferences<_$AppDatabase, $ShiftAlarmOverridesTable,
          ShiftAlarmOverride>
    ),
    ShiftAlarmOverride,
    PrefetchHooks Function()>;
typedef $$ShiftOverlayAlarmOverridesTableCreateCompanionBuilder
    = ShiftOverlayAlarmOverridesCompanion Function({
  required int overlayId,
  required int day,
  Value<bool> enabled,
  Value<int> rowid,
});
typedef $$ShiftOverlayAlarmOverridesTableUpdateCompanionBuilder
    = ShiftOverlayAlarmOverridesCompanion Function({
  Value<int> overlayId,
  Value<int> day,
  Value<bool> enabled,
  Value<int> rowid,
});

class $$ShiftOverlayAlarmOverridesTableFilterComposer
    extends Composer<_$AppDatabase, $ShiftOverlayAlarmOverridesTable> {
  $$ShiftOverlayAlarmOverridesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get overlayId => $composableBuilder(
      column: $table.overlayId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get day => $composableBuilder(
      column: $table.day, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get enabled => $composableBuilder(
      column: $table.enabled, builder: (column) => ColumnFilters(column));
}

class $$ShiftOverlayAlarmOverridesTableOrderingComposer
    extends Composer<_$AppDatabase, $ShiftOverlayAlarmOverridesTable> {
  $$ShiftOverlayAlarmOverridesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get overlayId => $composableBuilder(
      column: $table.overlayId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get day => $composableBuilder(
      column: $table.day, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get enabled => $composableBuilder(
      column: $table.enabled, builder: (column) => ColumnOrderings(column));
}

class $$ShiftOverlayAlarmOverridesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ShiftOverlayAlarmOverridesTable> {
  $$ShiftOverlayAlarmOverridesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get overlayId =>
      $composableBuilder(column: $table.overlayId, builder: (column) => column);

  GeneratedColumn<int> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);
}

class $$ShiftOverlayAlarmOverridesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ShiftOverlayAlarmOverridesTable,
    ShiftOverlayAlarmOverride,
    $$ShiftOverlayAlarmOverridesTableFilterComposer,
    $$ShiftOverlayAlarmOverridesTableOrderingComposer,
    $$ShiftOverlayAlarmOverridesTableAnnotationComposer,
    $$ShiftOverlayAlarmOverridesTableCreateCompanionBuilder,
    $$ShiftOverlayAlarmOverridesTableUpdateCompanionBuilder,
    (
      ShiftOverlayAlarmOverride,
      BaseReferences<_$AppDatabase, $ShiftOverlayAlarmOverridesTable,
          ShiftOverlayAlarmOverride>
    ),
    ShiftOverlayAlarmOverride,
    PrefetchHooks Function()> {
  $$ShiftOverlayAlarmOverridesTableTableManager(
      _$AppDatabase db, $ShiftOverlayAlarmOverridesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ShiftOverlayAlarmOverridesTableFilterComposer(
                  $db: db, $table: table),
          createOrderingComposer: () =>
              $$ShiftOverlayAlarmOverridesTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ShiftOverlayAlarmOverridesTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> overlayId = const Value.absent(),
            Value<int> day = const Value.absent(),
            Value<bool> enabled = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ShiftOverlayAlarmOverridesCompanion(
            overlayId: overlayId,
            day: day,
            enabled: enabled,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required int overlayId,
            required int day,
            Value<bool> enabled = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ShiftOverlayAlarmOverridesCompanion.insert(
            overlayId: overlayId,
            day: day,
            enabled: enabled,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$ShiftOverlayAlarmOverridesTable,
                        ShiftOverlayAlarmOverride>(table),
                    BaseReferences<
                        _$AppDatabase,
                        $ShiftOverlayAlarmOverridesTable,
                        ShiftOverlayAlarmOverride>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ShiftOverlayAlarmOverridesTableProcessedTableManager
    = ProcessedTableManager<
        _$AppDatabase,
        $ShiftOverlayAlarmOverridesTable,
        ShiftOverlayAlarmOverride,
        $$ShiftOverlayAlarmOverridesTableFilterComposer,
        $$ShiftOverlayAlarmOverridesTableOrderingComposer,
        $$ShiftOverlayAlarmOverridesTableAnnotationComposer,
        $$ShiftOverlayAlarmOverridesTableCreateCompanionBuilder,
        $$ShiftOverlayAlarmOverridesTableUpdateCompanionBuilder,
        (
          ShiftOverlayAlarmOverride,
          BaseReferences<_$AppDatabase, $ShiftOverlayAlarmOverridesTable,
              ShiftOverlayAlarmOverride>
        ),
        ShiftOverlayAlarmOverride,
        PrefetchHooks Function()>;
typedef $$ShiftDayOverridesTableCreateCompanionBuilder
    = ShiftDayOverridesCompanion Function({
  required int scheduleId,
  required int day,
  required int classId,
  Value<int> rowid,
});
typedef $$ShiftDayOverridesTableUpdateCompanionBuilder
    = ShiftDayOverridesCompanion Function({
  Value<int> scheduleId,
  Value<int> day,
  Value<int> classId,
  Value<int> rowid,
});

class $$ShiftDayOverridesTableFilterComposer
    extends Composer<_$AppDatabase, $ShiftDayOverridesTable> {
  $$ShiftDayOverridesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get day => $composableBuilder(
      column: $table.day, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get classId => $composableBuilder(
      column: $table.classId, builder: (column) => ColumnFilters(column));
}

class $$ShiftDayOverridesTableOrderingComposer
    extends Composer<_$AppDatabase, $ShiftDayOverridesTable> {
  $$ShiftDayOverridesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get day => $composableBuilder(
      column: $table.day, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get classId => $composableBuilder(
      column: $table.classId, builder: (column) => ColumnOrderings(column));
}

class $$ShiftDayOverridesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ShiftDayOverridesTable> {
  $$ShiftDayOverridesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => column);

  GeneratedColumn<int> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<int> get classId =>
      $composableBuilder(column: $table.classId, builder: (column) => column);
}

class $$ShiftDayOverridesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ShiftDayOverridesTable,
    ShiftDayOverride,
    $$ShiftDayOverridesTableFilterComposer,
    $$ShiftDayOverridesTableOrderingComposer,
    $$ShiftDayOverridesTableAnnotationComposer,
    $$ShiftDayOverridesTableCreateCompanionBuilder,
    $$ShiftDayOverridesTableUpdateCompanionBuilder,
    (
      ShiftDayOverride,
      BaseReferences<_$AppDatabase, $ShiftDayOverridesTable, ShiftDayOverride>
    ),
    ShiftDayOverride,
    PrefetchHooks Function()> {
  $$ShiftDayOverridesTableTableManager(
      _$AppDatabase db, $ShiftDayOverridesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ShiftDayOverridesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ShiftDayOverridesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ShiftDayOverridesTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> scheduleId = const Value.absent(),
            Value<int> day = const Value.absent(),
            Value<int> classId = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ShiftDayOverridesCompanion(
            scheduleId: scheduleId,
            day: day,
            classId: classId,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required int scheduleId,
            required int day,
            required int classId,
            Value<int> rowid = const Value.absent(),
          }) =>
              ShiftDayOverridesCompanion.insert(
            scheduleId: scheduleId,
            day: day,
            classId: classId,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$ShiftDayOverridesTable, ShiftDayOverride>(
                        table),
                    BaseReferences<_$AppDatabase, $ShiftDayOverridesTable,
                        ShiftDayOverride>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ShiftDayOverridesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $ShiftDayOverridesTable,
    ShiftDayOverride,
    $$ShiftDayOverridesTableFilterComposer,
    $$ShiftDayOverridesTableOrderingComposer,
    $$ShiftDayOverridesTableAnnotationComposer,
    $$ShiftDayOverridesTableCreateCompanionBuilder,
    $$ShiftDayOverridesTableUpdateCompanionBuilder,
    (
      ShiftDayOverride,
      BaseReferences<_$AppDatabase, $ShiftDayOverridesTable, ShiftDayOverride>
    ),
    ShiftDayOverride,
    PrefetchHooks Function()>;
typedef $$ShiftDayExtrasTableCreateCompanionBuilder = ShiftDayExtrasCompanion
    Function({
  Value<int> scheduleId,
  required int day,
  required int kind,
  required int minutes,
  Value<String?> leaveKind,
  Value<String?> note,
  Value<int> days,
  Value<int> rowid,
});
typedef $$ShiftDayExtrasTableUpdateCompanionBuilder = ShiftDayExtrasCompanion
    Function({
  Value<int> scheduleId,
  Value<int> day,
  Value<int> kind,
  Value<int> minutes,
  Value<String?> leaveKind,
  Value<String?> note,
  Value<int> days,
  Value<int> rowid,
});

class $$ShiftDayExtrasTableFilterComposer
    extends Composer<_$AppDatabase, $ShiftDayExtrasTable> {
  $$ShiftDayExtrasTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get day => $composableBuilder(
      column: $table.day, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get minutes => $composableBuilder(
      column: $table.minutes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get leaveKind => $composableBuilder(
      column: $table.leaveKind, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get days => $composableBuilder(
      column: $table.days, builder: (column) => ColumnFilters(column));
}

class $$ShiftDayExtrasTableOrderingComposer
    extends Composer<_$AppDatabase, $ShiftDayExtrasTable> {
  $$ShiftDayExtrasTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get day => $composableBuilder(
      column: $table.day, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get minutes => $composableBuilder(
      column: $table.minutes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get leaveKind => $composableBuilder(
      column: $table.leaveKind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get days => $composableBuilder(
      column: $table.days, builder: (column) => ColumnOrderings(column));
}

class $$ShiftDayExtrasTableAnnotationComposer
    extends Composer<_$AppDatabase, $ShiftDayExtrasTable> {
  $$ShiftDayExtrasTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => column);

  GeneratedColumn<int> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<int> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get minutes =>
      $composableBuilder(column: $table.minutes, builder: (column) => column);

  GeneratedColumn<String> get leaveKind =>
      $composableBuilder(column: $table.leaveKind, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<int> get days =>
      $composableBuilder(column: $table.days, builder: (column) => column);
}

class $$ShiftDayExtrasTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ShiftDayExtrasTable,
    ShiftDayExtra,
    $$ShiftDayExtrasTableFilterComposer,
    $$ShiftDayExtrasTableOrderingComposer,
    $$ShiftDayExtrasTableAnnotationComposer,
    $$ShiftDayExtrasTableCreateCompanionBuilder,
    $$ShiftDayExtrasTableUpdateCompanionBuilder,
    (
      ShiftDayExtra,
      BaseReferences<_$AppDatabase, $ShiftDayExtrasTable, ShiftDayExtra>
    ),
    ShiftDayExtra,
    PrefetchHooks Function()> {
  $$ShiftDayExtrasTableTableManager(
      _$AppDatabase db, $ShiftDayExtrasTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ShiftDayExtrasTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ShiftDayExtrasTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ShiftDayExtrasTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> scheduleId = const Value.absent(),
            Value<int> day = const Value.absent(),
            Value<int> kind = const Value.absent(),
            Value<int> minutes = const Value.absent(),
            Value<String?> leaveKind = const Value.absent(),
            Value<String?> note = const Value.absent(),
            Value<int> days = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ShiftDayExtrasCompanion(
            scheduleId: scheduleId,
            day: day,
            kind: kind,
            minutes: minutes,
            leaveKind: leaveKind,
            note: note,
            days: days,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            Value<int> scheduleId = const Value.absent(),
            required int day,
            required int kind,
            required int minutes,
            Value<String?> leaveKind = const Value.absent(),
            Value<String?> note = const Value.absent(),
            Value<int> days = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ShiftDayExtrasCompanion.insert(
            scheduleId: scheduleId,
            day: day,
            kind: kind,
            minutes: minutes,
            leaveKind: leaveKind,
            note: note,
            days: days,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$ShiftDayExtrasTable, ShiftDayExtra>(table),
                    BaseReferences<_$AppDatabase, $ShiftDayExtrasTable,
                        ShiftDayExtra>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ShiftDayExtrasTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $ShiftDayExtrasTable,
    ShiftDayExtra,
    $$ShiftDayExtrasTableFilterComposer,
    $$ShiftDayExtrasTableOrderingComposer,
    $$ShiftDayExtrasTableAnnotationComposer,
    $$ShiftDayExtrasTableCreateCompanionBuilder,
    $$ShiftDayExtrasTableUpdateCompanionBuilder,
    (
      ShiftDayExtra,
      BaseReferences<_$AppDatabase, $ShiftDayExtrasTable, ShiftDayExtra>
    ),
    ShiftDayExtra,
    PrefetchHooks Function()>;
typedef $$ShiftDayNotesTableCreateCompanionBuilder = ShiftDayNotesCompanion
    Function({
  Value<int> scheduleId,
  required int day,
  required String note,
  Value<int> rowid,
});
typedef $$ShiftDayNotesTableUpdateCompanionBuilder = ShiftDayNotesCompanion
    Function({
  Value<int> scheduleId,
  Value<int> day,
  Value<String> note,
  Value<int> rowid,
});

class $$ShiftDayNotesTableFilterComposer
    extends Composer<_$AppDatabase, $ShiftDayNotesTable> {
  $$ShiftDayNotesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get day => $composableBuilder(
      column: $table.day, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnFilters(column));
}

class $$ShiftDayNotesTableOrderingComposer
    extends Composer<_$AppDatabase, $ShiftDayNotesTable> {
  $$ShiftDayNotesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get day => $composableBuilder(
      column: $table.day, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnOrderings(column));
}

class $$ShiftDayNotesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ShiftDayNotesTable> {
  $$ShiftDayNotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get scheduleId => $composableBuilder(
      column: $table.scheduleId, builder: (column) => column);

  GeneratedColumn<int> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$ShiftDayNotesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ShiftDayNotesTable,
    ShiftDayNote,
    $$ShiftDayNotesTableFilterComposer,
    $$ShiftDayNotesTableOrderingComposer,
    $$ShiftDayNotesTableAnnotationComposer,
    $$ShiftDayNotesTableCreateCompanionBuilder,
    $$ShiftDayNotesTableUpdateCompanionBuilder,
    (
      ShiftDayNote,
      BaseReferences<_$AppDatabase, $ShiftDayNotesTable, ShiftDayNote>
    ),
    ShiftDayNote,
    PrefetchHooks Function()> {
  $$ShiftDayNotesTableTableManager(_$AppDatabase db, $ShiftDayNotesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ShiftDayNotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ShiftDayNotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ShiftDayNotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> scheduleId = const Value.absent(),
            Value<int> day = const Value.absent(),
            Value<String> note = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ShiftDayNotesCompanion(
            scheduleId: scheduleId,
            day: day,
            note: note,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            Value<int> scheduleId = const Value.absent(),
            required int day,
            required String note,
            Value<int> rowid = const Value.absent(),
          }) =>
              ShiftDayNotesCompanion.insert(
            scheduleId: scheduleId,
            day: day,
            note: note,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$ShiftDayNotesTable, ShiftDayNote>(table),
                    BaseReferences<_$AppDatabase, $ShiftDayNotesTable,
                        ShiftDayNote>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ShiftDayNotesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $ShiftDayNotesTable,
    ShiftDayNote,
    $$ShiftDayNotesTableFilterComposer,
    $$ShiftDayNotesTableOrderingComposer,
    $$ShiftDayNotesTableAnnotationComposer,
    $$ShiftDayNotesTableCreateCompanionBuilder,
    $$ShiftDayNotesTableUpdateCompanionBuilder,
    (
      ShiftDayNote,
      BaseReferences<_$AppDatabase, $ShiftDayNotesTable, ShiftDayNote>
    ),
    ShiftDayNote,
    PrefetchHooks Function()>;
typedef $$CustomTemplatesTableCreateCompanionBuilder = CustomTemplatesCompanion
    Function({
  Value<int> id,
  required String name,
  required String classes,
  required String cycle,
  required int teamCount,
  required String teamOffsets,
  Value<bool> monthly,
  Value<String> monthSegments,
  Value<String> teamSegOffsets,
  Value<String> overlays,
  required DateTime createdAt,
});
typedef $$CustomTemplatesTableUpdateCompanionBuilder = CustomTemplatesCompanion
    Function({
  Value<int> id,
  Value<String> name,
  Value<String> classes,
  Value<String> cycle,
  Value<int> teamCount,
  Value<String> teamOffsets,
  Value<bool> monthly,
  Value<String> monthSegments,
  Value<String> teamSegOffsets,
  Value<String> overlays,
  Value<DateTime> createdAt,
});

class $$CustomTemplatesTableFilterComposer
    extends Composer<_$AppDatabase, $CustomTemplatesTable> {
  $$CustomTemplatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get classes => $composableBuilder(
      column: $table.classes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get cycle => $composableBuilder(
      column: $table.cycle, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get teamCount => $composableBuilder(
      column: $table.teamCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get teamOffsets => $composableBuilder(
      column: $table.teamOffsets, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get monthly => $composableBuilder(
      column: $table.monthly, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get monthSegments => $composableBuilder(
      column: $table.monthSegments, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get teamSegOffsets => $composableBuilder(
      column: $table.teamSegOffsets,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get overlays => $composableBuilder(
      column: $table.overlays, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$CustomTemplatesTableOrderingComposer
    extends Composer<_$AppDatabase, $CustomTemplatesTable> {
  $$CustomTemplatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get classes => $composableBuilder(
      column: $table.classes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get cycle => $composableBuilder(
      column: $table.cycle, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get teamCount => $composableBuilder(
      column: $table.teamCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get teamOffsets => $composableBuilder(
      column: $table.teamOffsets, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get monthly => $composableBuilder(
      column: $table.monthly, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get monthSegments => $composableBuilder(
      column: $table.monthSegments,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get teamSegOffsets => $composableBuilder(
      column: $table.teamSegOffsets,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get overlays => $composableBuilder(
      column: $table.overlays, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$CustomTemplatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CustomTemplatesTable> {
  $$CustomTemplatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get classes =>
      $composableBuilder(column: $table.classes, builder: (column) => column);

  GeneratedColumn<String> get cycle =>
      $composableBuilder(column: $table.cycle, builder: (column) => column);

  GeneratedColumn<int> get teamCount =>
      $composableBuilder(column: $table.teamCount, builder: (column) => column);

  GeneratedColumn<String> get teamOffsets => $composableBuilder(
      column: $table.teamOffsets, builder: (column) => column);

  GeneratedColumn<bool> get monthly =>
      $composableBuilder(column: $table.monthly, builder: (column) => column);

  GeneratedColumn<String> get monthSegments => $composableBuilder(
      column: $table.monthSegments, builder: (column) => column);

  GeneratedColumn<String> get teamSegOffsets => $composableBuilder(
      column: $table.teamSegOffsets, builder: (column) => column);

  GeneratedColumn<String> get overlays =>
      $composableBuilder(column: $table.overlays, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$CustomTemplatesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $CustomTemplatesTable,
    CustomTemplate,
    $$CustomTemplatesTableFilterComposer,
    $$CustomTemplatesTableOrderingComposer,
    $$CustomTemplatesTableAnnotationComposer,
    $$CustomTemplatesTableCreateCompanionBuilder,
    $$CustomTemplatesTableUpdateCompanionBuilder,
    (
      CustomTemplate,
      BaseReferences<_$AppDatabase, $CustomTemplatesTable, CustomTemplate>
    ),
    CustomTemplate,
    PrefetchHooks Function()> {
  $$CustomTemplatesTableTableManager(
      _$AppDatabase db, $CustomTemplatesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CustomTemplatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CustomTemplatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CustomTemplatesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String> classes = const Value.absent(),
            Value<String> cycle = const Value.absent(),
            Value<int> teamCount = const Value.absent(),
            Value<String> teamOffsets = const Value.absent(),
            Value<bool> monthly = const Value.absent(),
            Value<String> monthSegments = const Value.absent(),
            Value<String> teamSegOffsets = const Value.absent(),
            Value<String> overlays = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
          }) =>
              CustomTemplatesCompanion(
            id: id,
            name: name,
            classes: classes,
            cycle: cycle,
            teamCount: teamCount,
            teamOffsets: teamOffsets,
            monthly: monthly,
            monthSegments: monthSegments,
            teamSegOffsets: teamSegOffsets,
            overlays: overlays,
            createdAt: createdAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String name,
            required String classes,
            required String cycle,
            required int teamCount,
            required String teamOffsets,
            Value<bool> monthly = const Value.absent(),
            Value<String> monthSegments = const Value.absent(),
            Value<String> teamSegOffsets = const Value.absent(),
            Value<String> overlays = const Value.absent(),
            required DateTime createdAt,
          }) =>
              CustomTemplatesCompanion.insert(
            id: id,
            name: name,
            classes: classes,
            cycle: cycle,
            teamCount: teamCount,
            teamOffsets: teamOffsets,
            monthly: monthly,
            monthSegments: monthSegments,
            teamSegOffsets: teamSegOffsets,
            overlays: overlays,
            createdAt: createdAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$CustomTemplatesTable, CustomTemplate>(table),
                    BaseReferences<_$AppDatabase, $CustomTemplatesTable,
                        CustomTemplate>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$CustomTemplatesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $CustomTemplatesTable,
    CustomTemplate,
    $$CustomTemplatesTableFilterComposer,
    $$CustomTemplatesTableOrderingComposer,
    $$CustomTemplatesTableAnnotationComposer,
    $$CustomTemplatesTableCreateCompanionBuilder,
    $$CustomTemplatesTableUpdateCompanionBuilder,
    (
      CustomTemplate,
      BaseReferences<_$AppDatabase, $CustomTemplatesTable, CustomTemplate>
    ),
    CustomTemplate,
    PrefetchHooks Function()>;
typedef $$RecurringSeriesRowsTableCreateCompanionBuilder
    = RecurringSeriesRowsCompanion Function({
  Value<int> id,
  required String title,
  Value<int?> timeMinute,
  Value<int?> advanceRemindMinutes,
  Value<bool> alarmEnabled,
  Value<int> repeatType,
  Value<int> weekdays,
  Value<int> monthDays,
  Value<String?> shiftNames,
  required DateTime startDate,
  Value<int?> skipThrough,
  Value<bool> enabled,
  required DateTime createdAt,
});
typedef $$RecurringSeriesRowsTableUpdateCompanionBuilder
    = RecurringSeriesRowsCompanion Function({
  Value<int> id,
  Value<String> title,
  Value<int?> timeMinute,
  Value<int?> advanceRemindMinutes,
  Value<bool> alarmEnabled,
  Value<int> repeatType,
  Value<int> weekdays,
  Value<int> monthDays,
  Value<String?> shiftNames,
  Value<DateTime> startDate,
  Value<int?> skipThrough,
  Value<bool> enabled,
  Value<DateTime> createdAt,
});

class $$RecurringSeriesRowsTableFilterComposer
    extends Composer<_$AppDatabase, $RecurringSeriesRowsTable> {
  $$RecurringSeriesRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get timeMinute => $composableBuilder(
      column: $table.timeMinute, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get advanceRemindMinutes => $composableBuilder(
      column: $table.advanceRemindMinutes,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get alarmEnabled => $composableBuilder(
      column: $table.alarmEnabled, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get repeatType => $composableBuilder(
      column: $table.repeatType, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get weekdays => $composableBuilder(
      column: $table.weekdays, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get monthDays => $composableBuilder(
      column: $table.monthDays, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get shiftNames => $composableBuilder(
      column: $table.shiftNames, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get startDate => $composableBuilder(
      column: $table.startDate, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get skipThrough => $composableBuilder(
      column: $table.skipThrough, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get enabled => $composableBuilder(
      column: $table.enabled, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$RecurringSeriesRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $RecurringSeriesRowsTable> {
  $$RecurringSeriesRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get timeMinute => $composableBuilder(
      column: $table.timeMinute, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get advanceRemindMinutes => $composableBuilder(
      column: $table.advanceRemindMinutes,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get alarmEnabled => $composableBuilder(
      column: $table.alarmEnabled,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get repeatType => $composableBuilder(
      column: $table.repeatType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get weekdays => $composableBuilder(
      column: $table.weekdays, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get monthDays => $composableBuilder(
      column: $table.monthDays, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get shiftNames => $composableBuilder(
      column: $table.shiftNames, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get startDate => $composableBuilder(
      column: $table.startDate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get skipThrough => $composableBuilder(
      column: $table.skipThrough, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get enabled => $composableBuilder(
      column: $table.enabled, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$RecurringSeriesRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RecurringSeriesRowsTable> {
  $$RecurringSeriesRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<int> get timeMinute => $composableBuilder(
      column: $table.timeMinute, builder: (column) => column);

  GeneratedColumn<int> get advanceRemindMinutes => $composableBuilder(
      column: $table.advanceRemindMinutes, builder: (column) => column);

  GeneratedColumn<bool> get alarmEnabled => $composableBuilder(
      column: $table.alarmEnabled, builder: (column) => column);

  GeneratedColumn<int> get repeatType => $composableBuilder(
      column: $table.repeatType, builder: (column) => column);

  GeneratedColumn<int> get weekdays =>
      $composableBuilder(column: $table.weekdays, builder: (column) => column);

  GeneratedColumn<int> get monthDays =>
      $composableBuilder(column: $table.monthDays, builder: (column) => column);

  GeneratedColumn<String> get shiftNames => $composableBuilder(
      column: $table.shiftNames, builder: (column) => column);

  GeneratedColumn<DateTime> get startDate =>
      $composableBuilder(column: $table.startDate, builder: (column) => column);

  GeneratedColumn<int> get skipThrough => $composableBuilder(
      column: $table.skipThrough, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$RecurringSeriesRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $RecurringSeriesRowsTable,
    RecurringSeriesRow,
    $$RecurringSeriesRowsTableFilterComposer,
    $$RecurringSeriesRowsTableOrderingComposer,
    $$RecurringSeriesRowsTableAnnotationComposer,
    $$RecurringSeriesRowsTableCreateCompanionBuilder,
    $$RecurringSeriesRowsTableUpdateCompanionBuilder,
    (
      RecurringSeriesRow,
      BaseReferences<_$AppDatabase, $RecurringSeriesRowsTable,
          RecurringSeriesRow>
    ),
    RecurringSeriesRow,
    PrefetchHooks Function()> {
  $$RecurringSeriesRowsTableTableManager(
      _$AppDatabase db, $RecurringSeriesRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecurringSeriesRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecurringSeriesRowsTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecurringSeriesRowsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<int?> timeMinute = const Value.absent(),
            Value<int?> advanceRemindMinutes = const Value.absent(),
            Value<bool> alarmEnabled = const Value.absent(),
            Value<int> repeatType = const Value.absent(),
            Value<int> weekdays = const Value.absent(),
            Value<int> monthDays = const Value.absent(),
            Value<String?> shiftNames = const Value.absent(),
            Value<DateTime> startDate = const Value.absent(),
            Value<int?> skipThrough = const Value.absent(),
            Value<bool> enabled = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
          }) =>
              RecurringSeriesRowsCompanion(
            id: id,
            title: title,
            timeMinute: timeMinute,
            advanceRemindMinutes: advanceRemindMinutes,
            alarmEnabled: alarmEnabled,
            repeatType: repeatType,
            weekdays: weekdays,
            monthDays: monthDays,
            shiftNames: shiftNames,
            startDate: startDate,
            skipThrough: skipThrough,
            enabled: enabled,
            createdAt: createdAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String title,
            Value<int?> timeMinute = const Value.absent(),
            Value<int?> advanceRemindMinutes = const Value.absent(),
            Value<bool> alarmEnabled = const Value.absent(),
            Value<int> repeatType = const Value.absent(),
            Value<int> weekdays = const Value.absent(),
            Value<int> monthDays = const Value.absent(),
            Value<String?> shiftNames = const Value.absent(),
            required DateTime startDate,
            Value<int?> skipThrough = const Value.absent(),
            Value<bool> enabled = const Value.absent(),
            required DateTime createdAt,
          }) =>
              RecurringSeriesRowsCompanion.insert(
            id: id,
            title: title,
            timeMinute: timeMinute,
            advanceRemindMinutes: advanceRemindMinutes,
            alarmEnabled: alarmEnabled,
            repeatType: repeatType,
            weekdays: weekdays,
            monthDays: monthDays,
            shiftNames: shiftNames,
            startDate: startDate,
            skipThrough: skipThrough,
            enabled: enabled,
            createdAt: createdAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$RecurringSeriesRowsTable, RecurringSeriesRow>(
                        table),
                    BaseReferences<_$AppDatabase, $RecurringSeriesRowsTable,
                        RecurringSeriesRow>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$RecurringSeriesRowsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $RecurringSeriesRowsTable,
    RecurringSeriesRow,
    $$RecurringSeriesRowsTableFilterComposer,
    $$RecurringSeriesRowsTableOrderingComposer,
    $$RecurringSeriesRowsTableAnnotationComposer,
    $$RecurringSeriesRowsTableCreateCompanionBuilder,
    $$RecurringSeriesRowsTableUpdateCompanionBuilder,
    (
      RecurringSeriesRow,
      BaseReferences<_$AppDatabase, $RecurringSeriesRowsTable,
          RecurringSeriesRow>
    ),
    RecurringSeriesRow,
    PrefetchHooks Function()>;
typedef $$SalaryProcessesTableCreateCompanionBuilder = SalaryProcessesCompanion
    Function({
  Value<int> id,
  required String name,
  required int unitPriceCents,
  Value<int> sortOrder,
});
typedef $$SalaryProcessesTableUpdateCompanionBuilder = SalaryProcessesCompanion
    Function({
  Value<int> id,
  Value<String> name,
  Value<int> unitPriceCents,
  Value<int> sortOrder,
});

class $$SalaryProcessesTableFilterComposer
    extends Composer<_$AppDatabase, $SalaryProcessesTable> {
  $$SalaryProcessesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get unitPriceCents => $composableBuilder(
      column: $table.unitPriceCents,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder => $composableBuilder(
      column: $table.sortOrder, builder: (column) => ColumnFilters(column));
}

class $$SalaryProcessesTableOrderingComposer
    extends Composer<_$AppDatabase, $SalaryProcessesTable> {
  $$SalaryProcessesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get unitPriceCents => $composableBuilder(
      column: $table.unitPriceCents,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder => $composableBuilder(
      column: $table.sortOrder, builder: (column) => ColumnOrderings(column));
}

class $$SalaryProcessesTableAnnotationComposer
    extends Composer<_$AppDatabase, $SalaryProcessesTable> {
  $$SalaryProcessesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get unitPriceCents => $composableBuilder(
      column: $table.unitPriceCents, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);
}

class $$SalaryProcessesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SalaryProcessesTable,
    SalaryProcessesData,
    $$SalaryProcessesTableFilterComposer,
    $$SalaryProcessesTableOrderingComposer,
    $$SalaryProcessesTableAnnotationComposer,
    $$SalaryProcessesTableCreateCompanionBuilder,
    $$SalaryProcessesTableUpdateCompanionBuilder,
    (
      SalaryProcessesData,
      BaseReferences<_$AppDatabase, $SalaryProcessesTable, SalaryProcessesData>
    ),
    SalaryProcessesData,
    PrefetchHooks Function()> {
  $$SalaryProcessesTableTableManager(
      _$AppDatabase db, $SalaryProcessesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SalaryProcessesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SalaryProcessesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SalaryProcessesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<int> unitPriceCents = const Value.absent(),
            Value<int> sortOrder = const Value.absent(),
          }) =>
              SalaryProcessesCompanion(
            id: id,
            name: name,
            unitPriceCents: unitPriceCents,
            sortOrder: sortOrder,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String name,
            required int unitPriceCents,
            Value<int> sortOrder = const Value.absent(),
          }) =>
              SalaryProcessesCompanion.insert(
            id: id,
            name: name,
            unitPriceCents: unitPriceCents,
            sortOrder: sortOrder,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$SalaryProcessesTable, SalaryProcessesData>(
                        table),
                    BaseReferences<_$AppDatabase, $SalaryProcessesTable,
                        SalaryProcessesData>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SalaryProcessesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SalaryProcessesTable,
    SalaryProcessesData,
    $$SalaryProcessesTableFilterComposer,
    $$SalaryProcessesTableOrderingComposer,
    $$SalaryProcessesTableAnnotationComposer,
    $$SalaryProcessesTableCreateCompanionBuilder,
    $$SalaryProcessesTableUpdateCompanionBuilder,
    (
      SalaryProcessesData,
      BaseReferences<_$AppDatabase, $SalaryProcessesTable, SalaryProcessesData>
    ),
    SalaryProcessesData,
    PrefetchHooks Function()>;
typedef $$SalaryPieceEntriesTableCreateCompanionBuilder
    = SalaryPieceEntriesCompanion Function({
  Value<int> id,
  Value<int?> processId,
  required int day,
  required String processName,
  required int unitPriceCents,
  required int count,
  Value<String?> note,
});
typedef $$SalaryPieceEntriesTableUpdateCompanionBuilder
    = SalaryPieceEntriesCompanion Function({
  Value<int> id,
  Value<int?> processId,
  Value<int> day,
  Value<String> processName,
  Value<int> unitPriceCents,
  Value<int> count,
  Value<String?> note,
});

class $$SalaryPieceEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $SalaryPieceEntriesTable> {
  $$SalaryPieceEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get processId => $composableBuilder(
      column: $table.processId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get day => $composableBuilder(
      column: $table.day, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get processName => $composableBuilder(
      column: $table.processName, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get unitPriceCents => $composableBuilder(
      column: $table.unitPriceCents,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get count => $composableBuilder(
      column: $table.count, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnFilters(column));
}

class $$SalaryPieceEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $SalaryPieceEntriesTable> {
  $$SalaryPieceEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get processId => $composableBuilder(
      column: $table.processId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get day => $composableBuilder(
      column: $table.day, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get processName => $composableBuilder(
      column: $table.processName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get unitPriceCents => $composableBuilder(
      column: $table.unitPriceCents,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get count => $composableBuilder(
      column: $table.count, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnOrderings(column));
}

class $$SalaryPieceEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $SalaryPieceEntriesTable> {
  $$SalaryPieceEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get processId =>
      $composableBuilder(column: $table.processId, builder: (column) => column);

  GeneratedColumn<int> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<String> get processName => $composableBuilder(
      column: $table.processName, builder: (column) => column);

  GeneratedColumn<int> get unitPriceCents => $composableBuilder(
      column: $table.unitPriceCents, builder: (column) => column);

  GeneratedColumn<int> get count =>
      $composableBuilder(column: $table.count, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$SalaryPieceEntriesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SalaryPieceEntriesTable,
    SalaryPieceEntry,
    $$SalaryPieceEntriesTableFilterComposer,
    $$SalaryPieceEntriesTableOrderingComposer,
    $$SalaryPieceEntriesTableAnnotationComposer,
    $$SalaryPieceEntriesTableCreateCompanionBuilder,
    $$SalaryPieceEntriesTableUpdateCompanionBuilder,
    (
      SalaryPieceEntry,
      BaseReferences<_$AppDatabase, $SalaryPieceEntriesTable, SalaryPieceEntry>
    ),
    SalaryPieceEntry,
    PrefetchHooks Function()> {
  $$SalaryPieceEntriesTableTableManager(
      _$AppDatabase db, $SalaryPieceEntriesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SalaryPieceEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SalaryPieceEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SalaryPieceEntriesTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int?> processId = const Value.absent(),
            Value<int> day = const Value.absent(),
            Value<String> processName = const Value.absent(),
            Value<int> unitPriceCents = const Value.absent(),
            Value<int> count = const Value.absent(),
            Value<String?> note = const Value.absent(),
          }) =>
              SalaryPieceEntriesCompanion(
            id: id,
            processId: processId,
            day: day,
            processName: processName,
            unitPriceCents: unitPriceCents,
            count: count,
            note: note,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int?> processId = const Value.absent(),
            required int day,
            required String processName,
            required int unitPriceCents,
            required int count,
            Value<String?> note = const Value.absent(),
          }) =>
              SalaryPieceEntriesCompanion.insert(
            id: id,
            processId: processId,
            day: day,
            processName: processName,
            unitPriceCents: unitPriceCents,
            count: count,
            note: note,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$SalaryPieceEntriesTable, SalaryPieceEntry>(
                        table),
                    BaseReferences<_$AppDatabase, $SalaryPieceEntriesTable,
                        SalaryPieceEntry>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SalaryPieceEntriesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SalaryPieceEntriesTable,
    SalaryPieceEntry,
    $$SalaryPieceEntriesTableFilterComposer,
    $$SalaryPieceEntriesTableOrderingComposer,
    $$SalaryPieceEntriesTableAnnotationComposer,
    $$SalaryPieceEntriesTableCreateCompanionBuilder,
    $$SalaryPieceEntriesTableUpdateCompanionBuilder,
    (
      SalaryPieceEntry,
      BaseReferences<_$AppDatabase, $SalaryPieceEntriesTable, SalaryPieceEntry>
    ),
    SalaryPieceEntry,
    PrefetchHooks Function()>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ShiftScheduleRowsTableTableManager get shiftScheduleRows =>
      $$ShiftScheduleRowsTableTableManager(_db, _db.shiftScheduleRows);
  $$ScheduleSpanRowsTableTableManager get scheduleSpanRows =>
      $$ScheduleSpanRowsTableTableManager(_db, _db.scheduleSpanRows);
  $$ScheduleOverlayRowsTableTableManager get scheduleOverlayRows =>
      $$ScheduleOverlayRowsTableTableManager(_db, _db.scheduleOverlayRows);
  $$ShiftManualShiftRowsTableTableManager get shiftManualShiftRows =>
      $$ShiftManualShiftRowsTableTableManager(_db, _db.shiftManualShiftRows);
  $$ShiftClassRowsTableTableManager get shiftClassRows =>
      $$ShiftClassRowsTableTableManager(_db, _db.shiftClassRows);
  $$ShiftCycleRowsTableTableManager get shiftCycleRows =>
      $$ShiftCycleRowsTableTableManager(_db, _db.shiftCycleRows);
  $$ScheduleMonthSegmentRowsTableTableManager get scheduleMonthSegmentRows =>
      $$ScheduleMonthSegmentRowsTableTableManager(
          _db, _db.scheduleMonthSegmentRows);
  $$ShiftClassAlarmsTableTableManager get shiftClassAlarms =>
      $$ShiftClassAlarmsTableTableManager(_db, _db.shiftClassAlarms);
  $$ScheduleEventsTableTableManager get scheduleEvents =>
      $$ScheduleEventsTableTableManager(_db, _db.scheduleEvents);
  $$CustomAlarmsTableTableManager get customAlarms =>
      $$CustomAlarmsTableTableManager(_db, _db.customAlarms);
  $$ShiftAlarmOverridesTableTableManager get shiftAlarmOverrides =>
      $$ShiftAlarmOverridesTableTableManager(_db, _db.shiftAlarmOverrides);
  $$ShiftOverlayAlarmOverridesTableTableManager
      get shiftOverlayAlarmOverrides =>
          $$ShiftOverlayAlarmOverridesTableTableManager(
              _db, _db.shiftOverlayAlarmOverrides);
  $$ShiftDayOverridesTableTableManager get shiftDayOverrides =>
      $$ShiftDayOverridesTableTableManager(_db, _db.shiftDayOverrides);
  $$ShiftDayExtrasTableTableManager get shiftDayExtras =>
      $$ShiftDayExtrasTableTableManager(_db, _db.shiftDayExtras);
  $$ShiftDayNotesTableTableManager get shiftDayNotes =>
      $$ShiftDayNotesTableTableManager(_db, _db.shiftDayNotes);
  $$CustomTemplatesTableTableManager get customTemplates =>
      $$CustomTemplatesTableTableManager(_db, _db.customTemplates);
  $$RecurringSeriesRowsTableTableManager get recurringSeriesRows =>
      $$RecurringSeriesRowsTableTableManager(_db, _db.recurringSeriesRows);
  $$SalaryProcessesTableTableManager get salaryProcesses =>
      $$SalaryProcessesTableTableManager(_db, _db.salaryProcesses);
  $$SalaryPieceEntriesTableTableManager get salaryPieceEntries =>
      $$SalaryPieceEntriesTableTableManager(_db, _db.salaryPieceEntries);
}
