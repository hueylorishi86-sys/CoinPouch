// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $ReimbursementProjectsTable extends ReimbursementProjects
    with TableInfo<$ReimbursementProjectsTable, ReimbursementProjectRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReimbursementProjectsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 36,
      maxTextLength: 36,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 120,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ProjectStatus, String> status =
      GeneratedColumn<String>(
        'status',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('draft'),
      ).withConverter<ProjectStatus>(
        $ReimbursementProjectsTable.$converterstatus,
      );
  static const VerificationMeta _baseCurrencyMeta = const VerificationMeta(
    'baseCurrency',
  );
  @override
  late final GeneratedColumn<String> baseCurrency = GeneratedColumn<String>(
    'base_currency',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 3,
      maxTextLength: 3,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _budgetMinorMeta = const VerificationMeta(
    'budgetMinor',
  );
  @override
  late final GeneratedColumn<int> budgetMinor = GeneratedColumn<int>(
    'budget_minor',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deadlineAtMeta = const VerificationMeta(
    'deadlineAt',
  );
  @override
  late final GeneratedColumn<int> deadlineAt = GeneratedColumn<int>(
    'deadline_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _submittedAtMeta = const VerificationMeta(
    'submittedAt',
  );
  @override
  late final GeneratedColumn<int> submittedAt = GeneratedColumn<int>(
    'submitted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reimbursedAtMeta = const VerificationMeta(
    'reimbursedAt',
  );
  @override
  late final GeneratedColumn<int> reimbursedAt = GeneratedColumn<int>(
    'reimbursed_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deadlineRemindDaysMeta =
      const VerificationMeta('deadlineRemindDays');
  @override
  late final GeneratedColumn<int> deadlineRemindDays = GeneratedColumn<int>(
    'deadline_remind_days',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(3),
  );
  static const VerificationMeta _unpaidFollowUpDaysMeta =
      const VerificationMeta('unpaidFollowUpDays');
  @override
  late final GeneratedColumn<int> unpaidFollowUpDays = GeneratedColumn<int>(
    'unpaid_follow_up_days',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(15),
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    status,
    baseCurrency,
    budgetMinor,
    deadlineAt,
    submittedAt,
    reimbursedAt,
    deadlineRemindDays,
    unpaidFollowUpDays,
    notes,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reimbursement_projects';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReimbursementProjectRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('base_currency')) {
      context.handle(
        _baseCurrencyMeta,
        baseCurrency.isAcceptableOrUnknown(
          data['base_currency']!,
          _baseCurrencyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_baseCurrencyMeta);
    }
    if (data.containsKey('budget_minor')) {
      context.handle(
        _budgetMinorMeta,
        budgetMinor.isAcceptableOrUnknown(
          data['budget_minor']!,
          _budgetMinorMeta,
        ),
      );
    }
    if (data.containsKey('deadline_at')) {
      context.handle(
        _deadlineAtMeta,
        deadlineAt.isAcceptableOrUnknown(data['deadline_at']!, _deadlineAtMeta),
      );
    }
    if (data.containsKey('submitted_at')) {
      context.handle(
        _submittedAtMeta,
        submittedAt.isAcceptableOrUnknown(
          data['submitted_at']!,
          _submittedAtMeta,
        ),
      );
    }
    if (data.containsKey('reimbursed_at')) {
      context.handle(
        _reimbursedAtMeta,
        reimbursedAt.isAcceptableOrUnknown(
          data['reimbursed_at']!,
          _reimbursedAtMeta,
        ),
      );
    }
    if (data.containsKey('deadline_remind_days')) {
      context.handle(
        _deadlineRemindDaysMeta,
        deadlineRemindDays.isAcceptableOrUnknown(
          data['deadline_remind_days']!,
          _deadlineRemindDaysMeta,
        ),
      );
    }
    if (data.containsKey('unpaid_follow_up_days')) {
      context.handle(
        _unpaidFollowUpDaysMeta,
        unpaidFollowUpDays.isAcceptableOrUnknown(
          data['unpaid_follow_up_days']!,
          _unpaidFollowUpDaysMeta,
        ),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ReimbursementProjectRow map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReimbursementProjectRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      status: $ReimbursementProjectsTable.$converterstatus.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}status'],
        )!,
      ),
      baseCurrency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}base_currency'],
      )!,
      budgetMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}budget_minor'],
      ),
      deadlineAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deadline_at'],
      ),
      submittedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}submitted_at'],
      ),
      reimbursedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reimbursed_at'],
      ),
      deadlineRemindDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deadline_remind_days'],
      )!,
      unpaidFollowUpDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}unpaid_follow_up_days'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ReimbursementProjectsTable createAlias(String alias) {
    return $ReimbursementProjectsTable(attachedDatabase, alias);
  }

  static TypeConverter<ProjectStatus, String> $converterstatus =
      const ProjectStatusConverter();
}

class ReimbursementProjectRow extends DataClass
    implements Insertable<ReimbursementProjectRow> {
  /// UUID v4 (lowercase 36 chars).
  final String id;
  final String title;
  final ProjectStatus status;

  /// ISO 4217 uppercase 3-letter code, e.g. 'CNY', 'USD'.
  final String baseCurrency;

  /// Optional budget cap in baseCurrency minor units (strictly integer, >= 0).
  final int? budgetMinor;

  /// UTC midnight epoch_ms of submission deadline.
  final int? deadlineAt;

  /// UTC instant epoch_ms when transitioned to 'submitted'.
  final int? submittedAt;

  /// UTC instant epoch_ms when transitioned to 'reimbursed'.
  final int? reimbursedAt;

  /// Days before deadlineAt to remind user when draft/pending.
  final int deadlineRemindDays;

  /// Days after submittedAt to remind user if still not reimbursed.
  final int unpaidFollowUpDays;
  final String notes;
  final int createdAt;
  final int updatedAt;
  const ReimbursementProjectRow({
    required this.id,
    required this.title,
    required this.status,
    required this.baseCurrency,
    this.budgetMinor,
    this.deadlineAt,
    this.submittedAt,
    this.reimbursedAt,
    required this.deadlineRemindDays,
    required this.unpaidFollowUpDays,
    required this.notes,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    {
      map['status'] = Variable<String>(
        $ReimbursementProjectsTable.$converterstatus.toSql(status),
      );
    }
    map['base_currency'] = Variable<String>(baseCurrency);
    if (!nullToAbsent || budgetMinor != null) {
      map['budget_minor'] = Variable<int>(budgetMinor);
    }
    if (!nullToAbsent || deadlineAt != null) {
      map['deadline_at'] = Variable<int>(deadlineAt);
    }
    if (!nullToAbsent || submittedAt != null) {
      map['submitted_at'] = Variable<int>(submittedAt);
    }
    if (!nullToAbsent || reimbursedAt != null) {
      map['reimbursed_at'] = Variable<int>(reimbursedAt);
    }
    map['deadline_remind_days'] = Variable<int>(deadlineRemindDays);
    map['unpaid_follow_up_days'] = Variable<int>(unpaidFollowUpDays);
    map['notes'] = Variable<String>(notes);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  ReimbursementProjectsCompanion toCompanion(bool nullToAbsent) {
    return ReimbursementProjectsCompanion(
      id: Value(id),
      title: Value(title),
      status: Value(status),
      baseCurrency: Value(baseCurrency),
      budgetMinor: budgetMinor == null && nullToAbsent
          ? const Value.absent()
          : Value(budgetMinor),
      deadlineAt: deadlineAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deadlineAt),
      submittedAt: submittedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(submittedAt),
      reimbursedAt: reimbursedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(reimbursedAt),
      deadlineRemindDays: Value(deadlineRemindDays),
      unpaidFollowUpDays: Value(unpaidFollowUpDays),
      notes: Value(notes),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory ReimbursementProjectRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReimbursementProjectRow(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      status: serializer.fromJson<ProjectStatus>(json['status']),
      baseCurrency: serializer.fromJson<String>(json['baseCurrency']),
      budgetMinor: serializer.fromJson<int?>(json['budgetMinor']),
      deadlineAt: serializer.fromJson<int?>(json['deadlineAt']),
      submittedAt: serializer.fromJson<int?>(json['submittedAt']),
      reimbursedAt: serializer.fromJson<int?>(json['reimbursedAt']),
      deadlineRemindDays: serializer.fromJson<int>(json['deadlineRemindDays']),
      unpaidFollowUpDays: serializer.fromJson<int>(json['unpaidFollowUpDays']),
      notes: serializer.fromJson<String>(json['notes']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'status': serializer.toJson<ProjectStatus>(status),
      'baseCurrency': serializer.toJson<String>(baseCurrency),
      'budgetMinor': serializer.toJson<int?>(budgetMinor),
      'deadlineAt': serializer.toJson<int?>(deadlineAt),
      'submittedAt': serializer.toJson<int?>(submittedAt),
      'reimbursedAt': serializer.toJson<int?>(reimbursedAt),
      'deadlineRemindDays': serializer.toJson<int>(deadlineRemindDays),
      'unpaidFollowUpDays': serializer.toJson<int>(unpaidFollowUpDays),
      'notes': serializer.toJson<String>(notes),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  ReimbursementProjectRow copyWith({
    String? id,
    String? title,
    ProjectStatus? status,
    String? baseCurrency,
    Value<int?> budgetMinor = const Value.absent(),
    Value<int?> deadlineAt = const Value.absent(),
    Value<int?> submittedAt = const Value.absent(),
    Value<int?> reimbursedAt = const Value.absent(),
    int? deadlineRemindDays,
    int? unpaidFollowUpDays,
    String? notes,
    int? createdAt,
    int? updatedAt,
  }) => ReimbursementProjectRow(
    id: id ?? this.id,
    title: title ?? this.title,
    status: status ?? this.status,
    baseCurrency: baseCurrency ?? this.baseCurrency,
    budgetMinor: budgetMinor.present ? budgetMinor.value : this.budgetMinor,
    deadlineAt: deadlineAt.present ? deadlineAt.value : this.deadlineAt,
    submittedAt: submittedAt.present ? submittedAt.value : this.submittedAt,
    reimbursedAt: reimbursedAt.present ? reimbursedAt.value : this.reimbursedAt,
    deadlineRemindDays: deadlineRemindDays ?? this.deadlineRemindDays,
    unpaidFollowUpDays: unpaidFollowUpDays ?? this.unpaidFollowUpDays,
    notes: notes ?? this.notes,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ReimbursementProjectRow copyWithCompanion(
    ReimbursementProjectsCompanion data,
  ) {
    return ReimbursementProjectRow(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      status: data.status.present ? data.status.value : this.status,
      baseCurrency: data.baseCurrency.present
          ? data.baseCurrency.value
          : this.baseCurrency,
      budgetMinor: data.budgetMinor.present
          ? data.budgetMinor.value
          : this.budgetMinor,
      deadlineAt: data.deadlineAt.present
          ? data.deadlineAt.value
          : this.deadlineAt,
      submittedAt: data.submittedAt.present
          ? data.submittedAt.value
          : this.submittedAt,
      reimbursedAt: data.reimbursedAt.present
          ? data.reimbursedAt.value
          : this.reimbursedAt,
      deadlineRemindDays: data.deadlineRemindDays.present
          ? data.deadlineRemindDays.value
          : this.deadlineRemindDays,
      unpaidFollowUpDays: data.unpaidFollowUpDays.present
          ? data.unpaidFollowUpDays.value
          : this.unpaidFollowUpDays,
      notes: data.notes.present ? data.notes.value : this.notes,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReimbursementProjectRow(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('status: $status, ')
          ..write('baseCurrency: $baseCurrency, ')
          ..write('budgetMinor: $budgetMinor, ')
          ..write('deadlineAt: $deadlineAt, ')
          ..write('submittedAt: $submittedAt, ')
          ..write('reimbursedAt: $reimbursedAt, ')
          ..write('deadlineRemindDays: $deadlineRemindDays, ')
          ..write('unpaidFollowUpDays: $unpaidFollowUpDays, ')
          ..write('notes: $notes, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    status,
    baseCurrency,
    budgetMinor,
    deadlineAt,
    submittedAt,
    reimbursedAt,
    deadlineRemindDays,
    unpaidFollowUpDays,
    notes,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReimbursementProjectRow &&
          other.id == this.id &&
          other.title == this.title &&
          other.status == this.status &&
          other.baseCurrency == this.baseCurrency &&
          other.budgetMinor == this.budgetMinor &&
          other.deadlineAt == this.deadlineAt &&
          other.submittedAt == this.submittedAt &&
          other.reimbursedAt == this.reimbursedAt &&
          other.deadlineRemindDays == this.deadlineRemindDays &&
          other.unpaidFollowUpDays == this.unpaidFollowUpDays &&
          other.notes == this.notes &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class ReimbursementProjectsCompanion
    extends UpdateCompanion<ReimbursementProjectRow> {
  final Value<String> id;
  final Value<String> title;
  final Value<ProjectStatus> status;
  final Value<String> baseCurrency;
  final Value<int?> budgetMinor;
  final Value<int?> deadlineAt;
  final Value<int?> submittedAt;
  final Value<int?> reimbursedAt;
  final Value<int> deadlineRemindDays;
  final Value<int> unpaidFollowUpDays;
  final Value<String> notes;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const ReimbursementProjectsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.status = const Value.absent(),
    this.baseCurrency = const Value.absent(),
    this.budgetMinor = const Value.absent(),
    this.deadlineAt = const Value.absent(),
    this.submittedAt = const Value.absent(),
    this.reimbursedAt = const Value.absent(),
    this.deadlineRemindDays = const Value.absent(),
    this.unpaidFollowUpDays = const Value.absent(),
    this.notes = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReimbursementProjectsCompanion.insert({
    required String id,
    required String title,
    this.status = const Value.absent(),
    required String baseCurrency,
    this.budgetMinor = const Value.absent(),
    this.deadlineAt = const Value.absent(),
    this.submittedAt = const Value.absent(),
    this.reimbursedAt = const Value.absent(),
    this.deadlineRemindDays = const Value.absent(),
    this.unpaidFollowUpDays = const Value.absent(),
    this.notes = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       baseCurrency = Value(baseCurrency),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<ReimbursementProjectRow> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? status,
    Expression<String>? baseCurrency,
    Expression<int>? budgetMinor,
    Expression<int>? deadlineAt,
    Expression<int>? submittedAt,
    Expression<int>? reimbursedAt,
    Expression<int>? deadlineRemindDays,
    Expression<int>? unpaidFollowUpDays,
    Expression<String>? notes,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (status != null) 'status': status,
      if (baseCurrency != null) 'base_currency': baseCurrency,
      if (budgetMinor != null) 'budget_minor': budgetMinor,
      if (deadlineAt != null) 'deadline_at': deadlineAt,
      if (submittedAt != null) 'submitted_at': submittedAt,
      if (reimbursedAt != null) 'reimbursed_at': reimbursedAt,
      if (deadlineRemindDays != null)
        'deadline_remind_days': deadlineRemindDays,
      if (unpaidFollowUpDays != null)
        'unpaid_follow_up_days': unpaidFollowUpDays,
      if (notes != null) 'notes': notes,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReimbursementProjectsCompanion copyWith({
    Value<String>? id,
    Value<String>? title,
    Value<ProjectStatus>? status,
    Value<String>? baseCurrency,
    Value<int?>? budgetMinor,
    Value<int?>? deadlineAt,
    Value<int?>? submittedAt,
    Value<int?>? reimbursedAt,
    Value<int>? deadlineRemindDays,
    Value<int>? unpaidFollowUpDays,
    Value<String>? notes,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return ReimbursementProjectsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      status: status ?? this.status,
      baseCurrency: baseCurrency ?? this.baseCurrency,
      budgetMinor: budgetMinor ?? this.budgetMinor,
      deadlineAt: deadlineAt ?? this.deadlineAt,
      submittedAt: submittedAt ?? this.submittedAt,
      reimbursedAt: reimbursedAt ?? this.reimbursedAt,
      deadlineRemindDays: deadlineRemindDays ?? this.deadlineRemindDays,
      unpaidFollowUpDays: unpaidFollowUpDays ?? this.unpaidFollowUpDays,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(
        $ReimbursementProjectsTable.$converterstatus.toSql(status.value),
      );
    }
    if (baseCurrency.present) {
      map['base_currency'] = Variable<String>(baseCurrency.value);
    }
    if (budgetMinor.present) {
      map['budget_minor'] = Variable<int>(budgetMinor.value);
    }
    if (deadlineAt.present) {
      map['deadline_at'] = Variable<int>(deadlineAt.value);
    }
    if (submittedAt.present) {
      map['submitted_at'] = Variable<int>(submittedAt.value);
    }
    if (reimbursedAt.present) {
      map['reimbursed_at'] = Variable<int>(reimbursedAt.value);
    }
    if (deadlineRemindDays.present) {
      map['deadline_remind_days'] = Variable<int>(deadlineRemindDays.value);
    }
    if (unpaidFollowUpDays.present) {
      map['unpaid_follow_up_days'] = Variable<int>(unpaidFollowUpDays.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReimbursementProjectsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('status: $status, ')
          ..write('baseCurrency: $baseCurrency, ')
          ..write('budgetMinor: $budgetMinor, ')
          ..write('deadlineAt: $deadlineAt, ')
          ..write('submittedAt: $submittedAt, ')
          ..write('reimbursedAt: $reimbursedAt, ')
          ..write('deadlineRemindDays: $deadlineRemindDays, ')
          ..write('unpaidFollowUpDays: $unpaidFollowUpDays, ')
          ..write('notes: $notes, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ExpenseItemsTable extends ExpenseItems
    with TableInfo<$ExpenseItemsTable, ExpenseItemRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExpenseItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 36,
      maxTextLength: 36,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _projectIdMeta = const VerificationMeta(
    'projectId',
  );
  @override
  late final GeneratedColumn<String> projectId = GeneratedColumn<String>(
    'project_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES reimbursement_projects (id) ON UPDATE CASCADE ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _amountMinorMeta = const VerificationMeta(
    'amountMinor',
  );
  @override
  late final GeneratedColumn<int> amountMinor = GeneratedColumn<int>(
    'amount_minor',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currencyMeta = const VerificationMeta(
    'currency',
  );
  @override
  late final GeneratedColumn<String> currency = GeneratedColumn<String>(
    'currency',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 3,
      maxTextLength: 3,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _exchangeRateMicrosMeta =
      const VerificationMeta('exchangeRateMicros');
  @override
  late final GeneratedColumn<int> exchangeRateMicros = GeneratedColumn<int>(
    'exchange_rate_micros',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1000000),
  );
  static const VerificationMeta _convertedAmountMinorMeta =
      const VerificationMeta('convertedAmountMinor');
  @override
  late final GeneratedColumn<int> convertedAmountMinor = GeneratedColumn<int>(
    'converted_amount_minor',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _incurredAtMeta = const VerificationMeta(
    'incurredAt',
  );
  @override
  late final GeneratedColumn<int> incurredAt = GeneratedColumn<int>(
    'incurred_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _merchantMeta = const VerificationMeta(
    'merchant',
  );
  @override
  late final GeneratedColumn<String> merchant = GeneratedColumn<String>(
    'merchant',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 0,
      maxTextLength: 200,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _merchantNormalizedMeta =
      const VerificationMeta('merchantNormalized');
  @override
  late final GeneratedColumn<String> merchantNormalized =
      GeneratedColumn<String>(
        'merchant_normalized',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant(''),
      );
  @override
  late final GeneratedColumnWithTypeConverter<ExpenseCategory, String>
  category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('other'),
  ).withConverter<ExpenseCategory>($ExpenseItemsTable.$convertercategory);
  static const VerificationMeta _invoiceNumberMeta = const VerificationMeta(
    'invoiceNumber',
  );
  @override
  late final GeneratedColumn<String> invoiceNumber = GeneratedColumn<String>(
    'invoice_number',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _invoiceCodeMeta = const VerificationMeta(
    'invoiceCode',
  );
  @override
  late final GeneratedColumn<String> invoiceCode = GeneratedColumn<String>(
    'invoice_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _invoiceNumberNormalizedMeta =
      const VerificationMeta('invoiceNumberNormalized');
  @override
  late final GeneratedColumn<String> invoiceNumberNormalized =
      GeneratedColumn<String>(
        'invoice_number_normalized',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _ocrRawTextMeta = const VerificationMeta(
    'ocrRawText',
  );
  @override
  late final GeneratedColumn<String> ocrRawText = GeneratedColumn<String>(
    'ocr_raw_text',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ocrVerifiedMeta = const VerificationMeta(
    'ocrVerified',
  );
  @override
  late final GeneratedColumn<bool> ocrVerified = GeneratedColumn<bool>(
    'ocr_verified',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("ocr_verified" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _duplicateWarningDismissedMeta =
      const VerificationMeta('duplicateWarningDismissed');
  @override
  late final GeneratedColumn<bool> duplicateWarningDismissed =
      GeneratedColumn<bool>(
        'duplicate_warning_dismissed',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("duplicate_warning_dismissed" IN (0, 1))',
        ),
        defaultValue: const Constant(false),
      );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    projectId,
    amountMinor,
    currency,
    exchangeRateMicros,
    convertedAmountMinor,
    incurredAt,
    merchant,
    merchantNormalized,
    category,
    invoiceNumber,
    invoiceCode,
    invoiceNumberNormalized,
    ocrRawText,
    ocrVerified,
    duplicateWarningDismissed,
    notes,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'expense_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<ExpenseItemRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('project_id')) {
      context.handle(
        _projectIdMeta,
        projectId.isAcceptableOrUnknown(data['project_id']!, _projectIdMeta),
      );
    } else if (isInserting) {
      context.missing(_projectIdMeta);
    }
    if (data.containsKey('amount_minor')) {
      context.handle(
        _amountMinorMeta,
        amountMinor.isAcceptableOrUnknown(
          data['amount_minor']!,
          _amountMinorMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_amountMinorMeta);
    }
    if (data.containsKey('currency')) {
      context.handle(
        _currencyMeta,
        currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta),
      );
    } else if (isInserting) {
      context.missing(_currencyMeta);
    }
    if (data.containsKey('exchange_rate_micros')) {
      context.handle(
        _exchangeRateMicrosMeta,
        exchangeRateMicros.isAcceptableOrUnknown(
          data['exchange_rate_micros']!,
          _exchangeRateMicrosMeta,
        ),
      );
    }
    if (data.containsKey('converted_amount_minor')) {
      context.handle(
        _convertedAmountMinorMeta,
        convertedAmountMinor.isAcceptableOrUnknown(
          data['converted_amount_minor']!,
          _convertedAmountMinorMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_convertedAmountMinorMeta);
    }
    if (data.containsKey('incurred_at')) {
      context.handle(
        _incurredAtMeta,
        incurredAt.isAcceptableOrUnknown(data['incurred_at']!, _incurredAtMeta),
      );
    } else if (isInserting) {
      context.missing(_incurredAtMeta);
    }
    if (data.containsKey('merchant')) {
      context.handle(
        _merchantMeta,
        merchant.isAcceptableOrUnknown(data['merchant']!, _merchantMeta),
      );
    }
    if (data.containsKey('merchant_normalized')) {
      context.handle(
        _merchantNormalizedMeta,
        merchantNormalized.isAcceptableOrUnknown(
          data['merchant_normalized']!,
          _merchantNormalizedMeta,
        ),
      );
    }
    if (data.containsKey('invoice_number')) {
      context.handle(
        _invoiceNumberMeta,
        invoiceNumber.isAcceptableOrUnknown(
          data['invoice_number']!,
          _invoiceNumberMeta,
        ),
      );
    }
    if (data.containsKey('invoice_code')) {
      context.handle(
        _invoiceCodeMeta,
        invoiceCode.isAcceptableOrUnknown(
          data['invoice_code']!,
          _invoiceCodeMeta,
        ),
      );
    }
    if (data.containsKey('invoice_number_normalized')) {
      context.handle(
        _invoiceNumberNormalizedMeta,
        invoiceNumberNormalized.isAcceptableOrUnknown(
          data['invoice_number_normalized']!,
          _invoiceNumberNormalizedMeta,
        ),
      );
    }
    if (data.containsKey('ocr_raw_text')) {
      context.handle(
        _ocrRawTextMeta,
        ocrRawText.isAcceptableOrUnknown(
          data['ocr_raw_text']!,
          _ocrRawTextMeta,
        ),
      );
    }
    if (data.containsKey('ocr_verified')) {
      context.handle(
        _ocrVerifiedMeta,
        ocrVerified.isAcceptableOrUnknown(
          data['ocr_verified']!,
          _ocrVerifiedMeta,
        ),
      );
    }
    if (data.containsKey('duplicate_warning_dismissed')) {
      context.handle(
        _duplicateWarningDismissedMeta,
        duplicateWarningDismissed.isAcceptableOrUnknown(
          data['duplicate_warning_dismissed']!,
          _duplicateWarningDismissedMeta,
        ),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ExpenseItemRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ExpenseItemRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      projectId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}project_id'],
      )!,
      amountMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_minor'],
      )!,
      currency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency'],
      )!,
      exchangeRateMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}exchange_rate_micros'],
      )!,
      convertedAmountMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}converted_amount_minor'],
      )!,
      incurredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}incurred_at'],
      )!,
      merchant: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}merchant'],
      )!,
      merchantNormalized: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}merchant_normalized'],
      )!,
      category: $ExpenseItemsTable.$convertercategory.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}category'],
        )!,
      ),
      invoiceNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}invoice_number'],
      ),
      invoiceCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}invoice_code'],
      ),
      invoiceNumberNormalized: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}invoice_number_normalized'],
      ),
      ocrRawText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ocr_raw_text'],
      ),
      ocrVerified: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}ocr_verified'],
      )!,
      duplicateWarningDismissed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}duplicate_warning_dismissed'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ExpenseItemsTable createAlias(String alias) {
    return $ExpenseItemsTable(attachedDatabase, alias);
  }

  static TypeConverter<ExpenseCategory, String> $convertercategory =
      const ExpenseCategoryConverter();
}

class ExpenseItemRow extends DataClass implements Insertable<ExpenseItemRow> {
  final String id;
  final String projectId;

  /// Strictly integer minor units (> 0) in [currency]. NEVER double.
  final int amountMinor;

  /// ISO 4217 uppercase 3-letter code.
  final String currency;

  /// Fixed-point exchange rate scaled by 1_000_000 (1_000_000 == 1.000000).
  /// Converts 1 unit of [currency] -> project.baseCurrency.
  final int exchangeRateMicros;

  /// Exact pre-computed integer minor units in parent project.baseCurrency.
  final int convertedAmountMinor;

  /// UTC midnight epoch_ms of the receipt/expense calendar date.
  final int incurredAt;
  final String merchant;

  /// Normalized merchant name for fast probable-duplicate matching.
  final String merchantNormalized;
  final ExpenseCategory category;

  /// Raw trimmed invoice number (e.g. 20-digit CN e-invoice or 8-digit VAT no.).
  final String? invoiceNumber;

  /// Optional 10- or 12-digit legacy Chinese VAT invoice code.
  final String? invoiceCode;

  /// Uppercase alphanumeric-only invoice number for partial index lookup.
  final String? invoiceNumberNormalized;
  final String? ocrRawText;
  final bool ocrVerified;

  /// True if user explicitly acknowledged and kept a suspected duplicate.
  final bool duplicateWarningDismissed;
  final String notes;
  final int createdAt;
  final int updatedAt;
  const ExpenseItemRow({
    required this.id,
    required this.projectId,
    required this.amountMinor,
    required this.currency,
    required this.exchangeRateMicros,
    required this.convertedAmountMinor,
    required this.incurredAt,
    required this.merchant,
    required this.merchantNormalized,
    required this.category,
    this.invoiceNumber,
    this.invoiceCode,
    this.invoiceNumberNormalized,
    this.ocrRawText,
    required this.ocrVerified,
    required this.duplicateWarningDismissed,
    required this.notes,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['project_id'] = Variable<String>(projectId);
    map['amount_minor'] = Variable<int>(amountMinor);
    map['currency'] = Variable<String>(currency);
    map['exchange_rate_micros'] = Variable<int>(exchangeRateMicros);
    map['converted_amount_minor'] = Variable<int>(convertedAmountMinor);
    map['incurred_at'] = Variable<int>(incurredAt);
    map['merchant'] = Variable<String>(merchant);
    map['merchant_normalized'] = Variable<String>(merchantNormalized);
    {
      map['category'] = Variable<String>(
        $ExpenseItemsTable.$convertercategory.toSql(category),
      );
    }
    if (!nullToAbsent || invoiceNumber != null) {
      map['invoice_number'] = Variable<String>(invoiceNumber);
    }
    if (!nullToAbsent || invoiceCode != null) {
      map['invoice_code'] = Variable<String>(invoiceCode);
    }
    if (!nullToAbsent || invoiceNumberNormalized != null) {
      map['invoice_number_normalized'] = Variable<String>(
        invoiceNumberNormalized,
      );
    }
    if (!nullToAbsent || ocrRawText != null) {
      map['ocr_raw_text'] = Variable<String>(ocrRawText);
    }
    map['ocr_verified'] = Variable<bool>(ocrVerified);
    map['duplicate_warning_dismissed'] = Variable<bool>(
      duplicateWarningDismissed,
    );
    map['notes'] = Variable<String>(notes);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  ExpenseItemsCompanion toCompanion(bool nullToAbsent) {
    return ExpenseItemsCompanion(
      id: Value(id),
      projectId: Value(projectId),
      amountMinor: Value(amountMinor),
      currency: Value(currency),
      exchangeRateMicros: Value(exchangeRateMicros),
      convertedAmountMinor: Value(convertedAmountMinor),
      incurredAt: Value(incurredAt),
      merchant: Value(merchant),
      merchantNormalized: Value(merchantNormalized),
      category: Value(category),
      invoiceNumber: invoiceNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(invoiceNumber),
      invoiceCode: invoiceCode == null && nullToAbsent
          ? const Value.absent()
          : Value(invoiceCode),
      invoiceNumberNormalized: invoiceNumberNormalized == null && nullToAbsent
          ? const Value.absent()
          : Value(invoiceNumberNormalized),
      ocrRawText: ocrRawText == null && nullToAbsent
          ? const Value.absent()
          : Value(ocrRawText),
      ocrVerified: Value(ocrVerified),
      duplicateWarningDismissed: Value(duplicateWarningDismissed),
      notes: Value(notes),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory ExpenseItemRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ExpenseItemRow(
      id: serializer.fromJson<String>(json['id']),
      projectId: serializer.fromJson<String>(json['projectId']),
      amountMinor: serializer.fromJson<int>(json['amountMinor']),
      currency: serializer.fromJson<String>(json['currency']),
      exchangeRateMicros: serializer.fromJson<int>(json['exchangeRateMicros']),
      convertedAmountMinor: serializer.fromJson<int>(
        json['convertedAmountMinor'],
      ),
      incurredAt: serializer.fromJson<int>(json['incurredAt']),
      merchant: serializer.fromJson<String>(json['merchant']),
      merchantNormalized: serializer.fromJson<String>(
        json['merchantNormalized'],
      ),
      category: serializer.fromJson<ExpenseCategory>(json['category']),
      invoiceNumber: serializer.fromJson<String?>(json['invoiceNumber']),
      invoiceCode: serializer.fromJson<String?>(json['invoiceCode']),
      invoiceNumberNormalized: serializer.fromJson<String?>(
        json['invoiceNumberNormalized'],
      ),
      ocrRawText: serializer.fromJson<String?>(json['ocrRawText']),
      ocrVerified: serializer.fromJson<bool>(json['ocrVerified']),
      duplicateWarningDismissed: serializer.fromJson<bool>(
        json['duplicateWarningDismissed'],
      ),
      notes: serializer.fromJson<String>(json['notes']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'projectId': serializer.toJson<String>(projectId),
      'amountMinor': serializer.toJson<int>(amountMinor),
      'currency': serializer.toJson<String>(currency),
      'exchangeRateMicros': serializer.toJson<int>(exchangeRateMicros),
      'convertedAmountMinor': serializer.toJson<int>(convertedAmountMinor),
      'incurredAt': serializer.toJson<int>(incurredAt),
      'merchant': serializer.toJson<String>(merchant),
      'merchantNormalized': serializer.toJson<String>(merchantNormalized),
      'category': serializer.toJson<ExpenseCategory>(category),
      'invoiceNumber': serializer.toJson<String?>(invoiceNumber),
      'invoiceCode': serializer.toJson<String?>(invoiceCode),
      'invoiceNumberNormalized': serializer.toJson<String?>(
        invoiceNumberNormalized,
      ),
      'ocrRawText': serializer.toJson<String?>(ocrRawText),
      'ocrVerified': serializer.toJson<bool>(ocrVerified),
      'duplicateWarningDismissed': serializer.toJson<bool>(
        duplicateWarningDismissed,
      ),
      'notes': serializer.toJson<String>(notes),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  ExpenseItemRow copyWith({
    String? id,
    String? projectId,
    int? amountMinor,
    String? currency,
    int? exchangeRateMicros,
    int? convertedAmountMinor,
    int? incurredAt,
    String? merchant,
    String? merchantNormalized,
    ExpenseCategory? category,
    Value<String?> invoiceNumber = const Value.absent(),
    Value<String?> invoiceCode = const Value.absent(),
    Value<String?> invoiceNumberNormalized = const Value.absent(),
    Value<String?> ocrRawText = const Value.absent(),
    bool? ocrVerified,
    bool? duplicateWarningDismissed,
    String? notes,
    int? createdAt,
    int? updatedAt,
  }) => ExpenseItemRow(
    id: id ?? this.id,
    projectId: projectId ?? this.projectId,
    amountMinor: amountMinor ?? this.amountMinor,
    currency: currency ?? this.currency,
    exchangeRateMicros: exchangeRateMicros ?? this.exchangeRateMicros,
    convertedAmountMinor: convertedAmountMinor ?? this.convertedAmountMinor,
    incurredAt: incurredAt ?? this.incurredAt,
    merchant: merchant ?? this.merchant,
    merchantNormalized: merchantNormalized ?? this.merchantNormalized,
    category: category ?? this.category,
    invoiceNumber: invoiceNumber.present
        ? invoiceNumber.value
        : this.invoiceNumber,
    invoiceCode: invoiceCode.present ? invoiceCode.value : this.invoiceCode,
    invoiceNumberNormalized: invoiceNumberNormalized.present
        ? invoiceNumberNormalized.value
        : this.invoiceNumberNormalized,
    ocrRawText: ocrRawText.present ? ocrRawText.value : this.ocrRawText,
    ocrVerified: ocrVerified ?? this.ocrVerified,
    duplicateWarningDismissed:
        duplicateWarningDismissed ?? this.duplicateWarningDismissed,
    notes: notes ?? this.notes,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ExpenseItemRow copyWithCompanion(ExpenseItemsCompanion data) {
    return ExpenseItemRow(
      id: data.id.present ? data.id.value : this.id,
      projectId: data.projectId.present ? data.projectId.value : this.projectId,
      amountMinor: data.amountMinor.present
          ? data.amountMinor.value
          : this.amountMinor,
      currency: data.currency.present ? data.currency.value : this.currency,
      exchangeRateMicros: data.exchangeRateMicros.present
          ? data.exchangeRateMicros.value
          : this.exchangeRateMicros,
      convertedAmountMinor: data.convertedAmountMinor.present
          ? data.convertedAmountMinor.value
          : this.convertedAmountMinor,
      incurredAt: data.incurredAt.present
          ? data.incurredAt.value
          : this.incurredAt,
      merchant: data.merchant.present ? data.merchant.value : this.merchant,
      merchantNormalized: data.merchantNormalized.present
          ? data.merchantNormalized.value
          : this.merchantNormalized,
      category: data.category.present ? data.category.value : this.category,
      invoiceNumber: data.invoiceNumber.present
          ? data.invoiceNumber.value
          : this.invoiceNumber,
      invoiceCode: data.invoiceCode.present
          ? data.invoiceCode.value
          : this.invoiceCode,
      invoiceNumberNormalized: data.invoiceNumberNormalized.present
          ? data.invoiceNumberNormalized.value
          : this.invoiceNumberNormalized,
      ocrRawText: data.ocrRawText.present
          ? data.ocrRawText.value
          : this.ocrRawText,
      ocrVerified: data.ocrVerified.present
          ? data.ocrVerified.value
          : this.ocrVerified,
      duplicateWarningDismissed: data.duplicateWarningDismissed.present
          ? data.duplicateWarningDismissed.value
          : this.duplicateWarningDismissed,
      notes: data.notes.present ? data.notes.value : this.notes,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ExpenseItemRow(')
          ..write('id: $id, ')
          ..write('projectId: $projectId, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('currency: $currency, ')
          ..write('exchangeRateMicros: $exchangeRateMicros, ')
          ..write('convertedAmountMinor: $convertedAmountMinor, ')
          ..write('incurredAt: $incurredAt, ')
          ..write('merchant: $merchant, ')
          ..write('merchantNormalized: $merchantNormalized, ')
          ..write('category: $category, ')
          ..write('invoiceNumber: $invoiceNumber, ')
          ..write('invoiceCode: $invoiceCode, ')
          ..write('invoiceNumberNormalized: $invoiceNumberNormalized, ')
          ..write('ocrRawText: $ocrRawText, ')
          ..write('ocrVerified: $ocrVerified, ')
          ..write('duplicateWarningDismissed: $duplicateWarningDismissed, ')
          ..write('notes: $notes, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    projectId,
    amountMinor,
    currency,
    exchangeRateMicros,
    convertedAmountMinor,
    incurredAt,
    merchant,
    merchantNormalized,
    category,
    invoiceNumber,
    invoiceCode,
    invoiceNumberNormalized,
    ocrRawText,
    ocrVerified,
    duplicateWarningDismissed,
    notes,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExpenseItemRow &&
          other.id == this.id &&
          other.projectId == this.projectId &&
          other.amountMinor == this.amountMinor &&
          other.currency == this.currency &&
          other.exchangeRateMicros == this.exchangeRateMicros &&
          other.convertedAmountMinor == this.convertedAmountMinor &&
          other.incurredAt == this.incurredAt &&
          other.merchant == this.merchant &&
          other.merchantNormalized == this.merchantNormalized &&
          other.category == this.category &&
          other.invoiceNumber == this.invoiceNumber &&
          other.invoiceCode == this.invoiceCode &&
          other.invoiceNumberNormalized == this.invoiceNumberNormalized &&
          other.ocrRawText == this.ocrRawText &&
          other.ocrVerified == this.ocrVerified &&
          other.duplicateWarningDismissed == this.duplicateWarningDismissed &&
          other.notes == this.notes &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class ExpenseItemsCompanion extends UpdateCompanion<ExpenseItemRow> {
  final Value<String> id;
  final Value<String> projectId;
  final Value<int> amountMinor;
  final Value<String> currency;
  final Value<int> exchangeRateMicros;
  final Value<int> convertedAmountMinor;
  final Value<int> incurredAt;
  final Value<String> merchant;
  final Value<String> merchantNormalized;
  final Value<ExpenseCategory> category;
  final Value<String?> invoiceNumber;
  final Value<String?> invoiceCode;
  final Value<String?> invoiceNumberNormalized;
  final Value<String?> ocrRawText;
  final Value<bool> ocrVerified;
  final Value<bool> duplicateWarningDismissed;
  final Value<String> notes;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const ExpenseItemsCompanion({
    this.id = const Value.absent(),
    this.projectId = const Value.absent(),
    this.amountMinor = const Value.absent(),
    this.currency = const Value.absent(),
    this.exchangeRateMicros = const Value.absent(),
    this.convertedAmountMinor = const Value.absent(),
    this.incurredAt = const Value.absent(),
    this.merchant = const Value.absent(),
    this.merchantNormalized = const Value.absent(),
    this.category = const Value.absent(),
    this.invoiceNumber = const Value.absent(),
    this.invoiceCode = const Value.absent(),
    this.invoiceNumberNormalized = const Value.absent(),
    this.ocrRawText = const Value.absent(),
    this.ocrVerified = const Value.absent(),
    this.duplicateWarningDismissed = const Value.absent(),
    this.notes = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ExpenseItemsCompanion.insert({
    required String id,
    required String projectId,
    required int amountMinor,
    required String currency,
    this.exchangeRateMicros = const Value.absent(),
    required int convertedAmountMinor,
    required int incurredAt,
    this.merchant = const Value.absent(),
    this.merchantNormalized = const Value.absent(),
    this.category = const Value.absent(),
    this.invoiceNumber = const Value.absent(),
    this.invoiceCode = const Value.absent(),
    this.invoiceNumberNormalized = const Value.absent(),
    this.ocrRawText = const Value.absent(),
    this.ocrVerified = const Value.absent(),
    this.duplicateWarningDismissed = const Value.absent(),
    this.notes = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       projectId = Value(projectId),
       amountMinor = Value(amountMinor),
       currency = Value(currency),
       convertedAmountMinor = Value(convertedAmountMinor),
       incurredAt = Value(incurredAt),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<ExpenseItemRow> custom({
    Expression<String>? id,
    Expression<String>? projectId,
    Expression<int>? amountMinor,
    Expression<String>? currency,
    Expression<int>? exchangeRateMicros,
    Expression<int>? convertedAmountMinor,
    Expression<int>? incurredAt,
    Expression<String>? merchant,
    Expression<String>? merchantNormalized,
    Expression<String>? category,
    Expression<String>? invoiceNumber,
    Expression<String>? invoiceCode,
    Expression<String>? invoiceNumberNormalized,
    Expression<String>? ocrRawText,
    Expression<bool>? ocrVerified,
    Expression<bool>? duplicateWarningDismissed,
    Expression<String>? notes,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (projectId != null) 'project_id': projectId,
      if (amountMinor != null) 'amount_minor': amountMinor,
      if (currency != null) 'currency': currency,
      if (exchangeRateMicros != null)
        'exchange_rate_micros': exchangeRateMicros,
      if (convertedAmountMinor != null)
        'converted_amount_minor': convertedAmountMinor,
      if (incurredAt != null) 'incurred_at': incurredAt,
      if (merchant != null) 'merchant': merchant,
      if (merchantNormalized != null) 'merchant_normalized': merchantNormalized,
      if (category != null) 'category': category,
      if (invoiceNumber != null) 'invoice_number': invoiceNumber,
      if (invoiceCode != null) 'invoice_code': invoiceCode,
      if (invoiceNumberNormalized != null)
        'invoice_number_normalized': invoiceNumberNormalized,
      if (ocrRawText != null) 'ocr_raw_text': ocrRawText,
      if (ocrVerified != null) 'ocr_verified': ocrVerified,
      if (duplicateWarningDismissed != null)
        'duplicate_warning_dismissed': duplicateWarningDismissed,
      if (notes != null) 'notes': notes,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ExpenseItemsCompanion copyWith({
    Value<String>? id,
    Value<String>? projectId,
    Value<int>? amountMinor,
    Value<String>? currency,
    Value<int>? exchangeRateMicros,
    Value<int>? convertedAmountMinor,
    Value<int>? incurredAt,
    Value<String>? merchant,
    Value<String>? merchantNormalized,
    Value<ExpenseCategory>? category,
    Value<String?>? invoiceNumber,
    Value<String?>? invoiceCode,
    Value<String?>? invoiceNumberNormalized,
    Value<String?>? ocrRawText,
    Value<bool>? ocrVerified,
    Value<bool>? duplicateWarningDismissed,
    Value<String>? notes,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return ExpenseItemsCompanion(
      id: id ?? this.id,
      projectId: projectId ?? this.projectId,
      amountMinor: amountMinor ?? this.amountMinor,
      currency: currency ?? this.currency,
      exchangeRateMicros: exchangeRateMicros ?? this.exchangeRateMicros,
      convertedAmountMinor: convertedAmountMinor ?? this.convertedAmountMinor,
      incurredAt: incurredAt ?? this.incurredAt,
      merchant: merchant ?? this.merchant,
      merchantNormalized: merchantNormalized ?? this.merchantNormalized,
      category: category ?? this.category,
      invoiceNumber: invoiceNumber ?? this.invoiceNumber,
      invoiceCode: invoiceCode ?? this.invoiceCode,
      invoiceNumberNormalized:
          invoiceNumberNormalized ?? this.invoiceNumberNormalized,
      ocrRawText: ocrRawText ?? this.ocrRawText,
      ocrVerified: ocrVerified ?? this.ocrVerified,
      duplicateWarningDismissed:
          duplicateWarningDismissed ?? this.duplicateWarningDismissed,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (projectId.present) {
      map['project_id'] = Variable<String>(projectId.value);
    }
    if (amountMinor.present) {
      map['amount_minor'] = Variable<int>(amountMinor.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    if (exchangeRateMicros.present) {
      map['exchange_rate_micros'] = Variable<int>(exchangeRateMicros.value);
    }
    if (convertedAmountMinor.present) {
      map['converted_amount_minor'] = Variable<int>(convertedAmountMinor.value);
    }
    if (incurredAt.present) {
      map['incurred_at'] = Variable<int>(incurredAt.value);
    }
    if (merchant.present) {
      map['merchant'] = Variable<String>(merchant.value);
    }
    if (merchantNormalized.present) {
      map['merchant_normalized'] = Variable<String>(merchantNormalized.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(
        $ExpenseItemsTable.$convertercategory.toSql(category.value),
      );
    }
    if (invoiceNumber.present) {
      map['invoice_number'] = Variable<String>(invoiceNumber.value);
    }
    if (invoiceCode.present) {
      map['invoice_code'] = Variable<String>(invoiceCode.value);
    }
    if (invoiceNumberNormalized.present) {
      map['invoice_number_normalized'] = Variable<String>(
        invoiceNumberNormalized.value,
      );
    }
    if (ocrRawText.present) {
      map['ocr_raw_text'] = Variable<String>(ocrRawText.value);
    }
    if (ocrVerified.present) {
      map['ocr_verified'] = Variable<bool>(ocrVerified.value);
    }
    if (duplicateWarningDismissed.present) {
      map['duplicate_warning_dismissed'] = Variable<bool>(
        duplicateWarningDismissed.value,
      );
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExpenseItemsCompanion(')
          ..write('id: $id, ')
          ..write('projectId: $projectId, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('currency: $currency, ')
          ..write('exchangeRateMicros: $exchangeRateMicros, ')
          ..write('convertedAmountMinor: $convertedAmountMinor, ')
          ..write('incurredAt: $incurredAt, ')
          ..write('merchant: $merchant, ')
          ..write('merchantNormalized: $merchantNormalized, ')
          ..write('category: $category, ')
          ..write('invoiceNumber: $invoiceNumber, ')
          ..write('invoiceCode: $invoiceCode, ')
          ..write('invoiceNumberNormalized: $invoiceNumberNormalized, ')
          ..write('ocrRawText: $ocrRawText, ')
          ..write('ocrVerified: $ocrVerified, ')
          ..write('duplicateWarningDismissed: $duplicateWarningDismissed, ')
          ..write('notes: $notes, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AttachmentFilesTable extends AttachmentFiles
    with TableInfo<$AttachmentFilesTable, AttachmentFileRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AttachmentFilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 36,
      maxTextLength: 36,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _expenseIdMeta = const VerificationMeta(
    'expenseId',
  );
  @override
  late final GeneratedColumn<String> expenseId = GeneratedColumn<String>(
    'expense_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES expense_items (id) ON UPDATE CASCADE ON DELETE CASCADE',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<AttachmentFileType, String>
  fileType = GeneratedColumn<String>(
    'file_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<AttachmentFileType>($AttachmentFilesTable.$converterfileType);
  static const VerificationMeta _mimeTypeMeta = const VerificationMeta(
    'mimeType',
  );
  @override
  late final GeneratedColumn<String> mimeType = GeneratedColumn<String>(
    'mime_type',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 3,
      maxTextLength: 100,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _localRelPathMeta = const VerificationMeta(
    'localRelPath',
  );
  @override
  late final GeneratedColumn<String> localRelPath = GeneratedColumn<String>(
    'local_rel_path',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 512,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originalFilenameMeta = const VerificationMeta(
    'originalFilename',
  );
  @override
  late final GeneratedColumn<String> originalFilename = GeneratedColumn<String>(
    'original_filename',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _sha256HashMeta = const VerificationMeta(
    'sha256Hash',
  );
  @override
  late final GeneratedColumn<String> sha256Hash = GeneratedColumn<String>(
    'sha256_hash',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 64,
      maxTextLength: 64,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fileSizeBytesMeta = const VerificationMeta(
    'fileSizeBytes',
  );
  @override
  late final GeneratedColumn<int> fileSizeBytes = GeneratedColumn<int>(
    'file_size_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pageCountMeta = const VerificationMeta(
    'pageCount',
  );
  @override
  late final GeneratedColumn<int> pageCount = GeneratedColumn<int>(
    'page_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    expenseId,
    fileType,
    mimeType,
    localRelPath,
    originalFilename,
    sha256Hash,
    fileSizeBytes,
    pageCount,
    sortOrder,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'attachment_files';
  @override
  VerificationContext validateIntegrity(
    Insertable<AttachmentFileRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('expense_id')) {
      context.handle(
        _expenseIdMeta,
        expenseId.isAcceptableOrUnknown(data['expense_id']!, _expenseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_expenseIdMeta);
    }
    if (data.containsKey('mime_type')) {
      context.handle(
        _mimeTypeMeta,
        mimeType.isAcceptableOrUnknown(data['mime_type']!, _mimeTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_mimeTypeMeta);
    }
    if (data.containsKey('local_rel_path')) {
      context.handle(
        _localRelPathMeta,
        localRelPath.isAcceptableOrUnknown(
          data['local_rel_path']!,
          _localRelPathMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_localRelPathMeta);
    }
    if (data.containsKey('original_filename')) {
      context.handle(
        _originalFilenameMeta,
        originalFilename.isAcceptableOrUnknown(
          data['original_filename']!,
          _originalFilenameMeta,
        ),
      );
    }
    if (data.containsKey('sha256_hash')) {
      context.handle(
        _sha256HashMeta,
        sha256Hash.isAcceptableOrUnknown(data['sha256_hash']!, _sha256HashMeta),
      );
    } else if (isInserting) {
      context.missing(_sha256HashMeta);
    }
    if (data.containsKey('file_size_bytes')) {
      context.handle(
        _fileSizeBytesMeta,
        fileSizeBytes.isAcceptableOrUnknown(
          data['file_size_bytes']!,
          _fileSizeBytesMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_fileSizeBytesMeta);
    }
    if (data.containsKey('page_count')) {
      context.handle(
        _pageCountMeta,
        pageCount.isAcceptableOrUnknown(data['page_count']!, _pageCountMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AttachmentFileRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AttachmentFileRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      expenseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}expense_id'],
      )!,
      fileType: $AttachmentFilesTable.$converterfileType.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}file_type'],
        )!,
      ),
      mimeType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mime_type'],
      )!,
      localRelPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_rel_path'],
      )!,
      originalFilename: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}original_filename'],
      )!,
      sha256Hash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sha256_hash'],
      )!,
      fileSizeBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}file_size_bytes'],
      )!,
      pageCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}page_count'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $AttachmentFilesTable createAlias(String alias) {
    return $AttachmentFilesTable(attachedDatabase, alias);
  }

  static TypeConverter<AttachmentFileType, String> $converterfileType =
      const AttachmentFileTypeConverter();
}

class AttachmentFileRow extends DataClass
    implements Insertable<AttachmentFileRow> {
  final String id;
  final String expenseId;
  final AttachmentFileType fileType;
  final String mimeType;

  /// Relative path under private encrypted vault root.
  final String localRelPath;
  final String originalFilename;

  /// 64-char lowercase hex SHA-256 digest for exact binary duplicate detection.
  final String sha256Hash;
  final int fileSizeBytes;

  /// 1 for image; actual page count for PDF.
  final int pageCount;
  final int sortOrder;
  final int createdAt;
  const AttachmentFileRow({
    required this.id,
    required this.expenseId,
    required this.fileType,
    required this.mimeType,
    required this.localRelPath,
    required this.originalFilename,
    required this.sha256Hash,
    required this.fileSizeBytes,
    required this.pageCount,
    required this.sortOrder,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['expense_id'] = Variable<String>(expenseId);
    {
      map['file_type'] = Variable<String>(
        $AttachmentFilesTable.$converterfileType.toSql(fileType),
      );
    }
    map['mime_type'] = Variable<String>(mimeType);
    map['local_rel_path'] = Variable<String>(localRelPath);
    map['original_filename'] = Variable<String>(originalFilename);
    map['sha256_hash'] = Variable<String>(sha256Hash);
    map['file_size_bytes'] = Variable<int>(fileSizeBytes);
    map['page_count'] = Variable<int>(pageCount);
    map['sort_order'] = Variable<int>(sortOrder);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  AttachmentFilesCompanion toCompanion(bool nullToAbsent) {
    return AttachmentFilesCompanion(
      id: Value(id),
      expenseId: Value(expenseId),
      fileType: Value(fileType),
      mimeType: Value(mimeType),
      localRelPath: Value(localRelPath),
      originalFilename: Value(originalFilename),
      sha256Hash: Value(sha256Hash),
      fileSizeBytes: Value(fileSizeBytes),
      pageCount: Value(pageCount),
      sortOrder: Value(sortOrder),
      createdAt: Value(createdAt),
    );
  }

  factory AttachmentFileRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AttachmentFileRow(
      id: serializer.fromJson<String>(json['id']),
      expenseId: serializer.fromJson<String>(json['expenseId']),
      fileType: serializer.fromJson<AttachmentFileType>(json['fileType']),
      mimeType: serializer.fromJson<String>(json['mimeType']),
      localRelPath: serializer.fromJson<String>(json['localRelPath']),
      originalFilename: serializer.fromJson<String>(json['originalFilename']),
      sha256Hash: serializer.fromJson<String>(json['sha256Hash']),
      fileSizeBytes: serializer.fromJson<int>(json['fileSizeBytes']),
      pageCount: serializer.fromJson<int>(json['pageCount']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'expenseId': serializer.toJson<String>(expenseId),
      'fileType': serializer.toJson<AttachmentFileType>(fileType),
      'mimeType': serializer.toJson<String>(mimeType),
      'localRelPath': serializer.toJson<String>(localRelPath),
      'originalFilename': serializer.toJson<String>(originalFilename),
      'sha256Hash': serializer.toJson<String>(sha256Hash),
      'fileSizeBytes': serializer.toJson<int>(fileSizeBytes),
      'pageCount': serializer.toJson<int>(pageCount),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  AttachmentFileRow copyWith({
    String? id,
    String? expenseId,
    AttachmentFileType? fileType,
    String? mimeType,
    String? localRelPath,
    String? originalFilename,
    String? sha256Hash,
    int? fileSizeBytes,
    int? pageCount,
    int? sortOrder,
    int? createdAt,
  }) => AttachmentFileRow(
    id: id ?? this.id,
    expenseId: expenseId ?? this.expenseId,
    fileType: fileType ?? this.fileType,
    mimeType: mimeType ?? this.mimeType,
    localRelPath: localRelPath ?? this.localRelPath,
    originalFilename: originalFilename ?? this.originalFilename,
    sha256Hash: sha256Hash ?? this.sha256Hash,
    fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
    pageCount: pageCount ?? this.pageCount,
    sortOrder: sortOrder ?? this.sortOrder,
    createdAt: createdAt ?? this.createdAt,
  );
  AttachmentFileRow copyWithCompanion(AttachmentFilesCompanion data) {
    return AttachmentFileRow(
      id: data.id.present ? data.id.value : this.id,
      expenseId: data.expenseId.present ? data.expenseId.value : this.expenseId,
      fileType: data.fileType.present ? data.fileType.value : this.fileType,
      mimeType: data.mimeType.present ? data.mimeType.value : this.mimeType,
      localRelPath: data.localRelPath.present
          ? data.localRelPath.value
          : this.localRelPath,
      originalFilename: data.originalFilename.present
          ? data.originalFilename.value
          : this.originalFilename,
      sha256Hash: data.sha256Hash.present
          ? data.sha256Hash.value
          : this.sha256Hash,
      fileSizeBytes: data.fileSizeBytes.present
          ? data.fileSizeBytes.value
          : this.fileSizeBytes,
      pageCount: data.pageCount.present ? data.pageCount.value : this.pageCount,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AttachmentFileRow(')
          ..write('id: $id, ')
          ..write('expenseId: $expenseId, ')
          ..write('fileType: $fileType, ')
          ..write('mimeType: $mimeType, ')
          ..write('localRelPath: $localRelPath, ')
          ..write('originalFilename: $originalFilename, ')
          ..write('sha256Hash: $sha256Hash, ')
          ..write('fileSizeBytes: $fileSizeBytes, ')
          ..write('pageCount: $pageCount, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    expenseId,
    fileType,
    mimeType,
    localRelPath,
    originalFilename,
    sha256Hash,
    fileSizeBytes,
    pageCount,
    sortOrder,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AttachmentFileRow &&
          other.id == this.id &&
          other.expenseId == this.expenseId &&
          other.fileType == this.fileType &&
          other.mimeType == this.mimeType &&
          other.localRelPath == this.localRelPath &&
          other.originalFilename == this.originalFilename &&
          other.sha256Hash == this.sha256Hash &&
          other.fileSizeBytes == this.fileSizeBytes &&
          other.pageCount == this.pageCount &&
          other.sortOrder == this.sortOrder &&
          other.createdAt == this.createdAt);
}

class AttachmentFilesCompanion extends UpdateCompanion<AttachmentFileRow> {
  final Value<String> id;
  final Value<String> expenseId;
  final Value<AttachmentFileType> fileType;
  final Value<String> mimeType;
  final Value<String> localRelPath;
  final Value<String> originalFilename;
  final Value<String> sha256Hash;
  final Value<int> fileSizeBytes;
  final Value<int> pageCount;
  final Value<int> sortOrder;
  final Value<int> createdAt;
  final Value<int> rowid;
  const AttachmentFilesCompanion({
    this.id = const Value.absent(),
    this.expenseId = const Value.absent(),
    this.fileType = const Value.absent(),
    this.mimeType = const Value.absent(),
    this.localRelPath = const Value.absent(),
    this.originalFilename = const Value.absent(),
    this.sha256Hash = const Value.absent(),
    this.fileSizeBytes = const Value.absent(),
    this.pageCount = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AttachmentFilesCompanion.insert({
    required String id,
    required String expenseId,
    required AttachmentFileType fileType,
    required String mimeType,
    required String localRelPath,
    this.originalFilename = const Value.absent(),
    required String sha256Hash,
    required int fileSizeBytes,
    this.pageCount = const Value.absent(),
    this.sortOrder = const Value.absent(),
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       expenseId = Value(expenseId),
       fileType = Value(fileType),
       mimeType = Value(mimeType),
       localRelPath = Value(localRelPath),
       sha256Hash = Value(sha256Hash),
       fileSizeBytes = Value(fileSizeBytes),
       createdAt = Value(createdAt);
  static Insertable<AttachmentFileRow> custom({
    Expression<String>? id,
    Expression<String>? expenseId,
    Expression<String>? fileType,
    Expression<String>? mimeType,
    Expression<String>? localRelPath,
    Expression<String>? originalFilename,
    Expression<String>? sha256Hash,
    Expression<int>? fileSizeBytes,
    Expression<int>? pageCount,
    Expression<int>? sortOrder,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (expenseId != null) 'expense_id': expenseId,
      if (fileType != null) 'file_type': fileType,
      if (mimeType != null) 'mime_type': mimeType,
      if (localRelPath != null) 'local_rel_path': localRelPath,
      if (originalFilename != null) 'original_filename': originalFilename,
      if (sha256Hash != null) 'sha256_hash': sha256Hash,
      if (fileSizeBytes != null) 'file_size_bytes': fileSizeBytes,
      if (pageCount != null) 'page_count': pageCount,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AttachmentFilesCompanion copyWith({
    Value<String>? id,
    Value<String>? expenseId,
    Value<AttachmentFileType>? fileType,
    Value<String>? mimeType,
    Value<String>? localRelPath,
    Value<String>? originalFilename,
    Value<String>? sha256Hash,
    Value<int>? fileSizeBytes,
    Value<int>? pageCount,
    Value<int>? sortOrder,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return AttachmentFilesCompanion(
      id: id ?? this.id,
      expenseId: expenseId ?? this.expenseId,
      fileType: fileType ?? this.fileType,
      mimeType: mimeType ?? this.mimeType,
      localRelPath: localRelPath ?? this.localRelPath,
      originalFilename: originalFilename ?? this.originalFilename,
      sha256Hash: sha256Hash ?? this.sha256Hash,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      pageCount: pageCount ?? this.pageCount,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (expenseId.present) {
      map['expense_id'] = Variable<String>(expenseId.value);
    }
    if (fileType.present) {
      map['file_type'] = Variable<String>(
        $AttachmentFilesTable.$converterfileType.toSql(fileType.value),
      );
    }
    if (mimeType.present) {
      map['mime_type'] = Variable<String>(mimeType.value);
    }
    if (localRelPath.present) {
      map['local_rel_path'] = Variable<String>(localRelPath.value);
    }
    if (originalFilename.present) {
      map['original_filename'] = Variable<String>(originalFilename.value);
    }
    if (sha256Hash.present) {
      map['sha256_hash'] = Variable<String>(sha256Hash.value);
    }
    if (fileSizeBytes.present) {
      map['file_size_bytes'] = Variable<int>(fileSizeBytes.value);
    }
    if (pageCount.present) {
      map['page_count'] = Variable<int>(pageCount.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AttachmentFilesCompanion(')
          ..write('id: $id, ')
          ..write('expenseId: $expenseId, ')
          ..write('fileType: $fileType, ')
          ..write('mimeType: $mimeType, ')
          ..write('localRelPath: $localRelPath, ')
          ..write('originalFilename: $originalFilename, ')
          ..write('sha256Hash: $sha256Hash, ')
          ..write('fileSizeBytes: $fileSizeBytes, ')
          ..write('pageCount: $pageCount, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SubscriptionsTable extends Subscriptions
    with TableInfo<$SubscriptionsTable, SubscriptionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SubscriptionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 36,
      maxTextLength: 36,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 100,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _templateKeyMeta = const VerificationMeta(
    'templateKey',
  );
  @override
  late final GeneratedColumn<String> templateKey = GeneratedColumn<String>(
    'template_key',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<BillingChannel, String>
  providerChannel =
      GeneratedColumn<String>(
        'provider_channel',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('other'),
      ).withConverter<BillingChannel>(
        $SubscriptionsTable.$converterproviderChannel,
      );
  @override
  late final GeneratedColumnWithTypeConverter<SubscriptionCategory, String>
  category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('other'),
  ).withConverter<SubscriptionCategory>($SubscriptionsTable.$convertercategory);
  static const VerificationMeta _amountMinorMeta = const VerificationMeta(
    'amountMinor',
  );
  @override
  late final GeneratedColumn<int> amountMinor = GeneratedColumn<int>(
    'amount_minor',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currencyMeta = const VerificationMeta(
    'currency',
  );
  @override
  late final GeneratedColumn<String> currency = GeneratedColumn<String>(
    'currency',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 3,
      maxTextLength: 3,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<BillingCycle, String>
  billingCycle = GeneratedColumn<String>(
    'billing_cycle',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<BillingCycle>($SubscriptionsTable.$converterbillingCycle);
  static const VerificationMeta _customCycleDaysMeta = const VerificationMeta(
    'customCycleDays',
  );
  @override
  late final GeneratedColumn<int> customCycleDays = GeneratedColumn<int>(
    'custom_cycle_days',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _anchorDayOfMonthMeta = const VerificationMeta(
    'anchorDayOfMonth',
  );
  @override
  late final GeneratedColumn<int> anchorDayOfMonth = GeneratedColumn<int>(
    'anchor_day_of_month',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nextBillingAtMeta = const VerificationMeta(
    'nextBillingAt',
  );
  @override
  late final GeneratedColumn<int> nextBillingAt = GeneratedColumn<int>(
    'next_billing_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isTrialMeta = const VerificationMeta(
    'isTrial',
  );
  @override
  late final GeneratedColumn<bool> isTrial = GeneratedColumn<bool>(
    'is_trial',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_trial" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _trialEndsAtMeta = const VerificationMeta(
    'trialEndsAt',
  );
  @override
  late final GeneratedColumn<int> trialEndsAt = GeneratedColumn<int>(
    'trial_ends_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<SubscriptionStatus, String>
  status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('active'),
  ).withConverter<SubscriptionStatus>($SubscriptionsTable.$converterstatus);
  @override
  late final GeneratedColumnWithTypeConverter<List<int>, String>
  remindDaysJson = GeneratedColumn<String>(
    'remind_days_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[3,1,0]'),
  ).withConverter<List<int>>($SubscriptionsTable.$converterremindDaysJson);
  static const VerificationMeta _reminderHourMeta = const VerificationMeta(
    'reminderHour',
  );
  @override
  late final GeneratedColumn<int> reminderHour = GeneratedColumn<int>(
    'reminder_hour',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(9),
  );
  static const VerificationMeta _reminderMinuteMeta = const VerificationMeta(
    'reminderMinute',
  );
  @override
  late final GeneratedColumn<int> reminderMinute = GeneratedColumn<int>(
    'reminder_minute',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _cancelGuideNoteMeta = const VerificationMeta(
    'cancelGuideNote',
  );
  @override
  late final GeneratedColumn<String> cancelGuideNote = GeneratedColumn<String>(
    'cancel_guide_note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    templateKey,
    providerChannel,
    category,
    amountMinor,
    currency,
    billingCycle,
    customCycleDays,
    anchorDayOfMonth,
    nextBillingAt,
    isTrial,
    trialEndsAt,
    status,
    remindDaysJson,
    reminderHour,
    reminderMinute,
    cancelGuideNote,
    notes,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'subscriptions';
  @override
  VerificationContext validateIntegrity(
    Insertable<SubscriptionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('template_key')) {
      context.handle(
        _templateKeyMeta,
        templateKey.isAcceptableOrUnknown(
          data['template_key']!,
          _templateKeyMeta,
        ),
      );
    }
    if (data.containsKey('amount_minor')) {
      context.handle(
        _amountMinorMeta,
        amountMinor.isAcceptableOrUnknown(
          data['amount_minor']!,
          _amountMinorMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_amountMinorMeta);
    }
    if (data.containsKey('currency')) {
      context.handle(
        _currencyMeta,
        currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta),
      );
    } else if (isInserting) {
      context.missing(_currencyMeta);
    }
    if (data.containsKey('custom_cycle_days')) {
      context.handle(
        _customCycleDaysMeta,
        customCycleDays.isAcceptableOrUnknown(
          data['custom_cycle_days']!,
          _customCycleDaysMeta,
        ),
      );
    }
    if (data.containsKey('anchor_day_of_month')) {
      context.handle(
        _anchorDayOfMonthMeta,
        anchorDayOfMonth.isAcceptableOrUnknown(
          data['anchor_day_of_month']!,
          _anchorDayOfMonthMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_anchorDayOfMonthMeta);
    }
    if (data.containsKey('next_billing_at')) {
      context.handle(
        _nextBillingAtMeta,
        nextBillingAt.isAcceptableOrUnknown(
          data['next_billing_at']!,
          _nextBillingAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_nextBillingAtMeta);
    }
    if (data.containsKey('is_trial')) {
      context.handle(
        _isTrialMeta,
        isTrial.isAcceptableOrUnknown(data['is_trial']!, _isTrialMeta),
      );
    }
    if (data.containsKey('trial_ends_at')) {
      context.handle(
        _trialEndsAtMeta,
        trialEndsAt.isAcceptableOrUnknown(
          data['trial_ends_at']!,
          _trialEndsAtMeta,
        ),
      );
    }
    if (data.containsKey('reminder_hour')) {
      context.handle(
        _reminderHourMeta,
        reminderHour.isAcceptableOrUnknown(
          data['reminder_hour']!,
          _reminderHourMeta,
        ),
      );
    }
    if (data.containsKey('reminder_minute')) {
      context.handle(
        _reminderMinuteMeta,
        reminderMinute.isAcceptableOrUnknown(
          data['reminder_minute']!,
          _reminderMinuteMeta,
        ),
      );
    }
    if (data.containsKey('cancel_guide_note')) {
      context.handle(
        _cancelGuideNoteMeta,
        cancelGuideNote.isAcceptableOrUnknown(
          data['cancel_guide_note']!,
          _cancelGuideNoteMeta,
        ),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SubscriptionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SubscriptionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      templateKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}template_key'],
      ),
      providerChannel: $SubscriptionsTable.$converterproviderChannel.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}provider_channel'],
        )!,
      ),
      category: $SubscriptionsTable.$convertercategory.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}category'],
        )!,
      ),
      amountMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_minor'],
      )!,
      currency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency'],
      )!,
      billingCycle: $SubscriptionsTable.$converterbillingCycle.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}billing_cycle'],
        )!,
      ),
      customCycleDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}custom_cycle_days'],
      ),
      anchorDayOfMonth: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}anchor_day_of_month'],
      )!,
      nextBillingAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}next_billing_at'],
      )!,
      isTrial: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_trial'],
      )!,
      trialEndsAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}trial_ends_at'],
      ),
      status: $SubscriptionsTable.$converterstatus.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}status'],
        )!,
      ),
      remindDaysJson: $SubscriptionsTable.$converterremindDaysJson.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}remind_days_json'],
        )!,
      ),
      reminderHour: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reminder_hour'],
      )!,
      reminderMinute: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reminder_minute'],
      )!,
      cancelGuideNote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cancel_guide_note'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $SubscriptionsTable createAlias(String alias) {
    return $SubscriptionsTable(attachedDatabase, alias);
  }

  static TypeConverter<BillingChannel, String> $converterproviderChannel =
      const BillingChannelConverter();
  static TypeConverter<SubscriptionCategory, String> $convertercategory =
      const SubscriptionCategoryConverter();
  static TypeConverter<BillingCycle, String> $converterbillingCycle =
      const BillingCycleConverter();
  static TypeConverter<SubscriptionStatus, String> $converterstatus =
      const SubscriptionStatusConverter();
  static TypeConverter<List<int>, String> $converterremindDaysJson =
      const IntListJsonConverter();
}

class SubscriptionRow extends DataClass implements Insertable<SubscriptionRow> {
  final String id;
  final String name;

  /// Optional built-in template key, e.g. 'chatgpt_plus', 'icloud_plus'.
  final String? templateKey;
  final BillingChannel providerChannel;
  final SubscriptionCategory category;

  /// Strictly integer minor units (>= 0; post-trial renewal price when isTrial).
  final int amountMinor;
  final String currency;
  final BillingCycle billingCycle;

  /// Required iff billingCycle == 'custom_days' (1..3650); NULL otherwise.
  final int? customCycleDays;

  /// Original billing day-of-month (1..31) used to clamp month-end without drift.
  final int anchorDayOfMonth;

  /// UTC midnight epoch_ms of next charge / renewal date.
  final int nextBillingAt;
  final bool isTrial;

  /// UTC midnight epoch_ms when free trial converts to paid charge.
  final int? trialEndsAt;
  final SubscriptionStatus status;

  /// JSON integer array of reminder day offsets descending, e.g. '[3,1,0]'.
  final List<int> remindDaysJson;

  /// Local wall-clock hour (0..23) and minute (0..59) for firing reminders.
  final int reminderHour;
  final int reminderMinute;
  final String cancelGuideNote;
  final String notes;
  final int createdAt;
  final int updatedAt;
  const SubscriptionRow({
    required this.id,
    required this.name,
    this.templateKey,
    required this.providerChannel,
    required this.category,
    required this.amountMinor,
    required this.currency,
    required this.billingCycle,
    this.customCycleDays,
    required this.anchorDayOfMonth,
    required this.nextBillingAt,
    required this.isTrial,
    this.trialEndsAt,
    required this.status,
    required this.remindDaysJson,
    required this.reminderHour,
    required this.reminderMinute,
    required this.cancelGuideNote,
    required this.notes,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || templateKey != null) {
      map['template_key'] = Variable<String>(templateKey);
    }
    {
      map['provider_channel'] = Variable<String>(
        $SubscriptionsTable.$converterproviderChannel.toSql(providerChannel),
      );
    }
    {
      map['category'] = Variable<String>(
        $SubscriptionsTable.$convertercategory.toSql(category),
      );
    }
    map['amount_minor'] = Variable<int>(amountMinor);
    map['currency'] = Variable<String>(currency);
    {
      map['billing_cycle'] = Variable<String>(
        $SubscriptionsTable.$converterbillingCycle.toSql(billingCycle),
      );
    }
    if (!nullToAbsent || customCycleDays != null) {
      map['custom_cycle_days'] = Variable<int>(customCycleDays);
    }
    map['anchor_day_of_month'] = Variable<int>(anchorDayOfMonth);
    map['next_billing_at'] = Variable<int>(nextBillingAt);
    map['is_trial'] = Variable<bool>(isTrial);
    if (!nullToAbsent || trialEndsAt != null) {
      map['trial_ends_at'] = Variable<int>(trialEndsAt);
    }
    {
      map['status'] = Variable<String>(
        $SubscriptionsTable.$converterstatus.toSql(status),
      );
    }
    {
      map['remind_days_json'] = Variable<String>(
        $SubscriptionsTable.$converterremindDaysJson.toSql(remindDaysJson),
      );
    }
    map['reminder_hour'] = Variable<int>(reminderHour);
    map['reminder_minute'] = Variable<int>(reminderMinute);
    map['cancel_guide_note'] = Variable<String>(cancelGuideNote);
    map['notes'] = Variable<String>(notes);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  SubscriptionsCompanion toCompanion(bool nullToAbsent) {
    return SubscriptionsCompanion(
      id: Value(id),
      name: Value(name),
      templateKey: templateKey == null && nullToAbsent
          ? const Value.absent()
          : Value(templateKey),
      providerChannel: Value(providerChannel),
      category: Value(category),
      amountMinor: Value(amountMinor),
      currency: Value(currency),
      billingCycle: Value(billingCycle),
      customCycleDays: customCycleDays == null && nullToAbsent
          ? const Value.absent()
          : Value(customCycleDays),
      anchorDayOfMonth: Value(anchorDayOfMonth),
      nextBillingAt: Value(nextBillingAt),
      isTrial: Value(isTrial),
      trialEndsAt: trialEndsAt == null && nullToAbsent
          ? const Value.absent()
          : Value(trialEndsAt),
      status: Value(status),
      remindDaysJson: Value(remindDaysJson),
      reminderHour: Value(reminderHour),
      reminderMinute: Value(reminderMinute),
      cancelGuideNote: Value(cancelGuideNote),
      notes: Value(notes),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory SubscriptionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SubscriptionRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      templateKey: serializer.fromJson<String?>(json['templateKey']),
      providerChannel: serializer.fromJson<BillingChannel>(
        json['providerChannel'],
      ),
      category: serializer.fromJson<SubscriptionCategory>(json['category']),
      amountMinor: serializer.fromJson<int>(json['amountMinor']),
      currency: serializer.fromJson<String>(json['currency']),
      billingCycle: serializer.fromJson<BillingCycle>(json['billingCycle']),
      customCycleDays: serializer.fromJson<int?>(json['customCycleDays']),
      anchorDayOfMonth: serializer.fromJson<int>(json['anchorDayOfMonth']),
      nextBillingAt: serializer.fromJson<int>(json['nextBillingAt']),
      isTrial: serializer.fromJson<bool>(json['isTrial']),
      trialEndsAt: serializer.fromJson<int?>(json['trialEndsAt']),
      status: serializer.fromJson<SubscriptionStatus>(json['status']),
      remindDaysJson: serializer.fromJson<List<int>>(json['remindDaysJson']),
      reminderHour: serializer.fromJson<int>(json['reminderHour']),
      reminderMinute: serializer.fromJson<int>(json['reminderMinute']),
      cancelGuideNote: serializer.fromJson<String>(json['cancelGuideNote']),
      notes: serializer.fromJson<String>(json['notes']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'templateKey': serializer.toJson<String?>(templateKey),
      'providerChannel': serializer.toJson<BillingChannel>(providerChannel),
      'category': serializer.toJson<SubscriptionCategory>(category),
      'amountMinor': serializer.toJson<int>(amountMinor),
      'currency': serializer.toJson<String>(currency),
      'billingCycle': serializer.toJson<BillingCycle>(billingCycle),
      'customCycleDays': serializer.toJson<int?>(customCycleDays),
      'anchorDayOfMonth': serializer.toJson<int>(anchorDayOfMonth),
      'nextBillingAt': serializer.toJson<int>(nextBillingAt),
      'isTrial': serializer.toJson<bool>(isTrial),
      'trialEndsAt': serializer.toJson<int?>(trialEndsAt),
      'status': serializer.toJson<SubscriptionStatus>(status),
      'remindDaysJson': serializer.toJson<List<int>>(remindDaysJson),
      'reminderHour': serializer.toJson<int>(reminderHour),
      'reminderMinute': serializer.toJson<int>(reminderMinute),
      'cancelGuideNote': serializer.toJson<String>(cancelGuideNote),
      'notes': serializer.toJson<String>(notes),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  SubscriptionRow copyWith({
    String? id,
    String? name,
    Value<String?> templateKey = const Value.absent(),
    BillingChannel? providerChannel,
    SubscriptionCategory? category,
    int? amountMinor,
    String? currency,
    BillingCycle? billingCycle,
    Value<int?> customCycleDays = const Value.absent(),
    int? anchorDayOfMonth,
    int? nextBillingAt,
    bool? isTrial,
    Value<int?> trialEndsAt = const Value.absent(),
    SubscriptionStatus? status,
    List<int>? remindDaysJson,
    int? reminderHour,
    int? reminderMinute,
    String? cancelGuideNote,
    String? notes,
    int? createdAt,
    int? updatedAt,
  }) => SubscriptionRow(
    id: id ?? this.id,
    name: name ?? this.name,
    templateKey: templateKey.present ? templateKey.value : this.templateKey,
    providerChannel: providerChannel ?? this.providerChannel,
    category: category ?? this.category,
    amountMinor: amountMinor ?? this.amountMinor,
    currency: currency ?? this.currency,
    billingCycle: billingCycle ?? this.billingCycle,
    customCycleDays: customCycleDays.present
        ? customCycleDays.value
        : this.customCycleDays,
    anchorDayOfMonth: anchorDayOfMonth ?? this.anchorDayOfMonth,
    nextBillingAt: nextBillingAt ?? this.nextBillingAt,
    isTrial: isTrial ?? this.isTrial,
    trialEndsAt: trialEndsAt.present ? trialEndsAt.value : this.trialEndsAt,
    status: status ?? this.status,
    remindDaysJson: remindDaysJson ?? this.remindDaysJson,
    reminderHour: reminderHour ?? this.reminderHour,
    reminderMinute: reminderMinute ?? this.reminderMinute,
    cancelGuideNote: cancelGuideNote ?? this.cancelGuideNote,
    notes: notes ?? this.notes,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  SubscriptionRow copyWithCompanion(SubscriptionsCompanion data) {
    return SubscriptionRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      templateKey: data.templateKey.present
          ? data.templateKey.value
          : this.templateKey,
      providerChannel: data.providerChannel.present
          ? data.providerChannel.value
          : this.providerChannel,
      category: data.category.present ? data.category.value : this.category,
      amountMinor: data.amountMinor.present
          ? data.amountMinor.value
          : this.amountMinor,
      currency: data.currency.present ? data.currency.value : this.currency,
      billingCycle: data.billingCycle.present
          ? data.billingCycle.value
          : this.billingCycle,
      customCycleDays: data.customCycleDays.present
          ? data.customCycleDays.value
          : this.customCycleDays,
      anchorDayOfMonth: data.anchorDayOfMonth.present
          ? data.anchorDayOfMonth.value
          : this.anchorDayOfMonth,
      nextBillingAt: data.nextBillingAt.present
          ? data.nextBillingAt.value
          : this.nextBillingAt,
      isTrial: data.isTrial.present ? data.isTrial.value : this.isTrial,
      trialEndsAt: data.trialEndsAt.present
          ? data.trialEndsAt.value
          : this.trialEndsAt,
      status: data.status.present ? data.status.value : this.status,
      remindDaysJson: data.remindDaysJson.present
          ? data.remindDaysJson.value
          : this.remindDaysJson,
      reminderHour: data.reminderHour.present
          ? data.reminderHour.value
          : this.reminderHour,
      reminderMinute: data.reminderMinute.present
          ? data.reminderMinute.value
          : this.reminderMinute,
      cancelGuideNote: data.cancelGuideNote.present
          ? data.cancelGuideNote.value
          : this.cancelGuideNote,
      notes: data.notes.present ? data.notes.value : this.notes,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SubscriptionRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('templateKey: $templateKey, ')
          ..write('providerChannel: $providerChannel, ')
          ..write('category: $category, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('currency: $currency, ')
          ..write('billingCycle: $billingCycle, ')
          ..write('customCycleDays: $customCycleDays, ')
          ..write('anchorDayOfMonth: $anchorDayOfMonth, ')
          ..write('nextBillingAt: $nextBillingAt, ')
          ..write('isTrial: $isTrial, ')
          ..write('trialEndsAt: $trialEndsAt, ')
          ..write('status: $status, ')
          ..write('remindDaysJson: $remindDaysJson, ')
          ..write('reminderHour: $reminderHour, ')
          ..write('reminderMinute: $reminderMinute, ')
          ..write('cancelGuideNote: $cancelGuideNote, ')
          ..write('notes: $notes, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    name,
    templateKey,
    providerChannel,
    category,
    amountMinor,
    currency,
    billingCycle,
    customCycleDays,
    anchorDayOfMonth,
    nextBillingAt,
    isTrial,
    trialEndsAt,
    status,
    remindDaysJson,
    reminderHour,
    reminderMinute,
    cancelGuideNote,
    notes,
    createdAt,
    updatedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SubscriptionRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.templateKey == this.templateKey &&
          other.providerChannel == this.providerChannel &&
          other.category == this.category &&
          other.amountMinor == this.amountMinor &&
          other.currency == this.currency &&
          other.billingCycle == this.billingCycle &&
          other.customCycleDays == this.customCycleDays &&
          other.anchorDayOfMonth == this.anchorDayOfMonth &&
          other.nextBillingAt == this.nextBillingAt &&
          other.isTrial == this.isTrial &&
          other.trialEndsAt == this.trialEndsAt &&
          other.status == this.status &&
          other.remindDaysJson == this.remindDaysJson &&
          other.reminderHour == this.reminderHour &&
          other.reminderMinute == this.reminderMinute &&
          other.cancelGuideNote == this.cancelGuideNote &&
          other.notes == this.notes &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class SubscriptionsCompanion extends UpdateCompanion<SubscriptionRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String?> templateKey;
  final Value<BillingChannel> providerChannel;
  final Value<SubscriptionCategory> category;
  final Value<int> amountMinor;
  final Value<String> currency;
  final Value<BillingCycle> billingCycle;
  final Value<int?> customCycleDays;
  final Value<int> anchorDayOfMonth;
  final Value<int> nextBillingAt;
  final Value<bool> isTrial;
  final Value<int?> trialEndsAt;
  final Value<SubscriptionStatus> status;
  final Value<List<int>> remindDaysJson;
  final Value<int> reminderHour;
  final Value<int> reminderMinute;
  final Value<String> cancelGuideNote;
  final Value<String> notes;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const SubscriptionsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.templateKey = const Value.absent(),
    this.providerChannel = const Value.absent(),
    this.category = const Value.absent(),
    this.amountMinor = const Value.absent(),
    this.currency = const Value.absent(),
    this.billingCycle = const Value.absent(),
    this.customCycleDays = const Value.absent(),
    this.anchorDayOfMonth = const Value.absent(),
    this.nextBillingAt = const Value.absent(),
    this.isTrial = const Value.absent(),
    this.trialEndsAt = const Value.absent(),
    this.status = const Value.absent(),
    this.remindDaysJson = const Value.absent(),
    this.reminderHour = const Value.absent(),
    this.reminderMinute = const Value.absent(),
    this.cancelGuideNote = const Value.absent(),
    this.notes = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SubscriptionsCompanion.insert({
    required String id,
    required String name,
    this.templateKey = const Value.absent(),
    this.providerChannel = const Value.absent(),
    this.category = const Value.absent(),
    required int amountMinor,
    required String currency,
    required BillingCycle billingCycle,
    this.customCycleDays = const Value.absent(),
    required int anchorDayOfMonth,
    required int nextBillingAt,
    this.isTrial = const Value.absent(),
    this.trialEndsAt = const Value.absent(),
    this.status = const Value.absent(),
    this.remindDaysJson = const Value.absent(),
    this.reminderHour = const Value.absent(),
    this.reminderMinute = const Value.absent(),
    this.cancelGuideNote = const Value.absent(),
    this.notes = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       amountMinor = Value(amountMinor),
       currency = Value(currency),
       billingCycle = Value(billingCycle),
       anchorDayOfMonth = Value(anchorDayOfMonth),
       nextBillingAt = Value(nextBillingAt),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<SubscriptionRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? templateKey,
    Expression<String>? providerChannel,
    Expression<String>? category,
    Expression<int>? amountMinor,
    Expression<String>? currency,
    Expression<String>? billingCycle,
    Expression<int>? customCycleDays,
    Expression<int>? anchorDayOfMonth,
    Expression<int>? nextBillingAt,
    Expression<bool>? isTrial,
    Expression<int>? trialEndsAt,
    Expression<String>? status,
    Expression<String>? remindDaysJson,
    Expression<int>? reminderHour,
    Expression<int>? reminderMinute,
    Expression<String>? cancelGuideNote,
    Expression<String>? notes,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (templateKey != null) 'template_key': templateKey,
      if (providerChannel != null) 'provider_channel': providerChannel,
      if (category != null) 'category': category,
      if (amountMinor != null) 'amount_minor': amountMinor,
      if (currency != null) 'currency': currency,
      if (billingCycle != null) 'billing_cycle': billingCycle,
      if (customCycleDays != null) 'custom_cycle_days': customCycleDays,
      if (anchorDayOfMonth != null) 'anchor_day_of_month': anchorDayOfMonth,
      if (nextBillingAt != null) 'next_billing_at': nextBillingAt,
      if (isTrial != null) 'is_trial': isTrial,
      if (trialEndsAt != null) 'trial_ends_at': trialEndsAt,
      if (status != null) 'status': status,
      if (remindDaysJson != null) 'remind_days_json': remindDaysJson,
      if (reminderHour != null) 'reminder_hour': reminderHour,
      if (reminderMinute != null) 'reminder_minute': reminderMinute,
      if (cancelGuideNote != null) 'cancel_guide_note': cancelGuideNote,
      if (notes != null) 'notes': notes,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SubscriptionsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String?>? templateKey,
    Value<BillingChannel>? providerChannel,
    Value<SubscriptionCategory>? category,
    Value<int>? amountMinor,
    Value<String>? currency,
    Value<BillingCycle>? billingCycle,
    Value<int?>? customCycleDays,
    Value<int>? anchorDayOfMonth,
    Value<int>? nextBillingAt,
    Value<bool>? isTrial,
    Value<int?>? trialEndsAt,
    Value<SubscriptionStatus>? status,
    Value<List<int>>? remindDaysJson,
    Value<int>? reminderHour,
    Value<int>? reminderMinute,
    Value<String>? cancelGuideNote,
    Value<String>? notes,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return SubscriptionsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      templateKey: templateKey ?? this.templateKey,
      providerChannel: providerChannel ?? this.providerChannel,
      category: category ?? this.category,
      amountMinor: amountMinor ?? this.amountMinor,
      currency: currency ?? this.currency,
      billingCycle: billingCycle ?? this.billingCycle,
      customCycleDays: customCycleDays ?? this.customCycleDays,
      anchorDayOfMonth: anchorDayOfMonth ?? this.anchorDayOfMonth,
      nextBillingAt: nextBillingAt ?? this.nextBillingAt,
      isTrial: isTrial ?? this.isTrial,
      trialEndsAt: trialEndsAt ?? this.trialEndsAt,
      status: status ?? this.status,
      remindDaysJson: remindDaysJson ?? this.remindDaysJson,
      reminderHour: reminderHour ?? this.reminderHour,
      reminderMinute: reminderMinute ?? this.reminderMinute,
      cancelGuideNote: cancelGuideNote ?? this.cancelGuideNote,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (templateKey.present) {
      map['template_key'] = Variable<String>(templateKey.value);
    }
    if (providerChannel.present) {
      map['provider_channel'] = Variable<String>(
        $SubscriptionsTable.$converterproviderChannel.toSql(
          providerChannel.value,
        ),
      );
    }
    if (category.present) {
      map['category'] = Variable<String>(
        $SubscriptionsTable.$convertercategory.toSql(category.value),
      );
    }
    if (amountMinor.present) {
      map['amount_minor'] = Variable<int>(amountMinor.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    if (billingCycle.present) {
      map['billing_cycle'] = Variable<String>(
        $SubscriptionsTable.$converterbillingCycle.toSql(billingCycle.value),
      );
    }
    if (customCycleDays.present) {
      map['custom_cycle_days'] = Variable<int>(customCycleDays.value);
    }
    if (anchorDayOfMonth.present) {
      map['anchor_day_of_month'] = Variable<int>(anchorDayOfMonth.value);
    }
    if (nextBillingAt.present) {
      map['next_billing_at'] = Variable<int>(nextBillingAt.value);
    }
    if (isTrial.present) {
      map['is_trial'] = Variable<bool>(isTrial.value);
    }
    if (trialEndsAt.present) {
      map['trial_ends_at'] = Variable<int>(trialEndsAt.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(
        $SubscriptionsTable.$converterstatus.toSql(status.value),
      );
    }
    if (remindDaysJson.present) {
      map['remind_days_json'] = Variable<String>(
        $SubscriptionsTable.$converterremindDaysJson.toSql(
          remindDaysJson.value,
        ),
      );
    }
    if (reminderHour.present) {
      map['reminder_hour'] = Variable<int>(reminderHour.value);
    }
    if (reminderMinute.present) {
      map['reminder_minute'] = Variable<int>(reminderMinute.value);
    }
    if (cancelGuideNote.present) {
      map['cancel_guide_note'] = Variable<String>(cancelGuideNote.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SubscriptionsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('templateKey: $templateKey, ')
          ..write('providerChannel: $providerChannel, ')
          ..write('category: $category, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('currency: $currency, ')
          ..write('billingCycle: $billingCycle, ')
          ..write('customCycleDays: $customCycleDays, ')
          ..write('anchorDayOfMonth: $anchorDayOfMonth, ')
          ..write('nextBillingAt: $nextBillingAt, ')
          ..write('isTrial: $isTrial, ')
          ..write('trialEndsAt: $trialEndsAt, ')
          ..write('status: $status, ')
          ..write('remindDaysJson: $remindDaysJson, ')
          ..write('reminderHour: $reminderHour, ')
          ..write('reminderMinute: $reminderMinute, ')
          ..write('cancelGuideNote: $cancelGuideNote, ')
          ..write('notes: $notes, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReminderLogsTable extends ReminderLogs
    with TableInfo<$ReminderLogsTable, ReminderLogRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReminderLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 36,
      maxTextLength: 36,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notificationIdMeta = const VerificationMeta(
    'notificationId',
  );
  @override
  late final GeneratedColumn<int> notificationId = GeneratedColumn<int>(
    'notification_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ReminderTargetType, String>
  targetType = GeneratedColumn<String>(
    'target_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<ReminderTargetType>($ReminderLogsTable.$convertertargetType);
  static const VerificationMeta _targetIdMeta = const VerificationMeta(
    'targetId',
  );
  @override
  late final GeneratedColumn<String> targetId = GeneratedColumn<String>(
    'target_id',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 36,
      maxTextLength: 36,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ReminderKind, String>
  reminderKind = GeneratedColumn<String>(
    'reminder_kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<ReminderKind>($ReminderLogsTable.$converterreminderKind);
  static const VerificationMeta _offsetDaysMeta = const VerificationMeta(
    'offsetDays',
  );
  @override
  late final GeneratedColumn<int> offsetDays = GeneratedColumn<int>(
    'offset_days',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cycleAnchorAtMeta = const VerificationMeta(
    'cycleAnchorAt',
  );
  @override
  late final GeneratedColumn<int> cycleAnchorAt = GeneratedColumn<int>(
    'cycle_anchor_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scheduledAtMeta = const VerificationMeta(
    'scheduledAt',
  );
  @override
  late final GeneratedColumn<int> scheduledAt = GeneratedColumn<int>(
    'scheduled_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _triggeredAtMeta = const VerificationMeta(
    'triggeredAt',
  );
  @override
  late final GeneratedColumn<int> triggeredAt = GeneratedColumn<int>(
    'triggered_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ReminderLogStatus, String>
  status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('scheduled'),
  ).withConverter<ReminderLogStatus>($ReminderLogsTable.$converterstatus);
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    notificationId,
    targetType,
    targetId,
    reminderKind,
    offsetDays,
    cycleAnchorAt,
    scheduledAt,
    triggeredAt,
    status,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reminder_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReminderLogRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('notification_id')) {
      context.handle(
        _notificationIdMeta,
        notificationId.isAcceptableOrUnknown(
          data['notification_id']!,
          _notificationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_notificationIdMeta);
    }
    if (data.containsKey('target_id')) {
      context.handle(
        _targetIdMeta,
        targetId.isAcceptableOrUnknown(data['target_id']!, _targetIdMeta),
      );
    } else if (isInserting) {
      context.missing(_targetIdMeta);
    }
    if (data.containsKey('offset_days')) {
      context.handle(
        _offsetDaysMeta,
        offsetDays.isAcceptableOrUnknown(data['offset_days']!, _offsetDaysMeta),
      );
    } else if (isInserting) {
      context.missing(_offsetDaysMeta);
    }
    if (data.containsKey('cycle_anchor_at')) {
      context.handle(
        _cycleAnchorAtMeta,
        cycleAnchorAt.isAcceptableOrUnknown(
          data['cycle_anchor_at']!,
          _cycleAnchorAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_cycleAnchorAtMeta);
    }
    if (data.containsKey('scheduled_at')) {
      context.handle(
        _scheduledAtMeta,
        scheduledAt.isAcceptableOrUnknown(
          data['scheduled_at']!,
          _scheduledAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_scheduledAtMeta);
    }
    if (data.containsKey('triggered_at')) {
      context.handle(
        _triggeredAtMeta,
        triggeredAt.isAcceptableOrUnknown(
          data['triggered_at']!,
          _triggeredAtMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ReminderLogRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReminderLogRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      notificationId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}notification_id'],
      )!,
      targetType: $ReminderLogsTable.$convertertargetType.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}target_type'],
        )!,
      ),
      targetId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}target_id'],
      )!,
      reminderKind: $ReminderLogsTable.$converterreminderKind.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}reminder_kind'],
        )!,
      ),
      offsetDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}offset_days'],
      )!,
      cycleAnchorAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cycle_anchor_at'],
      )!,
      scheduledAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}scheduled_at'],
      )!,
      triggeredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}triggered_at'],
      ),
      status: $ReminderLogsTable.$converterstatus.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}status'],
        )!,
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $ReminderLogsTable createAlias(String alias) {
    return $ReminderLogsTable(attachedDatabase, alias);
  }

  static TypeConverter<ReminderTargetType, String> $convertertargetType =
      const ReminderTargetTypeConverter();
  static TypeConverter<ReminderKind, String> $converterreminderKind =
      const ReminderKindConverter();
  static TypeConverter<ReminderLogStatus, String> $converterstatus =
      const ReminderLogStatusConverter();
}

class ReminderLogRow extends DataClass implements Insertable<ReminderLogRow> {
  final String id;

  /// Deterministic positive 31-bit integer passed to flutter_local_notifications.
  final int notificationId;
  final ReminderTargetType targetType;
  final String targetId;
  final ReminderKind reminderKind;

  /// Days before target anchor (>=0 for advance alerts; positive follow-up days for unpaid).
  final int offsetDays;

  /// UTC midnight epoch_ms of the billing/trial/deadline/submitted date.
  final int cycleAnchorAt;

  /// UTC instant epoch_ms when OS notification is scheduled to fire.
  final int scheduledAt;

  /// UTC instant epoch_ms when delivered or acknowledged.
  final int? triggeredAt;
  final ReminderLogStatus status;
  final int createdAt;
  const ReminderLogRow({
    required this.id,
    required this.notificationId,
    required this.targetType,
    required this.targetId,
    required this.reminderKind,
    required this.offsetDays,
    required this.cycleAnchorAt,
    required this.scheduledAt,
    this.triggeredAt,
    required this.status,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['notification_id'] = Variable<int>(notificationId);
    {
      map['target_type'] = Variable<String>(
        $ReminderLogsTable.$convertertargetType.toSql(targetType),
      );
    }
    map['target_id'] = Variable<String>(targetId);
    {
      map['reminder_kind'] = Variable<String>(
        $ReminderLogsTable.$converterreminderKind.toSql(reminderKind),
      );
    }
    map['offset_days'] = Variable<int>(offsetDays);
    map['cycle_anchor_at'] = Variable<int>(cycleAnchorAt);
    map['scheduled_at'] = Variable<int>(scheduledAt);
    if (!nullToAbsent || triggeredAt != null) {
      map['triggered_at'] = Variable<int>(triggeredAt);
    }
    {
      map['status'] = Variable<String>(
        $ReminderLogsTable.$converterstatus.toSql(status),
      );
    }
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  ReminderLogsCompanion toCompanion(bool nullToAbsent) {
    return ReminderLogsCompanion(
      id: Value(id),
      notificationId: Value(notificationId),
      targetType: Value(targetType),
      targetId: Value(targetId),
      reminderKind: Value(reminderKind),
      offsetDays: Value(offsetDays),
      cycleAnchorAt: Value(cycleAnchorAt),
      scheduledAt: Value(scheduledAt),
      triggeredAt: triggeredAt == null && nullToAbsent
          ? const Value.absent()
          : Value(triggeredAt),
      status: Value(status),
      createdAt: Value(createdAt),
    );
  }

  factory ReminderLogRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReminderLogRow(
      id: serializer.fromJson<String>(json['id']),
      notificationId: serializer.fromJson<int>(json['notificationId']),
      targetType: serializer.fromJson<ReminderTargetType>(json['targetType']),
      targetId: serializer.fromJson<String>(json['targetId']),
      reminderKind: serializer.fromJson<ReminderKind>(json['reminderKind']),
      offsetDays: serializer.fromJson<int>(json['offsetDays']),
      cycleAnchorAt: serializer.fromJson<int>(json['cycleAnchorAt']),
      scheduledAt: serializer.fromJson<int>(json['scheduledAt']),
      triggeredAt: serializer.fromJson<int?>(json['triggeredAt']),
      status: serializer.fromJson<ReminderLogStatus>(json['status']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'notificationId': serializer.toJson<int>(notificationId),
      'targetType': serializer.toJson<ReminderTargetType>(targetType),
      'targetId': serializer.toJson<String>(targetId),
      'reminderKind': serializer.toJson<ReminderKind>(reminderKind),
      'offsetDays': serializer.toJson<int>(offsetDays),
      'cycleAnchorAt': serializer.toJson<int>(cycleAnchorAt),
      'scheduledAt': serializer.toJson<int>(scheduledAt),
      'triggeredAt': serializer.toJson<int?>(triggeredAt),
      'status': serializer.toJson<ReminderLogStatus>(status),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  ReminderLogRow copyWith({
    String? id,
    int? notificationId,
    ReminderTargetType? targetType,
    String? targetId,
    ReminderKind? reminderKind,
    int? offsetDays,
    int? cycleAnchorAt,
    int? scheduledAt,
    Value<int?> triggeredAt = const Value.absent(),
    ReminderLogStatus? status,
    int? createdAt,
  }) => ReminderLogRow(
    id: id ?? this.id,
    notificationId: notificationId ?? this.notificationId,
    targetType: targetType ?? this.targetType,
    targetId: targetId ?? this.targetId,
    reminderKind: reminderKind ?? this.reminderKind,
    offsetDays: offsetDays ?? this.offsetDays,
    cycleAnchorAt: cycleAnchorAt ?? this.cycleAnchorAt,
    scheduledAt: scheduledAt ?? this.scheduledAt,
    triggeredAt: triggeredAt.present ? triggeredAt.value : this.triggeredAt,
    status: status ?? this.status,
    createdAt: createdAt ?? this.createdAt,
  );
  ReminderLogRow copyWithCompanion(ReminderLogsCompanion data) {
    return ReminderLogRow(
      id: data.id.present ? data.id.value : this.id,
      notificationId: data.notificationId.present
          ? data.notificationId.value
          : this.notificationId,
      targetType: data.targetType.present
          ? data.targetType.value
          : this.targetType,
      targetId: data.targetId.present ? data.targetId.value : this.targetId,
      reminderKind: data.reminderKind.present
          ? data.reminderKind.value
          : this.reminderKind,
      offsetDays: data.offsetDays.present
          ? data.offsetDays.value
          : this.offsetDays,
      cycleAnchorAt: data.cycleAnchorAt.present
          ? data.cycleAnchorAt.value
          : this.cycleAnchorAt,
      scheduledAt: data.scheduledAt.present
          ? data.scheduledAt.value
          : this.scheduledAt,
      triggeredAt: data.triggeredAt.present
          ? data.triggeredAt.value
          : this.triggeredAt,
      status: data.status.present ? data.status.value : this.status,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReminderLogRow(')
          ..write('id: $id, ')
          ..write('notificationId: $notificationId, ')
          ..write('targetType: $targetType, ')
          ..write('targetId: $targetId, ')
          ..write('reminderKind: $reminderKind, ')
          ..write('offsetDays: $offsetDays, ')
          ..write('cycleAnchorAt: $cycleAnchorAt, ')
          ..write('scheduledAt: $scheduledAt, ')
          ..write('triggeredAt: $triggeredAt, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    notificationId,
    targetType,
    targetId,
    reminderKind,
    offsetDays,
    cycleAnchorAt,
    scheduledAt,
    triggeredAt,
    status,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReminderLogRow &&
          other.id == this.id &&
          other.notificationId == this.notificationId &&
          other.targetType == this.targetType &&
          other.targetId == this.targetId &&
          other.reminderKind == this.reminderKind &&
          other.offsetDays == this.offsetDays &&
          other.cycleAnchorAt == this.cycleAnchorAt &&
          other.scheduledAt == this.scheduledAt &&
          other.triggeredAt == this.triggeredAt &&
          other.status == this.status &&
          other.createdAt == this.createdAt);
}

class ReminderLogsCompanion extends UpdateCompanion<ReminderLogRow> {
  final Value<String> id;
  final Value<int> notificationId;
  final Value<ReminderTargetType> targetType;
  final Value<String> targetId;
  final Value<ReminderKind> reminderKind;
  final Value<int> offsetDays;
  final Value<int> cycleAnchorAt;
  final Value<int> scheduledAt;
  final Value<int?> triggeredAt;
  final Value<ReminderLogStatus> status;
  final Value<int> createdAt;
  final Value<int> rowid;
  const ReminderLogsCompanion({
    this.id = const Value.absent(),
    this.notificationId = const Value.absent(),
    this.targetType = const Value.absent(),
    this.targetId = const Value.absent(),
    this.reminderKind = const Value.absent(),
    this.offsetDays = const Value.absent(),
    this.cycleAnchorAt = const Value.absent(),
    this.scheduledAt = const Value.absent(),
    this.triggeredAt = const Value.absent(),
    this.status = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReminderLogsCompanion.insert({
    required String id,
    required int notificationId,
    required ReminderTargetType targetType,
    required String targetId,
    required ReminderKind reminderKind,
    required int offsetDays,
    required int cycleAnchorAt,
    required int scheduledAt,
    this.triggeredAt = const Value.absent(),
    this.status = const Value.absent(),
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       notificationId = Value(notificationId),
       targetType = Value(targetType),
       targetId = Value(targetId),
       reminderKind = Value(reminderKind),
       offsetDays = Value(offsetDays),
       cycleAnchorAt = Value(cycleAnchorAt),
       scheduledAt = Value(scheduledAt),
       createdAt = Value(createdAt);
  static Insertable<ReminderLogRow> custom({
    Expression<String>? id,
    Expression<int>? notificationId,
    Expression<String>? targetType,
    Expression<String>? targetId,
    Expression<String>? reminderKind,
    Expression<int>? offsetDays,
    Expression<int>? cycleAnchorAt,
    Expression<int>? scheduledAt,
    Expression<int>? triggeredAt,
    Expression<String>? status,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (notificationId != null) 'notification_id': notificationId,
      if (targetType != null) 'target_type': targetType,
      if (targetId != null) 'target_id': targetId,
      if (reminderKind != null) 'reminder_kind': reminderKind,
      if (offsetDays != null) 'offset_days': offsetDays,
      if (cycleAnchorAt != null) 'cycle_anchor_at': cycleAnchorAt,
      if (scheduledAt != null) 'scheduled_at': scheduledAt,
      if (triggeredAt != null) 'triggered_at': triggeredAt,
      if (status != null) 'status': status,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReminderLogsCompanion copyWith({
    Value<String>? id,
    Value<int>? notificationId,
    Value<ReminderTargetType>? targetType,
    Value<String>? targetId,
    Value<ReminderKind>? reminderKind,
    Value<int>? offsetDays,
    Value<int>? cycleAnchorAt,
    Value<int>? scheduledAt,
    Value<int?>? triggeredAt,
    Value<ReminderLogStatus>? status,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return ReminderLogsCompanion(
      id: id ?? this.id,
      notificationId: notificationId ?? this.notificationId,
      targetType: targetType ?? this.targetType,
      targetId: targetId ?? this.targetId,
      reminderKind: reminderKind ?? this.reminderKind,
      offsetDays: offsetDays ?? this.offsetDays,
      cycleAnchorAt: cycleAnchorAt ?? this.cycleAnchorAt,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      triggeredAt: triggeredAt ?? this.triggeredAt,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (notificationId.present) {
      map['notification_id'] = Variable<int>(notificationId.value);
    }
    if (targetType.present) {
      map['target_type'] = Variable<String>(
        $ReminderLogsTable.$convertertargetType.toSql(targetType.value),
      );
    }
    if (targetId.present) {
      map['target_id'] = Variable<String>(targetId.value);
    }
    if (reminderKind.present) {
      map['reminder_kind'] = Variable<String>(
        $ReminderLogsTable.$converterreminderKind.toSql(reminderKind.value),
      );
    }
    if (offsetDays.present) {
      map['offset_days'] = Variable<int>(offsetDays.value);
    }
    if (cycleAnchorAt.present) {
      map['cycle_anchor_at'] = Variable<int>(cycleAnchorAt.value);
    }
    if (scheduledAt.present) {
      map['scheduled_at'] = Variable<int>(scheduledAt.value);
    }
    if (triggeredAt.present) {
      map['triggered_at'] = Variable<int>(triggeredAt.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(
        $ReminderLogsTable.$converterstatus.toSql(status.value),
      );
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReminderLogsCompanion(')
          ..write('id: $id, ')
          ..write('notificationId: $notificationId, ')
          ..write('targetType: $targetType, ')
          ..write('targetId: $targetId, ')
          ..write('reminderKind: $reminderKind, ')
          ..write('offsetDays: $offsetDays, ')
          ..write('cycleAnchorAt: $cycleAnchorAt, ')
          ..write('scheduledAt: $scheduledAt, ')
          ..write('triggeredAt: $triggeredAt, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ExchangeRatesTable extends ExchangeRates
    with TableInfo<$ExchangeRatesTable, ExchangeRateRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExchangeRatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _fromCurrencyMeta = const VerificationMeta(
    'fromCurrency',
  );
  @override
  late final GeneratedColumn<String> fromCurrency = GeneratedColumn<String>(
    'from_currency',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 3,
      maxTextLength: 3,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _toCurrencyMeta = const VerificationMeta(
    'toCurrency',
  );
  @override
  late final GeneratedColumn<String> toCurrency = GeneratedColumn<String>(
    'to_currency',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 3,
      maxTextLength: 3,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rateMicrosMeta = const VerificationMeta(
    'rateMicros',
  );
  @override
  late final GeneratedColumn<int> rateMicros = GeneratedColumn<int>(
    'rate_micros',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isUserOverrideMeta = const VerificationMeta(
    'isUserOverride',
  );
  @override
  late final GeneratedColumn<bool> isUserOverride = GeneratedColumn<bool>(
    'is_user_override',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_user_override" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    fromCurrency,
    toCurrency,
    rateMicros,
    isUserOverride,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'exchange_rates';
  @override
  VerificationContext validateIntegrity(
    Insertable<ExchangeRateRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('from_currency')) {
      context.handle(
        _fromCurrencyMeta,
        fromCurrency.isAcceptableOrUnknown(
          data['from_currency']!,
          _fromCurrencyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_fromCurrencyMeta);
    }
    if (data.containsKey('to_currency')) {
      context.handle(
        _toCurrencyMeta,
        toCurrency.isAcceptableOrUnknown(data['to_currency']!, _toCurrencyMeta),
      );
    } else if (isInserting) {
      context.missing(_toCurrencyMeta);
    }
    if (data.containsKey('rate_micros')) {
      context.handle(
        _rateMicrosMeta,
        rateMicros.isAcceptableOrUnknown(data['rate_micros']!, _rateMicrosMeta),
      );
    } else if (isInserting) {
      context.missing(_rateMicrosMeta);
    }
    if (data.containsKey('is_user_override')) {
      context.handle(
        _isUserOverrideMeta,
        isUserOverride.isAcceptableOrUnknown(
          data['is_user_override']!,
          _isUserOverrideMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {fromCurrency, toCurrency};
  @override
  ExchangeRateRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ExchangeRateRow(
      fromCurrency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}from_currency'],
      )!,
      toCurrency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}to_currency'],
      )!,
      rateMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rate_micros'],
      )!,
      isUserOverride: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_user_override'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ExchangeRatesTable createAlias(String alias) {
    return $ExchangeRatesTable(attachedDatabase, alias);
  }
}

class ExchangeRateRow extends DataClass implements Insertable<ExchangeRateRow> {
  /// Source ISO 4217 code (e.g. 'USD').
  final String fromCurrency;

  /// Target ISO 4217 code (e.g. 'CNY').
  final String toCurrency;

  /// 1 unit of fromCurrency = (rateMicros / 1_000_000) units of toCurrency.
  final int rateMicros;
  final bool isUserOverride;
  final int updatedAt;
  const ExchangeRateRow({
    required this.fromCurrency,
    required this.toCurrency,
    required this.rateMicros,
    required this.isUserOverride,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['from_currency'] = Variable<String>(fromCurrency);
    map['to_currency'] = Variable<String>(toCurrency);
    map['rate_micros'] = Variable<int>(rateMicros);
    map['is_user_override'] = Variable<bool>(isUserOverride);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  ExchangeRatesCompanion toCompanion(bool nullToAbsent) {
    return ExchangeRatesCompanion(
      fromCurrency: Value(fromCurrency),
      toCurrency: Value(toCurrency),
      rateMicros: Value(rateMicros),
      isUserOverride: Value(isUserOverride),
      updatedAt: Value(updatedAt),
    );
  }

  factory ExchangeRateRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ExchangeRateRow(
      fromCurrency: serializer.fromJson<String>(json['fromCurrency']),
      toCurrency: serializer.fromJson<String>(json['toCurrency']),
      rateMicros: serializer.fromJson<int>(json['rateMicros']),
      isUserOverride: serializer.fromJson<bool>(json['isUserOverride']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'fromCurrency': serializer.toJson<String>(fromCurrency),
      'toCurrency': serializer.toJson<String>(toCurrency),
      'rateMicros': serializer.toJson<int>(rateMicros),
      'isUserOverride': serializer.toJson<bool>(isUserOverride),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  ExchangeRateRow copyWith({
    String? fromCurrency,
    String? toCurrency,
    int? rateMicros,
    bool? isUserOverride,
    int? updatedAt,
  }) => ExchangeRateRow(
    fromCurrency: fromCurrency ?? this.fromCurrency,
    toCurrency: toCurrency ?? this.toCurrency,
    rateMicros: rateMicros ?? this.rateMicros,
    isUserOverride: isUserOverride ?? this.isUserOverride,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ExchangeRateRow copyWithCompanion(ExchangeRatesCompanion data) {
    return ExchangeRateRow(
      fromCurrency: data.fromCurrency.present
          ? data.fromCurrency.value
          : this.fromCurrency,
      toCurrency: data.toCurrency.present
          ? data.toCurrency.value
          : this.toCurrency,
      rateMicros: data.rateMicros.present
          ? data.rateMicros.value
          : this.rateMicros,
      isUserOverride: data.isUserOverride.present
          ? data.isUserOverride.value
          : this.isUserOverride,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ExchangeRateRow(')
          ..write('fromCurrency: $fromCurrency, ')
          ..write('toCurrency: $toCurrency, ')
          ..write('rateMicros: $rateMicros, ')
          ..write('isUserOverride: $isUserOverride, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    fromCurrency,
    toCurrency,
    rateMicros,
    isUserOverride,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExchangeRateRow &&
          other.fromCurrency == this.fromCurrency &&
          other.toCurrency == this.toCurrency &&
          other.rateMicros == this.rateMicros &&
          other.isUserOverride == this.isUserOverride &&
          other.updatedAt == this.updatedAt);
}

class ExchangeRatesCompanion extends UpdateCompanion<ExchangeRateRow> {
  final Value<String> fromCurrency;
  final Value<String> toCurrency;
  final Value<int> rateMicros;
  final Value<bool> isUserOverride;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const ExchangeRatesCompanion({
    this.fromCurrency = const Value.absent(),
    this.toCurrency = const Value.absent(),
    this.rateMicros = const Value.absent(),
    this.isUserOverride = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ExchangeRatesCompanion.insert({
    required String fromCurrency,
    required String toCurrency,
    required int rateMicros,
    this.isUserOverride = const Value.absent(),
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : fromCurrency = Value(fromCurrency),
       toCurrency = Value(toCurrency),
       rateMicros = Value(rateMicros),
       updatedAt = Value(updatedAt);
  static Insertable<ExchangeRateRow> custom({
    Expression<String>? fromCurrency,
    Expression<String>? toCurrency,
    Expression<int>? rateMicros,
    Expression<bool>? isUserOverride,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (fromCurrency != null) 'from_currency': fromCurrency,
      if (toCurrency != null) 'to_currency': toCurrency,
      if (rateMicros != null) 'rate_micros': rateMicros,
      if (isUserOverride != null) 'is_user_override': isUserOverride,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ExchangeRatesCompanion copyWith({
    Value<String>? fromCurrency,
    Value<String>? toCurrency,
    Value<int>? rateMicros,
    Value<bool>? isUserOverride,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return ExchangeRatesCompanion(
      fromCurrency: fromCurrency ?? this.fromCurrency,
      toCurrency: toCurrency ?? this.toCurrency,
      rateMicros: rateMicros ?? this.rateMicros,
      isUserOverride: isUserOverride ?? this.isUserOverride,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (fromCurrency.present) {
      map['from_currency'] = Variable<String>(fromCurrency.value);
    }
    if (toCurrency.present) {
      map['to_currency'] = Variable<String>(toCurrency.value);
    }
    if (rateMicros.present) {
      map['rate_micros'] = Variable<int>(rateMicros.value);
    }
    if (isUserOverride.present) {
      map['is_user_override'] = Variable<bool>(isUserOverride.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExchangeRatesCompanion(')
          ..write('fromCurrency: $fromCurrency, ')
          ..write('toCurrency: $toCurrency, ')
          ..write('rateMicros: $rateMicros, ')
          ..write('isUserOverride: $isUserOverride, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ImportBatchesTable extends ImportBatches
    with TableInfo<$ImportBatchesTable, ImportBatchRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ImportBatchesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 36,
      maxTextLength: 36,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<LedgerImportSource, String>
  source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<LedgerImportSource>($ImportBatchesTable.$convertersource);
  static const VerificationMeta _filenameMeta = const VerificationMeta(
    'filename',
  );
  @override
  late final GeneratedColumn<String> filename = GeneratedColumn<String>(
    'filename',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 255,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _importedCountMeta = const VerificationMeta(
    'importedCount',
  );
  @override
  late final GeneratedColumn<int> importedCount = GeneratedColumn<int>(
    'imported_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _skippedCountMeta = const VerificationMeta(
    'skippedCount',
  );
  @override
  late final GeneratedColumn<int> skippedCount = GeneratedColumn<int>(
    'skipped_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _duplicateCountMeta = const VerificationMeta(
    'duplicateCount',
  );
  @override
  late final GeneratedColumn<int> duplicateCount = GeneratedColumn<int>(
    'duplicate_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    source,
    filename,
    importedCount,
    skippedCount,
    duplicateCount,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'import_batches';
  @override
  VerificationContext validateIntegrity(
    Insertable<ImportBatchRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('filename')) {
      context.handle(
        _filenameMeta,
        filename.isAcceptableOrUnknown(data['filename']!, _filenameMeta),
      );
    } else if (isInserting) {
      context.missing(_filenameMeta);
    }
    if (data.containsKey('imported_count')) {
      context.handle(
        _importedCountMeta,
        importedCount.isAcceptableOrUnknown(
          data['imported_count']!,
          _importedCountMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_importedCountMeta);
    }
    if (data.containsKey('skipped_count')) {
      context.handle(
        _skippedCountMeta,
        skippedCount.isAcceptableOrUnknown(
          data['skipped_count']!,
          _skippedCountMeta,
        ),
      );
    }
    if (data.containsKey('duplicate_count')) {
      context.handle(
        _duplicateCountMeta,
        duplicateCount.isAcceptableOrUnknown(
          data['duplicate_count']!,
          _duplicateCountMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ImportBatchRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ImportBatchRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      source: $ImportBatchesTable.$convertersource.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}source'],
        )!,
      ),
      filename: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}filename'],
      )!,
      importedCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}imported_count'],
      )!,
      skippedCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}skipped_count'],
      )!,
      duplicateCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duplicate_count'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $ImportBatchesTable createAlias(String alias) {
    return $ImportBatchesTable(attachedDatabase, alias);
  }

  static TypeConverter<LedgerImportSource, String> $convertersource =
      const LedgerImportSourceConverter();
}

class ImportBatchRow extends DataClass implements Insertable<ImportBatchRow> {
  /// Lowercase 36-char UUID v4.
  final String id;

  /// `'wechat'` | `'alipay'` | `'bank'` (never `'manual'`).
  final LedgerImportSource source;

  /// Original uploaded filename sanitized to <= 255 chars.
  final String filename;

  /// Number of ledger transactions inserted by this batch (>= 0).
  final int importedCount;

  /// Number of neutral/refund/closed/invalid rows skipped (>= 0).
  final int skippedCount;

  /// Number of exact or cross-source duplicate rows excluded (>= 0).
  final int duplicateCount;

  /// UTC epoch_ms when this batch was committed.
  final int createdAt;
  const ImportBatchRow({
    required this.id,
    required this.source,
    required this.filename,
    required this.importedCount,
    required this.skippedCount,
    required this.duplicateCount,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    {
      map['source'] = Variable<String>(
        $ImportBatchesTable.$convertersource.toSql(source),
      );
    }
    map['filename'] = Variable<String>(filename);
    map['imported_count'] = Variable<int>(importedCount);
    map['skipped_count'] = Variable<int>(skippedCount);
    map['duplicate_count'] = Variable<int>(duplicateCount);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  ImportBatchesCompanion toCompanion(bool nullToAbsent) {
    return ImportBatchesCompanion(
      id: Value(id),
      source: Value(source),
      filename: Value(filename),
      importedCount: Value(importedCount),
      skippedCount: Value(skippedCount),
      duplicateCount: Value(duplicateCount),
      createdAt: Value(createdAt),
    );
  }

  factory ImportBatchRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ImportBatchRow(
      id: serializer.fromJson<String>(json['id']),
      source: serializer.fromJson<LedgerImportSource>(json['source']),
      filename: serializer.fromJson<String>(json['filename']),
      importedCount: serializer.fromJson<int>(json['importedCount']),
      skippedCount: serializer.fromJson<int>(json['skippedCount']),
      duplicateCount: serializer.fromJson<int>(json['duplicateCount']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'source': serializer.toJson<LedgerImportSource>(source),
      'filename': serializer.toJson<String>(filename),
      'importedCount': serializer.toJson<int>(importedCount),
      'skippedCount': serializer.toJson<int>(skippedCount),
      'duplicateCount': serializer.toJson<int>(duplicateCount),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  ImportBatchRow copyWith({
    String? id,
    LedgerImportSource? source,
    String? filename,
    int? importedCount,
    int? skippedCount,
    int? duplicateCount,
    int? createdAt,
  }) => ImportBatchRow(
    id: id ?? this.id,
    source: source ?? this.source,
    filename: filename ?? this.filename,
    importedCount: importedCount ?? this.importedCount,
    skippedCount: skippedCount ?? this.skippedCount,
    duplicateCount: duplicateCount ?? this.duplicateCount,
    createdAt: createdAt ?? this.createdAt,
  );
  ImportBatchRow copyWithCompanion(ImportBatchesCompanion data) {
    return ImportBatchRow(
      id: data.id.present ? data.id.value : this.id,
      source: data.source.present ? data.source.value : this.source,
      filename: data.filename.present ? data.filename.value : this.filename,
      importedCount: data.importedCount.present
          ? data.importedCount.value
          : this.importedCount,
      skippedCount: data.skippedCount.present
          ? data.skippedCount.value
          : this.skippedCount,
      duplicateCount: data.duplicateCount.present
          ? data.duplicateCount.value
          : this.duplicateCount,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ImportBatchRow(')
          ..write('id: $id, ')
          ..write('source: $source, ')
          ..write('filename: $filename, ')
          ..write('importedCount: $importedCount, ')
          ..write('skippedCount: $skippedCount, ')
          ..write('duplicateCount: $duplicateCount, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    source,
    filename,
    importedCount,
    skippedCount,
    duplicateCount,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ImportBatchRow &&
          other.id == this.id &&
          other.source == this.source &&
          other.filename == this.filename &&
          other.importedCount == this.importedCount &&
          other.skippedCount == this.skippedCount &&
          other.duplicateCount == this.duplicateCount &&
          other.createdAt == this.createdAt);
}

class ImportBatchesCompanion extends UpdateCompanion<ImportBatchRow> {
  final Value<String> id;
  final Value<LedgerImportSource> source;
  final Value<String> filename;
  final Value<int> importedCount;
  final Value<int> skippedCount;
  final Value<int> duplicateCount;
  final Value<int> createdAt;
  final Value<int> rowid;
  const ImportBatchesCompanion({
    this.id = const Value.absent(),
    this.source = const Value.absent(),
    this.filename = const Value.absent(),
    this.importedCount = const Value.absent(),
    this.skippedCount = const Value.absent(),
    this.duplicateCount = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ImportBatchesCompanion.insert({
    required String id,
    required LedgerImportSource source,
    required String filename,
    required int importedCount,
    this.skippedCount = const Value.absent(),
    this.duplicateCount = const Value.absent(),
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       source = Value(source),
       filename = Value(filename),
       importedCount = Value(importedCount),
       createdAt = Value(createdAt);
  static Insertable<ImportBatchRow> custom({
    Expression<String>? id,
    Expression<String>? source,
    Expression<String>? filename,
    Expression<int>? importedCount,
    Expression<int>? skippedCount,
    Expression<int>? duplicateCount,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (source != null) 'source': source,
      if (filename != null) 'filename': filename,
      if (importedCount != null) 'imported_count': importedCount,
      if (skippedCount != null) 'skipped_count': skippedCount,
      if (duplicateCount != null) 'duplicate_count': duplicateCount,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ImportBatchesCompanion copyWith({
    Value<String>? id,
    Value<LedgerImportSource>? source,
    Value<String>? filename,
    Value<int>? importedCount,
    Value<int>? skippedCount,
    Value<int>? duplicateCount,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return ImportBatchesCompanion(
      id: id ?? this.id,
      source: source ?? this.source,
      filename: filename ?? this.filename,
      importedCount: importedCount ?? this.importedCount,
      skippedCount: skippedCount ?? this.skippedCount,
      duplicateCount: duplicateCount ?? this.duplicateCount,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(
        $ImportBatchesTable.$convertersource.toSql(source.value),
      );
    }
    if (filename.present) {
      map['filename'] = Variable<String>(filename.value);
    }
    if (importedCount.present) {
      map['imported_count'] = Variable<int>(importedCount.value);
    }
    if (skippedCount.present) {
      map['skipped_count'] = Variable<int>(skippedCount.value);
    }
    if (duplicateCount.present) {
      map['duplicate_count'] = Variable<int>(duplicateCount.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ImportBatchesCompanion(')
          ..write('id: $id, ')
          ..write('source: $source, ')
          ..write('filename: $filename, ')
          ..write('importedCount: $importedCount, ')
          ..write('skippedCount: $skippedCount, ')
          ..write('duplicateCount: $duplicateCount, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LedgerTransactionsTable extends LedgerTransactions
    with TableInfo<$LedgerTransactionsTable, LedgerTransactionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LedgerTransactionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 36,
      maxTextLength: 36,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<LedgerTransactionType, String>
  type =
      GeneratedColumn<String>(
        'type',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<LedgerTransactionType>(
        $LedgerTransactionsTable.$convertertype,
      );
  @override
  late final GeneratedColumnWithTypeConverter<LedgerCategory, String> category =
      GeneratedColumn<String>(
        'category',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<LedgerCategory>(
        $LedgerTransactionsTable.$convertercategory,
      );
  static const VerificationMeta _subCategoryMeta = const VerificationMeta(
    'subCategory',
  );
  @override
  late final GeneratedColumn<String> subCategory = GeneratedColumn<String>(
    'sub_category',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 0,
      maxTextLength: 60,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _amountMinorMeta = const VerificationMeta(
    'amountMinor',
  );
  @override
  late final GeneratedColumn<int> amountMinor = GeneratedColumn<int>(
    'amount_minor',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currencyMeta = const VerificationMeta(
    'currency',
  );
  @override
  late final GeneratedColumn<String> currency = GeneratedColumn<String>(
    'currency',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 3,
      maxTextLength: 3,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _baseCurrencyMeta = const VerificationMeta(
    'baseCurrency',
  );
  @override
  late final GeneratedColumn<String> baseCurrency = GeneratedColumn<String>(
    'base_currency',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 3,
      maxTextLength: 3,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _exchangeRateMicrosMeta =
      const VerificationMeta('exchangeRateMicros');
  @override
  late final GeneratedColumn<int> exchangeRateMicros = GeneratedColumn<int>(
    'exchange_rate_micros',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1000000),
  );
  static const VerificationMeta _convertedAmountMinorMeta =
      const VerificationMeta('convertedAmountMinor');
  @override
  late final GeneratedColumn<int> convertedAmountMinor = GeneratedColumn<int>(
    'converted_amount_minor',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<PaymentAccount, String> account =
      GeneratedColumn<String>(
        'account',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('other'),
      ).withConverter<PaymentAccount>(
        $LedgerTransactionsTable.$converteraccount,
      );
  static const VerificationMeta _occurredAtMeta = const VerificationMeta(
    'occurredAt',
  );
  @override
  late final GeneratedColumn<int> occurredAt = GeneratedColumn<int>(
    'occurred_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _merchantMeta = const VerificationMeta(
    'merchant',
  );
  @override
  late final GeneratedColumn<String> merchant = GeneratedColumn<String>(
    'merchant',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 0,
      maxTextLength: 200,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 0,
      maxTextLength: 500,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _isReimbursableMeta = const VerificationMeta(
    'isReimbursable',
  );
  @override
  late final GeneratedColumn<bool> isReimbursable = GeneratedColumn<bool>(
    'is_reimbursable',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_reimbursable" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _linkedExpenseIdMeta = const VerificationMeta(
    'linkedExpenseId',
  );
  @override
  late final GeneratedColumn<String> linkedExpenseId = GeneratedColumn<String>(
    'linked_expense_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES expense_items (id) ON UPDATE CASCADE ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _linkedSubscriptionIdMeta =
      const VerificationMeta('linkedSubscriptionId');
  @override
  late final GeneratedColumn<String> linkedSubscriptionId =
      GeneratedColumn<String>(
        'linked_subscription_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES subscriptions (id) ON UPDATE CASCADE ON DELETE SET NULL',
        ),
      );
  static const VerificationMeta _subscriptionCycleDateUtcMeta =
      const VerificationMeta('subscriptionCycleDateUtc');
  @override
  late final GeneratedColumn<int> subscriptionCycleDateUtc =
      GeneratedColumn<int>(
        'subscription_cycle_date_utc',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      );
  @override
  late final GeneratedColumnWithTypeConverter<LedgerImportSource?, String>
  importSource =
      GeneratedColumn<String>(
        'import_source',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      ).withConverter<LedgerImportSource?>(
        $LedgerTransactionsTable.$converterimportSourcen,
      );
  static const VerificationMeta _externalTxIdMeta = const VerificationMeta(
    'externalTxId',
  );
  @override
  late final GeneratedColumn<String> externalTxId = GeneratedColumn<String>(
    'external_tx_id',
    aliasedName,
    true,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 128,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _importBatchIdMeta = const VerificationMeta(
    'importBatchId',
  );
  @override
  late final GeneratedColumn<String> importBatchId = GeneratedColumn<String>(
    'import_batch_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES import_batches (id) ON UPDATE CASCADE ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _importFingerprintMeta = const VerificationMeta(
    'importFingerprint',
  );
  @override
  late final GeneratedColumn<String> importFingerprint =
      GeneratedColumn<String>(
        'import_fingerprint',
        aliasedName,
        true,
        additionalChecks: GeneratedColumn.checkTextLength(
          minTextLength: 16,
          maxTextLength: 128,
        ),
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    type,
    category,
    subCategory,
    amountMinor,
    currency,
    baseCurrency,
    exchangeRateMicros,
    convertedAmountMinor,
    account,
    occurredAt,
    merchant,
    notes,
    isReimbursable,
    linkedExpenseId,
    linkedSubscriptionId,
    subscriptionCycleDateUtc,
    importSource,
    externalTxId,
    importBatchId,
    importFingerprint,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ledger_transactions';
  @override
  VerificationContext validateIntegrity(
    Insertable<LedgerTransactionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('sub_category')) {
      context.handle(
        _subCategoryMeta,
        subCategory.isAcceptableOrUnknown(
          data['sub_category']!,
          _subCategoryMeta,
        ),
      );
    }
    if (data.containsKey('amount_minor')) {
      context.handle(
        _amountMinorMeta,
        amountMinor.isAcceptableOrUnknown(
          data['amount_minor']!,
          _amountMinorMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_amountMinorMeta);
    }
    if (data.containsKey('currency')) {
      context.handle(
        _currencyMeta,
        currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta),
      );
    } else if (isInserting) {
      context.missing(_currencyMeta);
    }
    if (data.containsKey('base_currency')) {
      context.handle(
        _baseCurrencyMeta,
        baseCurrency.isAcceptableOrUnknown(
          data['base_currency']!,
          _baseCurrencyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_baseCurrencyMeta);
    }
    if (data.containsKey('exchange_rate_micros')) {
      context.handle(
        _exchangeRateMicrosMeta,
        exchangeRateMicros.isAcceptableOrUnknown(
          data['exchange_rate_micros']!,
          _exchangeRateMicrosMeta,
        ),
      );
    }
    if (data.containsKey('converted_amount_minor')) {
      context.handle(
        _convertedAmountMinorMeta,
        convertedAmountMinor.isAcceptableOrUnknown(
          data['converted_amount_minor']!,
          _convertedAmountMinorMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_convertedAmountMinorMeta);
    }
    if (data.containsKey('occurred_at')) {
      context.handle(
        _occurredAtMeta,
        occurredAt.isAcceptableOrUnknown(data['occurred_at']!, _occurredAtMeta),
      );
    } else if (isInserting) {
      context.missing(_occurredAtMeta);
    }
    if (data.containsKey('merchant')) {
      context.handle(
        _merchantMeta,
        merchant.isAcceptableOrUnknown(data['merchant']!, _merchantMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('is_reimbursable')) {
      context.handle(
        _isReimbursableMeta,
        isReimbursable.isAcceptableOrUnknown(
          data['is_reimbursable']!,
          _isReimbursableMeta,
        ),
      );
    }
    if (data.containsKey('linked_expense_id')) {
      context.handle(
        _linkedExpenseIdMeta,
        linkedExpenseId.isAcceptableOrUnknown(
          data['linked_expense_id']!,
          _linkedExpenseIdMeta,
        ),
      );
    }
    if (data.containsKey('linked_subscription_id')) {
      context.handle(
        _linkedSubscriptionIdMeta,
        linkedSubscriptionId.isAcceptableOrUnknown(
          data['linked_subscription_id']!,
          _linkedSubscriptionIdMeta,
        ),
      );
    }
    if (data.containsKey('subscription_cycle_date_utc')) {
      context.handle(
        _subscriptionCycleDateUtcMeta,
        subscriptionCycleDateUtc.isAcceptableOrUnknown(
          data['subscription_cycle_date_utc']!,
          _subscriptionCycleDateUtcMeta,
        ),
      );
    }
    if (data.containsKey('external_tx_id')) {
      context.handle(
        _externalTxIdMeta,
        externalTxId.isAcceptableOrUnknown(
          data['external_tx_id']!,
          _externalTxIdMeta,
        ),
      );
    }
    if (data.containsKey('import_batch_id')) {
      context.handle(
        _importBatchIdMeta,
        importBatchId.isAcceptableOrUnknown(
          data['import_batch_id']!,
          _importBatchIdMeta,
        ),
      );
    }
    if (data.containsKey('import_fingerprint')) {
      context.handle(
        _importFingerprintMeta,
        importFingerprint.isAcceptableOrUnknown(
          data['import_fingerprint']!,
          _importFingerprintMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LedgerTransactionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LedgerTransactionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      type: $LedgerTransactionsTable.$convertertype.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}type'],
        )!,
      ),
      category: $LedgerTransactionsTable.$convertercategory.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}category'],
        )!,
      ),
      subCategory: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sub_category'],
      )!,
      amountMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_minor'],
      )!,
      currency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency'],
      )!,
      baseCurrency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}base_currency'],
      )!,
      exchangeRateMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}exchange_rate_micros'],
      )!,
      convertedAmountMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}converted_amount_minor'],
      )!,
      account: $LedgerTransactionsTable.$converteraccount.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}account'],
        )!,
      ),
      occurredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}occurred_at'],
      )!,
      merchant: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}merchant'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      isReimbursable: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_reimbursable'],
      )!,
      linkedExpenseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}linked_expense_id'],
      ),
      linkedSubscriptionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}linked_subscription_id'],
      ),
      subscriptionCycleDateUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}subscription_cycle_date_utc'],
      ),
      importSource: $LedgerTransactionsTable.$converterimportSourcen.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}import_source'],
        ),
      ),
      externalTxId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}external_tx_id'],
      ),
      importBatchId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}import_batch_id'],
      ),
      importFingerprint: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}import_fingerprint'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LedgerTransactionsTable createAlias(String alias) {
    return $LedgerTransactionsTable(attachedDatabase, alias);
  }

  static TypeConverter<LedgerTransactionType, String> $convertertype =
      const LedgerTransactionTypeConverter();
  static TypeConverter<LedgerCategory, String> $convertercategory =
      const LedgerCategoryConverter();
  static TypeConverter<PaymentAccount, String> $converteraccount =
      const PaymentAccountConverter();
  static TypeConverter<LedgerImportSource, String> $converterimportSource =
      const LedgerImportSourceConverter();
  static TypeConverter<LedgerImportSource?, String?> $converterimportSourcen =
      NullAwareTypeConverter.wrap($converterimportSource);
}

class LedgerTransactionRow extends DataClass
    implements Insertable<LedgerTransactionRow> {
  /// Lowercase 36-char UUID v4.
  final String id;

  /// `'expense'` | `'income'`.
  final LedgerTransactionType type;

  /// One of 29 stable `snake_case` [LedgerCategory] values.
  final LedgerCategory category;

  /// Optional user/catalog sub-category tag (0..60 chars, default empty).
  final String subCategory;

  /// Strictly positive integer minor units in [currency]. NEVER double.
  final int amountMinor;

  /// ISO 4217 uppercase 3-letter code of original transaction currency.
  final String currency;

  /// ISO 4217 uppercase 3-letter code of [convertedAmountMinor] snapshot.
  final String baseCurrency;

  /// Fixed-point FX rate scaled by 1_000_000 (1_000_000 == 1.000000).
  /// Converts 1 unit of [currency] -> [baseCurrency].
  final int exchangeRateMicros;

  /// Exact integer minor units in [baseCurrency] computed via `Money.convertTo()`.
  final int convertedAmountMinor;

  /// Payment account tag (`'wechat'`|`'alipay'`|`'bank_card'`|`'credit_card'`|`'cash'`|`'other'`).
  final PaymentAccount account;

  /// UTC midnight epoch_ms of the transaction calendar date.
  final int occurredAt;
  final String merchant;
  final String notes;

  /// True if user flagged this expense as company-reimbursable advance.
  final bool isReimbursable;

  /// Nullable 1:1 link to claims `expense_items.id` (`ON DELETE SET NULL`).
  final String? linkedExpenseId;

  /// Nullable link to `subscriptions.id` (`ON DELETE SET NULL`).
  final String? linkedSubscriptionId;

  /// UTC midnight epoch_ms of the exact subscription billing/trial cycle date
  /// logged by this entry. Paired with [linkedSubscriptionId] in `ux_ledger_sub_cycle`.
  final int? subscriptionCycleDateUtc;

  /// Origin source (`'manual'`|`'wechat'`|`'alipay'`|`'bank'`).
  /// Nullable so v2->v3 `ALTER TABLE ADD COLUMN` leaves existing v2 rows valid
  /// (`NULL` semantically equals `LedgerImportSource.manual`).
  final LedgerImportSource? importSource;

  /// Trimmed external transaction ID from WeChat (`交易单号`), Alipay (`交易订单号`),
  /// or Bank statement (`交易流水号`/`业务参考号`). Max 128 chars.
  final String? externalTxId;

  /// Nullable FK to `import_batches.id` enabling 1-tap full batch undo (`ON DELETE SET NULL`).
  final String? importBatchId;

  /// Deterministic lowercase 64-char SHA-256 fingerprint for idempotent dedup
  /// of bank statements lacking an external transaction ID.
  final String? importFingerprint;
  final int createdAt;
  final int updatedAt;
  const LedgerTransactionRow({
    required this.id,
    required this.type,
    required this.category,
    required this.subCategory,
    required this.amountMinor,
    required this.currency,
    required this.baseCurrency,
    required this.exchangeRateMicros,
    required this.convertedAmountMinor,
    required this.account,
    required this.occurredAt,
    required this.merchant,
    required this.notes,
    required this.isReimbursable,
    this.linkedExpenseId,
    this.linkedSubscriptionId,
    this.subscriptionCycleDateUtc,
    this.importSource,
    this.externalTxId,
    this.importBatchId,
    this.importFingerprint,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    {
      map['type'] = Variable<String>(
        $LedgerTransactionsTable.$convertertype.toSql(type),
      );
    }
    {
      map['category'] = Variable<String>(
        $LedgerTransactionsTable.$convertercategory.toSql(category),
      );
    }
    map['sub_category'] = Variable<String>(subCategory);
    map['amount_minor'] = Variable<int>(amountMinor);
    map['currency'] = Variable<String>(currency);
    map['base_currency'] = Variable<String>(baseCurrency);
    map['exchange_rate_micros'] = Variable<int>(exchangeRateMicros);
    map['converted_amount_minor'] = Variable<int>(convertedAmountMinor);
    {
      map['account'] = Variable<String>(
        $LedgerTransactionsTable.$converteraccount.toSql(account),
      );
    }
    map['occurred_at'] = Variable<int>(occurredAt);
    map['merchant'] = Variable<String>(merchant);
    map['notes'] = Variable<String>(notes);
    map['is_reimbursable'] = Variable<bool>(isReimbursable);
    if (!nullToAbsent || linkedExpenseId != null) {
      map['linked_expense_id'] = Variable<String>(linkedExpenseId);
    }
    if (!nullToAbsent || linkedSubscriptionId != null) {
      map['linked_subscription_id'] = Variable<String>(linkedSubscriptionId);
    }
    if (!nullToAbsent || subscriptionCycleDateUtc != null) {
      map['subscription_cycle_date_utc'] = Variable<int>(
        subscriptionCycleDateUtc,
      );
    }
    if (!nullToAbsent || importSource != null) {
      map['import_source'] = Variable<String>(
        $LedgerTransactionsTable.$converterimportSourcen.toSql(importSource),
      );
    }
    if (!nullToAbsent || externalTxId != null) {
      map['external_tx_id'] = Variable<String>(externalTxId);
    }
    if (!nullToAbsent || importBatchId != null) {
      map['import_batch_id'] = Variable<String>(importBatchId);
    }
    if (!nullToAbsent || importFingerprint != null) {
      map['import_fingerprint'] = Variable<String>(importFingerprint);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  LedgerTransactionsCompanion toCompanion(bool nullToAbsent) {
    return LedgerTransactionsCompanion(
      id: Value(id),
      type: Value(type),
      category: Value(category),
      subCategory: Value(subCategory),
      amountMinor: Value(amountMinor),
      currency: Value(currency),
      baseCurrency: Value(baseCurrency),
      exchangeRateMicros: Value(exchangeRateMicros),
      convertedAmountMinor: Value(convertedAmountMinor),
      account: Value(account),
      occurredAt: Value(occurredAt),
      merchant: Value(merchant),
      notes: Value(notes),
      isReimbursable: Value(isReimbursable),
      linkedExpenseId: linkedExpenseId == null && nullToAbsent
          ? const Value.absent()
          : Value(linkedExpenseId),
      linkedSubscriptionId: linkedSubscriptionId == null && nullToAbsent
          ? const Value.absent()
          : Value(linkedSubscriptionId),
      subscriptionCycleDateUtc: subscriptionCycleDateUtc == null && nullToAbsent
          ? const Value.absent()
          : Value(subscriptionCycleDateUtc),
      importSource: importSource == null && nullToAbsent
          ? const Value.absent()
          : Value(importSource),
      externalTxId: externalTxId == null && nullToAbsent
          ? const Value.absent()
          : Value(externalTxId),
      importBatchId: importBatchId == null && nullToAbsent
          ? const Value.absent()
          : Value(importBatchId),
      importFingerprint: importFingerprint == null && nullToAbsent
          ? const Value.absent()
          : Value(importFingerprint),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory LedgerTransactionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LedgerTransactionRow(
      id: serializer.fromJson<String>(json['id']),
      type: serializer.fromJson<LedgerTransactionType>(json['type']),
      category: serializer.fromJson<LedgerCategory>(json['category']),
      subCategory: serializer.fromJson<String>(json['subCategory']),
      amountMinor: serializer.fromJson<int>(json['amountMinor']),
      currency: serializer.fromJson<String>(json['currency']),
      baseCurrency: serializer.fromJson<String>(json['baseCurrency']),
      exchangeRateMicros: serializer.fromJson<int>(json['exchangeRateMicros']),
      convertedAmountMinor: serializer.fromJson<int>(
        json['convertedAmountMinor'],
      ),
      account: serializer.fromJson<PaymentAccount>(json['account']),
      occurredAt: serializer.fromJson<int>(json['occurredAt']),
      merchant: serializer.fromJson<String>(json['merchant']),
      notes: serializer.fromJson<String>(json['notes']),
      isReimbursable: serializer.fromJson<bool>(json['isReimbursable']),
      linkedExpenseId: serializer.fromJson<String?>(json['linkedExpenseId']),
      linkedSubscriptionId: serializer.fromJson<String?>(
        json['linkedSubscriptionId'],
      ),
      subscriptionCycleDateUtc: serializer.fromJson<int?>(
        json['subscriptionCycleDateUtc'],
      ),
      importSource: serializer.fromJson<LedgerImportSource?>(
        json['importSource'],
      ),
      externalTxId: serializer.fromJson<String?>(json['externalTxId']),
      importBatchId: serializer.fromJson<String?>(json['importBatchId']),
      importFingerprint: serializer.fromJson<String?>(
        json['importFingerprint'],
      ),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'type': serializer.toJson<LedgerTransactionType>(type),
      'category': serializer.toJson<LedgerCategory>(category),
      'subCategory': serializer.toJson<String>(subCategory),
      'amountMinor': serializer.toJson<int>(amountMinor),
      'currency': serializer.toJson<String>(currency),
      'baseCurrency': serializer.toJson<String>(baseCurrency),
      'exchangeRateMicros': serializer.toJson<int>(exchangeRateMicros),
      'convertedAmountMinor': serializer.toJson<int>(convertedAmountMinor),
      'account': serializer.toJson<PaymentAccount>(account),
      'occurredAt': serializer.toJson<int>(occurredAt),
      'merchant': serializer.toJson<String>(merchant),
      'notes': serializer.toJson<String>(notes),
      'isReimbursable': serializer.toJson<bool>(isReimbursable),
      'linkedExpenseId': serializer.toJson<String?>(linkedExpenseId),
      'linkedSubscriptionId': serializer.toJson<String?>(linkedSubscriptionId),
      'subscriptionCycleDateUtc': serializer.toJson<int?>(
        subscriptionCycleDateUtc,
      ),
      'importSource': serializer.toJson<LedgerImportSource?>(importSource),
      'externalTxId': serializer.toJson<String?>(externalTxId),
      'importBatchId': serializer.toJson<String?>(importBatchId),
      'importFingerprint': serializer.toJson<String?>(importFingerprint),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  LedgerTransactionRow copyWith({
    String? id,
    LedgerTransactionType? type,
    LedgerCategory? category,
    String? subCategory,
    int? amountMinor,
    String? currency,
    String? baseCurrency,
    int? exchangeRateMicros,
    int? convertedAmountMinor,
    PaymentAccount? account,
    int? occurredAt,
    String? merchant,
    String? notes,
    bool? isReimbursable,
    Value<String?> linkedExpenseId = const Value.absent(),
    Value<String?> linkedSubscriptionId = const Value.absent(),
    Value<int?> subscriptionCycleDateUtc = const Value.absent(),
    Value<LedgerImportSource?> importSource = const Value.absent(),
    Value<String?> externalTxId = const Value.absent(),
    Value<String?> importBatchId = const Value.absent(),
    Value<String?> importFingerprint = const Value.absent(),
    int? createdAt,
    int? updatedAt,
  }) => LedgerTransactionRow(
    id: id ?? this.id,
    type: type ?? this.type,
    category: category ?? this.category,
    subCategory: subCategory ?? this.subCategory,
    amountMinor: amountMinor ?? this.amountMinor,
    currency: currency ?? this.currency,
    baseCurrency: baseCurrency ?? this.baseCurrency,
    exchangeRateMicros: exchangeRateMicros ?? this.exchangeRateMicros,
    convertedAmountMinor: convertedAmountMinor ?? this.convertedAmountMinor,
    account: account ?? this.account,
    occurredAt: occurredAt ?? this.occurredAt,
    merchant: merchant ?? this.merchant,
    notes: notes ?? this.notes,
    isReimbursable: isReimbursable ?? this.isReimbursable,
    linkedExpenseId: linkedExpenseId.present
        ? linkedExpenseId.value
        : this.linkedExpenseId,
    linkedSubscriptionId: linkedSubscriptionId.present
        ? linkedSubscriptionId.value
        : this.linkedSubscriptionId,
    subscriptionCycleDateUtc: subscriptionCycleDateUtc.present
        ? subscriptionCycleDateUtc.value
        : this.subscriptionCycleDateUtc,
    importSource: importSource.present ? importSource.value : this.importSource,
    externalTxId: externalTxId.present ? externalTxId.value : this.externalTxId,
    importBatchId: importBatchId.present
        ? importBatchId.value
        : this.importBatchId,
    importFingerprint: importFingerprint.present
        ? importFingerprint.value
        : this.importFingerprint,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LedgerTransactionRow copyWithCompanion(LedgerTransactionsCompanion data) {
    return LedgerTransactionRow(
      id: data.id.present ? data.id.value : this.id,
      type: data.type.present ? data.type.value : this.type,
      category: data.category.present ? data.category.value : this.category,
      subCategory: data.subCategory.present
          ? data.subCategory.value
          : this.subCategory,
      amountMinor: data.amountMinor.present
          ? data.amountMinor.value
          : this.amountMinor,
      currency: data.currency.present ? data.currency.value : this.currency,
      baseCurrency: data.baseCurrency.present
          ? data.baseCurrency.value
          : this.baseCurrency,
      exchangeRateMicros: data.exchangeRateMicros.present
          ? data.exchangeRateMicros.value
          : this.exchangeRateMicros,
      convertedAmountMinor: data.convertedAmountMinor.present
          ? data.convertedAmountMinor.value
          : this.convertedAmountMinor,
      account: data.account.present ? data.account.value : this.account,
      occurredAt: data.occurredAt.present
          ? data.occurredAt.value
          : this.occurredAt,
      merchant: data.merchant.present ? data.merchant.value : this.merchant,
      notes: data.notes.present ? data.notes.value : this.notes,
      isReimbursable: data.isReimbursable.present
          ? data.isReimbursable.value
          : this.isReimbursable,
      linkedExpenseId: data.linkedExpenseId.present
          ? data.linkedExpenseId.value
          : this.linkedExpenseId,
      linkedSubscriptionId: data.linkedSubscriptionId.present
          ? data.linkedSubscriptionId.value
          : this.linkedSubscriptionId,
      subscriptionCycleDateUtc: data.subscriptionCycleDateUtc.present
          ? data.subscriptionCycleDateUtc.value
          : this.subscriptionCycleDateUtc,
      importSource: data.importSource.present
          ? data.importSource.value
          : this.importSource,
      externalTxId: data.externalTxId.present
          ? data.externalTxId.value
          : this.externalTxId,
      importBatchId: data.importBatchId.present
          ? data.importBatchId.value
          : this.importBatchId,
      importFingerprint: data.importFingerprint.present
          ? data.importFingerprint.value
          : this.importFingerprint,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LedgerTransactionRow(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('category: $category, ')
          ..write('subCategory: $subCategory, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('currency: $currency, ')
          ..write('baseCurrency: $baseCurrency, ')
          ..write('exchangeRateMicros: $exchangeRateMicros, ')
          ..write('convertedAmountMinor: $convertedAmountMinor, ')
          ..write('account: $account, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('merchant: $merchant, ')
          ..write('notes: $notes, ')
          ..write('isReimbursable: $isReimbursable, ')
          ..write('linkedExpenseId: $linkedExpenseId, ')
          ..write('linkedSubscriptionId: $linkedSubscriptionId, ')
          ..write('subscriptionCycleDateUtc: $subscriptionCycleDateUtc, ')
          ..write('importSource: $importSource, ')
          ..write('externalTxId: $externalTxId, ')
          ..write('importBatchId: $importBatchId, ')
          ..write('importFingerprint: $importFingerprint, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    type,
    category,
    subCategory,
    amountMinor,
    currency,
    baseCurrency,
    exchangeRateMicros,
    convertedAmountMinor,
    account,
    occurredAt,
    merchant,
    notes,
    isReimbursable,
    linkedExpenseId,
    linkedSubscriptionId,
    subscriptionCycleDateUtc,
    importSource,
    externalTxId,
    importBatchId,
    importFingerprint,
    createdAt,
    updatedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LedgerTransactionRow &&
          other.id == this.id &&
          other.type == this.type &&
          other.category == this.category &&
          other.subCategory == this.subCategory &&
          other.amountMinor == this.amountMinor &&
          other.currency == this.currency &&
          other.baseCurrency == this.baseCurrency &&
          other.exchangeRateMicros == this.exchangeRateMicros &&
          other.convertedAmountMinor == this.convertedAmountMinor &&
          other.account == this.account &&
          other.occurredAt == this.occurredAt &&
          other.merchant == this.merchant &&
          other.notes == this.notes &&
          other.isReimbursable == this.isReimbursable &&
          other.linkedExpenseId == this.linkedExpenseId &&
          other.linkedSubscriptionId == this.linkedSubscriptionId &&
          other.subscriptionCycleDateUtc == this.subscriptionCycleDateUtc &&
          other.importSource == this.importSource &&
          other.externalTxId == this.externalTxId &&
          other.importBatchId == this.importBatchId &&
          other.importFingerprint == this.importFingerprint &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class LedgerTransactionsCompanion
    extends UpdateCompanion<LedgerTransactionRow> {
  final Value<String> id;
  final Value<LedgerTransactionType> type;
  final Value<LedgerCategory> category;
  final Value<String> subCategory;
  final Value<int> amountMinor;
  final Value<String> currency;
  final Value<String> baseCurrency;
  final Value<int> exchangeRateMicros;
  final Value<int> convertedAmountMinor;
  final Value<PaymentAccount> account;
  final Value<int> occurredAt;
  final Value<String> merchant;
  final Value<String> notes;
  final Value<bool> isReimbursable;
  final Value<String?> linkedExpenseId;
  final Value<String?> linkedSubscriptionId;
  final Value<int?> subscriptionCycleDateUtc;
  final Value<LedgerImportSource?> importSource;
  final Value<String?> externalTxId;
  final Value<String?> importBatchId;
  final Value<String?> importFingerprint;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const LedgerTransactionsCompanion({
    this.id = const Value.absent(),
    this.type = const Value.absent(),
    this.category = const Value.absent(),
    this.subCategory = const Value.absent(),
    this.amountMinor = const Value.absent(),
    this.currency = const Value.absent(),
    this.baseCurrency = const Value.absent(),
    this.exchangeRateMicros = const Value.absent(),
    this.convertedAmountMinor = const Value.absent(),
    this.account = const Value.absent(),
    this.occurredAt = const Value.absent(),
    this.merchant = const Value.absent(),
    this.notes = const Value.absent(),
    this.isReimbursable = const Value.absent(),
    this.linkedExpenseId = const Value.absent(),
    this.linkedSubscriptionId = const Value.absent(),
    this.subscriptionCycleDateUtc = const Value.absent(),
    this.importSource = const Value.absent(),
    this.externalTxId = const Value.absent(),
    this.importBatchId = const Value.absent(),
    this.importFingerprint = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LedgerTransactionsCompanion.insert({
    required String id,
    required LedgerTransactionType type,
    required LedgerCategory category,
    this.subCategory = const Value.absent(),
    required int amountMinor,
    required String currency,
    required String baseCurrency,
    this.exchangeRateMicros = const Value.absent(),
    required int convertedAmountMinor,
    this.account = const Value.absent(),
    required int occurredAt,
    this.merchant = const Value.absent(),
    this.notes = const Value.absent(),
    this.isReimbursable = const Value.absent(),
    this.linkedExpenseId = const Value.absent(),
    this.linkedSubscriptionId = const Value.absent(),
    this.subscriptionCycleDateUtc = const Value.absent(),
    this.importSource = const Value.absent(),
    this.externalTxId = const Value.absent(),
    this.importBatchId = const Value.absent(),
    this.importFingerprint = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       type = Value(type),
       category = Value(category),
       amountMinor = Value(amountMinor),
       currency = Value(currency),
       baseCurrency = Value(baseCurrency),
       convertedAmountMinor = Value(convertedAmountMinor),
       occurredAt = Value(occurredAt),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<LedgerTransactionRow> custom({
    Expression<String>? id,
    Expression<String>? type,
    Expression<String>? category,
    Expression<String>? subCategory,
    Expression<int>? amountMinor,
    Expression<String>? currency,
    Expression<String>? baseCurrency,
    Expression<int>? exchangeRateMicros,
    Expression<int>? convertedAmountMinor,
    Expression<String>? account,
    Expression<int>? occurredAt,
    Expression<String>? merchant,
    Expression<String>? notes,
    Expression<bool>? isReimbursable,
    Expression<String>? linkedExpenseId,
    Expression<String>? linkedSubscriptionId,
    Expression<int>? subscriptionCycleDateUtc,
    Expression<String>? importSource,
    Expression<String>? externalTxId,
    Expression<String>? importBatchId,
    Expression<String>? importFingerprint,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (type != null) 'type': type,
      if (category != null) 'category': category,
      if (subCategory != null) 'sub_category': subCategory,
      if (amountMinor != null) 'amount_minor': amountMinor,
      if (currency != null) 'currency': currency,
      if (baseCurrency != null) 'base_currency': baseCurrency,
      if (exchangeRateMicros != null)
        'exchange_rate_micros': exchangeRateMicros,
      if (convertedAmountMinor != null)
        'converted_amount_minor': convertedAmountMinor,
      if (account != null) 'account': account,
      if (occurredAt != null) 'occurred_at': occurredAt,
      if (merchant != null) 'merchant': merchant,
      if (notes != null) 'notes': notes,
      if (isReimbursable != null) 'is_reimbursable': isReimbursable,
      if (linkedExpenseId != null) 'linked_expense_id': linkedExpenseId,
      if (linkedSubscriptionId != null)
        'linked_subscription_id': linkedSubscriptionId,
      if (subscriptionCycleDateUtc != null)
        'subscription_cycle_date_utc': subscriptionCycleDateUtc,
      if (importSource != null) 'import_source': importSource,
      if (externalTxId != null) 'external_tx_id': externalTxId,
      if (importBatchId != null) 'import_batch_id': importBatchId,
      if (importFingerprint != null) 'import_fingerprint': importFingerprint,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LedgerTransactionsCompanion copyWith({
    Value<String>? id,
    Value<LedgerTransactionType>? type,
    Value<LedgerCategory>? category,
    Value<String>? subCategory,
    Value<int>? amountMinor,
    Value<String>? currency,
    Value<String>? baseCurrency,
    Value<int>? exchangeRateMicros,
    Value<int>? convertedAmountMinor,
    Value<PaymentAccount>? account,
    Value<int>? occurredAt,
    Value<String>? merchant,
    Value<String>? notes,
    Value<bool>? isReimbursable,
    Value<String?>? linkedExpenseId,
    Value<String?>? linkedSubscriptionId,
    Value<int?>? subscriptionCycleDateUtc,
    Value<LedgerImportSource?>? importSource,
    Value<String?>? externalTxId,
    Value<String?>? importBatchId,
    Value<String?>? importFingerprint,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return LedgerTransactionsCompanion(
      id: id ?? this.id,
      type: type ?? this.type,
      category: category ?? this.category,
      subCategory: subCategory ?? this.subCategory,
      amountMinor: amountMinor ?? this.amountMinor,
      currency: currency ?? this.currency,
      baseCurrency: baseCurrency ?? this.baseCurrency,
      exchangeRateMicros: exchangeRateMicros ?? this.exchangeRateMicros,
      convertedAmountMinor: convertedAmountMinor ?? this.convertedAmountMinor,
      account: account ?? this.account,
      occurredAt: occurredAt ?? this.occurredAt,
      merchant: merchant ?? this.merchant,
      notes: notes ?? this.notes,
      isReimbursable: isReimbursable ?? this.isReimbursable,
      linkedExpenseId: linkedExpenseId ?? this.linkedExpenseId,
      linkedSubscriptionId: linkedSubscriptionId ?? this.linkedSubscriptionId,
      subscriptionCycleDateUtc:
          subscriptionCycleDateUtc ?? this.subscriptionCycleDateUtc,
      importSource: importSource ?? this.importSource,
      externalTxId: externalTxId ?? this.externalTxId,
      importBatchId: importBatchId ?? this.importBatchId,
      importFingerprint: importFingerprint ?? this.importFingerprint,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(
        $LedgerTransactionsTable.$convertertype.toSql(type.value),
      );
    }
    if (category.present) {
      map['category'] = Variable<String>(
        $LedgerTransactionsTable.$convertercategory.toSql(category.value),
      );
    }
    if (subCategory.present) {
      map['sub_category'] = Variable<String>(subCategory.value);
    }
    if (amountMinor.present) {
      map['amount_minor'] = Variable<int>(amountMinor.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    if (baseCurrency.present) {
      map['base_currency'] = Variable<String>(baseCurrency.value);
    }
    if (exchangeRateMicros.present) {
      map['exchange_rate_micros'] = Variable<int>(exchangeRateMicros.value);
    }
    if (convertedAmountMinor.present) {
      map['converted_amount_minor'] = Variable<int>(convertedAmountMinor.value);
    }
    if (account.present) {
      map['account'] = Variable<String>(
        $LedgerTransactionsTable.$converteraccount.toSql(account.value),
      );
    }
    if (occurredAt.present) {
      map['occurred_at'] = Variable<int>(occurredAt.value);
    }
    if (merchant.present) {
      map['merchant'] = Variable<String>(merchant.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (isReimbursable.present) {
      map['is_reimbursable'] = Variable<bool>(isReimbursable.value);
    }
    if (linkedExpenseId.present) {
      map['linked_expense_id'] = Variable<String>(linkedExpenseId.value);
    }
    if (linkedSubscriptionId.present) {
      map['linked_subscription_id'] = Variable<String>(
        linkedSubscriptionId.value,
      );
    }
    if (subscriptionCycleDateUtc.present) {
      map['subscription_cycle_date_utc'] = Variable<int>(
        subscriptionCycleDateUtc.value,
      );
    }
    if (importSource.present) {
      map['import_source'] = Variable<String>(
        $LedgerTransactionsTable.$converterimportSourcen.toSql(
          importSource.value,
        ),
      );
    }
    if (externalTxId.present) {
      map['external_tx_id'] = Variable<String>(externalTxId.value);
    }
    if (importBatchId.present) {
      map['import_batch_id'] = Variable<String>(importBatchId.value);
    }
    if (importFingerprint.present) {
      map['import_fingerprint'] = Variable<String>(importFingerprint.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LedgerTransactionsCompanion(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('category: $category, ')
          ..write('subCategory: $subCategory, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('currency: $currency, ')
          ..write('baseCurrency: $baseCurrency, ')
          ..write('exchangeRateMicros: $exchangeRateMicros, ')
          ..write('convertedAmountMinor: $convertedAmountMinor, ')
          ..write('account: $account, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('merchant: $merchant, ')
          ..write('notes: $notes, ')
          ..write('isReimbursable: $isReimbursable, ')
          ..write('linkedExpenseId: $linkedExpenseId, ')
          ..write('linkedSubscriptionId: $linkedSubscriptionId, ')
          ..write('subscriptionCycleDateUtc: $subscriptionCycleDateUtc, ')
          ..write('importSource: $importSource, ')
          ..write('externalTxId: $externalTxId, ')
          ..write('importBatchId: $importBatchId, ')
          ..write('importFingerprint: $importFingerprint, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MonthlyBudgetsTable extends MonthlyBudgets
    with TableInfo<$MonthlyBudgetsTable, MonthlyBudgetRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MonthlyBudgetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _yearMonthMeta = const VerificationMeta(
    'yearMonth',
  );
  @override
  late final GeneratedColumn<String> yearMonth = GeneratedColumn<String>(
    'year_month',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 7,
      maxTextLength: 7,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('__total__'),
  );
  static const VerificationMeta _currencyMeta = const VerificationMeta(
    'currency',
  );
  @override
  late final GeneratedColumn<String> currency = GeneratedColumn<String>(
    'currency',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 3,
      maxTextLength: 3,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _budgetMinorMeta = const VerificationMeta(
    'budgetMinor',
  );
  @override
  late final GeneratedColumn<int> budgetMinor = GeneratedColumn<int>(
    'budget_minor',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _excludeReimbursableMeta =
      const VerificationMeta('excludeReimbursable');
  @override
  late final GeneratedColumn<bool> excludeReimbursable = GeneratedColumn<bool>(
    'exclude_reimbursable',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("exclude_reimbursable" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    yearMonth,
    category,
    currency,
    budgetMinor,
    excludeReimbursable,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'monthly_budgets';
  @override
  VerificationContext validateIntegrity(
    Insertable<MonthlyBudgetRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('year_month')) {
      context.handle(
        _yearMonthMeta,
        yearMonth.isAcceptableOrUnknown(data['year_month']!, _yearMonthMeta),
      );
    } else if (isInserting) {
      context.missing(_yearMonthMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    }
    if (data.containsKey('currency')) {
      context.handle(
        _currencyMeta,
        currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta),
      );
    } else if (isInserting) {
      context.missing(_currencyMeta);
    }
    if (data.containsKey('budget_minor')) {
      context.handle(
        _budgetMinorMeta,
        budgetMinor.isAcceptableOrUnknown(
          data['budget_minor']!,
          _budgetMinorMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_budgetMinorMeta);
    }
    if (data.containsKey('exclude_reimbursable')) {
      context.handle(
        _excludeReimbursableMeta,
        excludeReimbursable.isAcceptableOrUnknown(
          data['exclude_reimbursable']!,
          _excludeReimbursableMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {yearMonth, category};
  @override
  MonthlyBudgetRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MonthlyBudgetRow(
      yearMonth: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}year_month'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      currency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency'],
      )!,
      budgetMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}budget_minor'],
      )!,
      excludeReimbursable: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}exclude_reimbursable'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $MonthlyBudgetsTable createAlias(String alias) {
    return $MonthlyBudgetsTable(attachedDatabase, alias);
  }
}

class MonthlyBudgetRow extends DataClass
    implements Insertable<MonthlyBudgetRow> {
  /// Strict `'YYYY-MM'` calendar month identifier, e.g. `'2026-12'`.
  final String yearMonth;

  /// `'__total__'` for overall monthly budget, or one of the 12 expense
  /// `LedgerCategory.dbValue` strings for category-level caps.
  final String category;

  /// ISO 4217 uppercase 3-letter code.
  final String currency;

  /// Strictly integer minor units (`>= 0`). NEVER double.
  final int budgetMinor;

  /// When true (default), company-reimbursable ledger expenses do not consume
  /// this personal budget or reduce Daily Safe-Spend allowance.
  final bool excludeReimbursable;
  final int createdAt;
  final int updatedAt;
  const MonthlyBudgetRow({
    required this.yearMonth,
    required this.category,
    required this.currency,
    required this.budgetMinor,
    required this.excludeReimbursable,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['year_month'] = Variable<String>(yearMonth);
    map['category'] = Variable<String>(category);
    map['currency'] = Variable<String>(currency);
    map['budget_minor'] = Variable<int>(budgetMinor);
    map['exclude_reimbursable'] = Variable<bool>(excludeReimbursable);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  MonthlyBudgetsCompanion toCompanion(bool nullToAbsent) {
    return MonthlyBudgetsCompanion(
      yearMonth: Value(yearMonth),
      category: Value(category),
      currency: Value(currency),
      budgetMinor: Value(budgetMinor),
      excludeReimbursable: Value(excludeReimbursable),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory MonthlyBudgetRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MonthlyBudgetRow(
      yearMonth: serializer.fromJson<String>(json['yearMonth']),
      category: serializer.fromJson<String>(json['category']),
      currency: serializer.fromJson<String>(json['currency']),
      budgetMinor: serializer.fromJson<int>(json['budgetMinor']),
      excludeReimbursable: serializer.fromJson<bool>(
        json['excludeReimbursable'],
      ),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'yearMonth': serializer.toJson<String>(yearMonth),
      'category': serializer.toJson<String>(category),
      'currency': serializer.toJson<String>(currency),
      'budgetMinor': serializer.toJson<int>(budgetMinor),
      'excludeReimbursable': serializer.toJson<bool>(excludeReimbursable),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  MonthlyBudgetRow copyWith({
    String? yearMonth,
    String? category,
    String? currency,
    int? budgetMinor,
    bool? excludeReimbursable,
    int? createdAt,
    int? updatedAt,
  }) => MonthlyBudgetRow(
    yearMonth: yearMonth ?? this.yearMonth,
    category: category ?? this.category,
    currency: currency ?? this.currency,
    budgetMinor: budgetMinor ?? this.budgetMinor,
    excludeReimbursable: excludeReimbursable ?? this.excludeReimbursable,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  MonthlyBudgetRow copyWithCompanion(MonthlyBudgetsCompanion data) {
    return MonthlyBudgetRow(
      yearMonth: data.yearMonth.present ? data.yearMonth.value : this.yearMonth,
      category: data.category.present ? data.category.value : this.category,
      currency: data.currency.present ? data.currency.value : this.currency,
      budgetMinor: data.budgetMinor.present
          ? data.budgetMinor.value
          : this.budgetMinor,
      excludeReimbursable: data.excludeReimbursable.present
          ? data.excludeReimbursable.value
          : this.excludeReimbursable,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MonthlyBudgetRow(')
          ..write('yearMonth: $yearMonth, ')
          ..write('category: $category, ')
          ..write('currency: $currency, ')
          ..write('budgetMinor: $budgetMinor, ')
          ..write('excludeReimbursable: $excludeReimbursable, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    yearMonth,
    category,
    currency,
    budgetMinor,
    excludeReimbursable,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MonthlyBudgetRow &&
          other.yearMonth == this.yearMonth &&
          other.category == this.category &&
          other.currency == this.currency &&
          other.budgetMinor == this.budgetMinor &&
          other.excludeReimbursable == this.excludeReimbursable &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class MonthlyBudgetsCompanion extends UpdateCompanion<MonthlyBudgetRow> {
  final Value<String> yearMonth;
  final Value<String> category;
  final Value<String> currency;
  final Value<int> budgetMinor;
  final Value<bool> excludeReimbursable;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const MonthlyBudgetsCompanion({
    this.yearMonth = const Value.absent(),
    this.category = const Value.absent(),
    this.currency = const Value.absent(),
    this.budgetMinor = const Value.absent(),
    this.excludeReimbursable = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MonthlyBudgetsCompanion.insert({
    required String yearMonth,
    this.category = const Value.absent(),
    required String currency,
    required int budgetMinor,
    this.excludeReimbursable = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : yearMonth = Value(yearMonth),
       currency = Value(currency),
       budgetMinor = Value(budgetMinor),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<MonthlyBudgetRow> custom({
    Expression<String>? yearMonth,
    Expression<String>? category,
    Expression<String>? currency,
    Expression<int>? budgetMinor,
    Expression<bool>? excludeReimbursable,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (yearMonth != null) 'year_month': yearMonth,
      if (category != null) 'category': category,
      if (currency != null) 'currency': currency,
      if (budgetMinor != null) 'budget_minor': budgetMinor,
      if (excludeReimbursable != null)
        'exclude_reimbursable': excludeReimbursable,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MonthlyBudgetsCompanion copyWith({
    Value<String>? yearMonth,
    Value<String>? category,
    Value<String>? currency,
    Value<int>? budgetMinor,
    Value<bool>? excludeReimbursable,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return MonthlyBudgetsCompanion(
      yearMonth: yearMonth ?? this.yearMonth,
      category: category ?? this.category,
      currency: currency ?? this.currency,
      budgetMinor: budgetMinor ?? this.budgetMinor,
      excludeReimbursable: excludeReimbursable ?? this.excludeReimbursable,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (yearMonth.present) {
      map['year_month'] = Variable<String>(yearMonth.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    if (budgetMinor.present) {
      map['budget_minor'] = Variable<int>(budgetMinor.value);
    }
    if (excludeReimbursable.present) {
      map['exclude_reimbursable'] = Variable<bool>(excludeReimbursable.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MonthlyBudgetsCompanion(')
          ..write('yearMonth: $yearMonth, ')
          ..write('category: $category, ')
          ..write('currency: $currency, ')
          ..write('budgetMinor: $budgetMinor, ')
          ..write('excludeReimbursable: $excludeReimbursable, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SavingsJarsTable extends SavingsJars
    with TableInfo<$SavingsJarsTable, SavingsJarRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SavingsJarsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 36,
      maxTextLength: 36,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 80,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _iconKeyMeta = const VerificationMeta(
    'iconKey',
  );
  @override
  late final GeneratedColumn<String> iconKey = GeneratedColumn<String>(
    'icon_key',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 40,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('piggy'),
  );
  static const VerificationMeta _colorKeyMeta = const VerificationMeta(
    'colorKey',
  );
  @override
  late final GeneratedColumn<String> colorKey = GeneratedColumn<String>(
    'color_key',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 40,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('emerald'),
  );
  static const VerificationMeta _targetAmountMinorMeta = const VerificationMeta(
    'targetAmountMinor',
  );
  @override
  late final GeneratedColumn<int> targetAmountMinor = GeneratedColumn<int>(
    'target_amount_minor',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _currencyMeta = const VerificationMeta(
    'currency',
  );
  @override
  late final GeneratedColumn<String> currency = GeneratedColumn<String>(
    'currency',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 3,
      maxTextLength: 3,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('CNY'),
  );
  static const VerificationMeta _archivedMeta = const VerificationMeta(
    'archived',
  );
  @override
  late final GeneratedColumn<bool> archived = GeneratedColumn<bool>(
    'archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("archived" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    iconKey,
    colorKey,
    targetAmountMinor,
    currency,
    archived,
    sortOrder,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'savings_jars';
  @override
  VerificationContext validateIntegrity(
    Insertable<SavingsJarRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('icon_key')) {
      context.handle(
        _iconKeyMeta,
        iconKey.isAcceptableOrUnknown(data['icon_key']!, _iconKeyMeta),
      );
    }
    if (data.containsKey('color_key')) {
      context.handle(
        _colorKeyMeta,
        colorKey.isAcceptableOrUnknown(data['color_key']!, _colorKeyMeta),
      );
    }
    if (data.containsKey('target_amount_minor')) {
      context.handle(
        _targetAmountMinorMeta,
        targetAmountMinor.isAcceptableOrUnknown(
          data['target_amount_minor']!,
          _targetAmountMinorMeta,
        ),
      );
    }
    if (data.containsKey('currency')) {
      context.handle(
        _currencyMeta,
        currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta),
      );
    }
    if (data.containsKey('archived')) {
      context.handle(
        _archivedMeta,
        archived.isAcceptableOrUnknown(data['archived']!, _archivedMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SavingsJarRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SavingsJarRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      iconKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon_key'],
      )!,
      colorKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}color_key'],
      )!,
      targetAmountMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_amount_minor'],
      ),
      currency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency'],
      )!,
      archived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}archived'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $SavingsJarsTable createAlias(String alias) {
    return $SavingsJarsTable(attachedDatabase, alias);
  }
}

class SavingsJarRow extends DataClass implements Insertable<SavingsJarRow> {
  /// Lowercase 36-char UUID v4.
  final String id;

  /// User-facing jar name (1..80 chars).
  final String name;

  /// Semantic icon key (default `'piggy'`).
  final String iconKey;

  /// Semantic color key (default `'emerald'`).
  final String colorKey;

  /// Optional savings goal in integer minor units (>= 0). NEVER double.
  final int? targetAmountMinor;

  /// ISO 4217 uppercase 3-letter currency code (default `'CNY'`).
  final String currency;

  /// Whether this jar is archived (default `false`).
  final bool archived;

  /// Ascending display sort order (default `0`).
  final int sortOrder;

  /// UTC epoch_ms creation timestamp.
  final int createdAt;

  /// UTC epoch_ms last update timestamp.
  final int updatedAt;
  const SavingsJarRow({
    required this.id,
    required this.name,
    required this.iconKey,
    required this.colorKey,
    this.targetAmountMinor,
    required this.currency,
    required this.archived,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['icon_key'] = Variable<String>(iconKey);
    map['color_key'] = Variable<String>(colorKey);
    if (!nullToAbsent || targetAmountMinor != null) {
      map['target_amount_minor'] = Variable<int>(targetAmountMinor);
    }
    map['currency'] = Variable<String>(currency);
    map['archived'] = Variable<bool>(archived);
    map['sort_order'] = Variable<int>(sortOrder);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  SavingsJarsCompanion toCompanion(bool nullToAbsent) {
    return SavingsJarsCompanion(
      id: Value(id),
      name: Value(name),
      iconKey: Value(iconKey),
      colorKey: Value(colorKey),
      targetAmountMinor: targetAmountMinor == null && nullToAbsent
          ? const Value.absent()
          : Value(targetAmountMinor),
      currency: Value(currency),
      archived: Value(archived),
      sortOrder: Value(sortOrder),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory SavingsJarRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SavingsJarRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      iconKey: serializer.fromJson<String>(json['iconKey']),
      colorKey: serializer.fromJson<String>(json['colorKey']),
      targetAmountMinor: serializer.fromJson<int?>(json['targetAmountMinor']),
      currency: serializer.fromJson<String>(json['currency']),
      archived: serializer.fromJson<bool>(json['archived']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'iconKey': serializer.toJson<String>(iconKey),
      'colorKey': serializer.toJson<String>(colorKey),
      'targetAmountMinor': serializer.toJson<int?>(targetAmountMinor),
      'currency': serializer.toJson<String>(currency),
      'archived': serializer.toJson<bool>(archived),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  SavingsJarRow copyWith({
    String? id,
    String? name,
    String? iconKey,
    String? colorKey,
    Value<int?> targetAmountMinor = const Value.absent(),
    String? currency,
    bool? archived,
    int? sortOrder,
    int? createdAt,
    int? updatedAt,
  }) => SavingsJarRow(
    id: id ?? this.id,
    name: name ?? this.name,
    iconKey: iconKey ?? this.iconKey,
    colorKey: colorKey ?? this.colorKey,
    targetAmountMinor: targetAmountMinor.present
        ? targetAmountMinor.value
        : this.targetAmountMinor,
    currency: currency ?? this.currency,
    archived: archived ?? this.archived,
    sortOrder: sortOrder ?? this.sortOrder,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  SavingsJarRow copyWithCompanion(SavingsJarsCompanion data) {
    return SavingsJarRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      iconKey: data.iconKey.present ? data.iconKey.value : this.iconKey,
      colorKey: data.colorKey.present ? data.colorKey.value : this.colorKey,
      targetAmountMinor: data.targetAmountMinor.present
          ? data.targetAmountMinor.value
          : this.targetAmountMinor,
      currency: data.currency.present ? data.currency.value : this.currency,
      archived: data.archived.present ? data.archived.value : this.archived,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SavingsJarRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('iconKey: $iconKey, ')
          ..write('colorKey: $colorKey, ')
          ..write('targetAmountMinor: $targetAmountMinor, ')
          ..write('currency: $currency, ')
          ..write('archived: $archived, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    iconKey,
    colorKey,
    targetAmountMinor,
    currency,
    archived,
    sortOrder,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SavingsJarRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.iconKey == this.iconKey &&
          other.colorKey == this.colorKey &&
          other.targetAmountMinor == this.targetAmountMinor &&
          other.currency == this.currency &&
          other.archived == this.archived &&
          other.sortOrder == this.sortOrder &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class SavingsJarsCompanion extends UpdateCompanion<SavingsJarRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> iconKey;
  final Value<String> colorKey;
  final Value<int?> targetAmountMinor;
  final Value<String> currency;
  final Value<bool> archived;
  final Value<int> sortOrder;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const SavingsJarsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.iconKey = const Value.absent(),
    this.colorKey = const Value.absent(),
    this.targetAmountMinor = const Value.absent(),
    this.currency = const Value.absent(),
    this.archived = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SavingsJarsCompanion.insert({
    required String id,
    required String name,
    this.iconKey = const Value.absent(),
    this.colorKey = const Value.absent(),
    this.targetAmountMinor = const Value.absent(),
    this.currency = const Value.absent(),
    this.archived = const Value.absent(),
    this.sortOrder = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<SavingsJarRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? iconKey,
    Expression<String>? colorKey,
    Expression<int>? targetAmountMinor,
    Expression<String>? currency,
    Expression<bool>? archived,
    Expression<int>? sortOrder,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (iconKey != null) 'icon_key': iconKey,
      if (colorKey != null) 'color_key': colorKey,
      if (targetAmountMinor != null) 'target_amount_minor': targetAmountMinor,
      if (currency != null) 'currency': currency,
      if (archived != null) 'archived': archived,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SavingsJarsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? iconKey,
    Value<String>? colorKey,
    Value<int?>? targetAmountMinor,
    Value<String>? currency,
    Value<bool>? archived,
    Value<int>? sortOrder,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return SavingsJarsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      iconKey: iconKey ?? this.iconKey,
      colorKey: colorKey ?? this.colorKey,
      targetAmountMinor: targetAmountMinor ?? this.targetAmountMinor,
      currency: currency ?? this.currency,
      archived: archived ?? this.archived,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (iconKey.present) {
      map['icon_key'] = Variable<String>(iconKey.value);
    }
    if (colorKey.present) {
      map['color_key'] = Variable<String>(colorKey.value);
    }
    if (targetAmountMinor.present) {
      map['target_amount_minor'] = Variable<int>(targetAmountMinor.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    if (archived.present) {
      map['archived'] = Variable<bool>(archived.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SavingsJarsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('iconKey: $iconKey, ')
          ..write('colorKey: $colorKey, ')
          ..write('targetAmountMinor: $targetAmountMinor, ')
          ..write('currency: $currency, ')
          ..write('archived: $archived, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SavingsJarEntriesTable extends SavingsJarEntries
    with TableInfo<$SavingsJarEntriesTable, SavingsJarEntryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SavingsJarEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 36,
      maxTextLength: 36,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _jarIdMeta = const VerificationMeta('jarId');
  @override
  late final GeneratedColumn<String> jarId = GeneratedColumn<String>(
    'jar_id',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 36,
      maxTextLength: 36,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES savings_jars (id) ON UPDATE CASCADE ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _amountMinorMeta = const VerificationMeta(
    'amountMinor',
  );
  @override
  late final GeneratedColumn<int> amountMinor = GeneratedColumn<int>(
    'amount_minor',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currencyMeta = const VerificationMeta(
    'currency',
  );
  @override
  late final GeneratedColumn<String> currency = GeneratedColumn<String>(
    'currency',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 3,
      maxTextLength: 3,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _occurredAtMeta = const VerificationMeta(
    'occurredAt',
  );
  @override
  late final GeneratedColumn<int> occurredAt = GeneratedColumn<int>(
    'occurred_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 0,
      maxTextLength: 200,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 0,
      maxTextLength: 500,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _linkedLedgerTxIdMeta = const VerificationMeta(
    'linkedLedgerTxId',
  );
  @override
  late final GeneratedColumn<String> linkedLedgerTxId = GeneratedColumn<String>(
    'linked_ledger_tx_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _importBatchIdMeta = const VerificationMeta(
    'importBatchId',
  );
  @override
  late final GeneratedColumn<String> importBatchId = GeneratedColumn<String>(
    'import_batch_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _externalTxIdMeta = const VerificationMeta(
    'externalTxId',
  );
  @override
  late final GeneratedColumn<String> externalTxId = GeneratedColumn<String>(
    'external_tx_id',
    aliasedName,
    true,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 128,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _importFingerprintMeta = const VerificationMeta(
    'importFingerprint',
  );
  @override
  late final GeneratedColumn<String> importFingerprint =
      GeneratedColumn<String>(
        'import_fingerprint',
        aliasedName,
        true,
        additionalChecks: GeneratedColumn.checkTextLength(
          minTextLength: 16,
          maxTextLength: 128,
        ),
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    jarId,
    kind,
    amountMinor,
    currency,
    occurredAt,
    title,
    notes,
    linkedLedgerTxId,
    importBatchId,
    externalTxId,
    importFingerprint,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'savings_jar_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<SavingsJarEntryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('jar_id')) {
      context.handle(
        _jarIdMeta,
        jarId.isAcceptableOrUnknown(data['jar_id']!, _jarIdMeta),
      );
    } else if (isInserting) {
      context.missing(_jarIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('amount_minor')) {
      context.handle(
        _amountMinorMeta,
        amountMinor.isAcceptableOrUnknown(
          data['amount_minor']!,
          _amountMinorMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_amountMinorMeta);
    }
    if (data.containsKey('currency')) {
      context.handle(
        _currencyMeta,
        currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta),
      );
    } else if (isInserting) {
      context.missing(_currencyMeta);
    }
    if (data.containsKey('occurred_at')) {
      context.handle(
        _occurredAtMeta,
        occurredAt.isAcceptableOrUnknown(data['occurred_at']!, _occurredAtMeta),
      );
    } else if (isInserting) {
      context.missing(_occurredAtMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('linked_ledger_tx_id')) {
      context.handle(
        _linkedLedgerTxIdMeta,
        linkedLedgerTxId.isAcceptableOrUnknown(
          data['linked_ledger_tx_id']!,
          _linkedLedgerTxIdMeta,
        ),
      );
    }
    if (data.containsKey('import_batch_id')) {
      context.handle(
        _importBatchIdMeta,
        importBatchId.isAcceptableOrUnknown(
          data['import_batch_id']!,
          _importBatchIdMeta,
        ),
      );
    }
    if (data.containsKey('external_tx_id')) {
      context.handle(
        _externalTxIdMeta,
        externalTxId.isAcceptableOrUnknown(
          data['external_tx_id']!,
          _externalTxIdMeta,
        ),
      );
    }
    if (data.containsKey('import_fingerprint')) {
      context.handle(
        _importFingerprintMeta,
        importFingerprint.isAcceptableOrUnknown(
          data['import_fingerprint']!,
          _importFingerprintMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SavingsJarEntryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SavingsJarEntryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      jarId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}jar_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      amountMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_minor'],
      )!,
      currency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency'],
      )!,
      occurredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}occurred_at'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      linkedLedgerTxId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}linked_ledger_tx_id'],
      ),
      importBatchId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}import_batch_id'],
      ),
      externalTxId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}external_tx_id'],
      ),
      importFingerprint: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}import_fingerprint'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $SavingsJarEntriesTable createAlias(String alias) {
    return $SavingsJarEntriesTable(attachedDatabase, alias);
  }
}

class SavingsJarEntryRow extends DataClass
    implements Insertable<SavingsJarEntryRow> {
  /// Lowercase 36-char UUID v4.
  final String id;

  /// Foreign key to `savings_jars.id` (`ON DELETE CASCADE`).
  final String jarId;

  /// `'deposit'` | `'withdraw'` | `'spend'`.
  final String kind;

  /// Strictly positive integer minor units in [currency]. NEVER double.
  final int amountMinor;

  /// ISO 4217 uppercase 3-letter currency code.
  final String currency;

  /// UTC midnight epoch_ms of the transaction calendar date.
  final int occurredAt;

  /// Short entry title / merchant label (default `''`).
  final String title;

  /// Optional notes (default `''`).
  final String notes;

  /// Optional linked `ledger_transactions.id` when `kind == 'spend'` also logs
  /// an expense in the main ledger.
  final String? linkedLedgerTxId;

  /// Optional `import_batches.id` enabling 1-tap full batch undo.
  final String? importBatchId;

  /// Optional trimmed external transaction ID for exact import deduplication.
  final String? externalTxId;

  /// Optional deterministic SHA-256 fingerprint for ID-less statement dedup.
  final String? importFingerprint;

  /// UTC epoch_ms creation timestamp.
  final int createdAt;
  const SavingsJarEntryRow({
    required this.id,
    required this.jarId,
    required this.kind,
    required this.amountMinor,
    required this.currency,
    required this.occurredAt,
    required this.title,
    required this.notes,
    this.linkedLedgerTxId,
    this.importBatchId,
    this.externalTxId,
    this.importFingerprint,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['jar_id'] = Variable<String>(jarId);
    map['kind'] = Variable<String>(kind);
    map['amount_minor'] = Variable<int>(amountMinor);
    map['currency'] = Variable<String>(currency);
    map['occurred_at'] = Variable<int>(occurredAt);
    map['title'] = Variable<String>(title);
    map['notes'] = Variable<String>(notes);
    if (!nullToAbsent || linkedLedgerTxId != null) {
      map['linked_ledger_tx_id'] = Variable<String>(linkedLedgerTxId);
    }
    if (!nullToAbsent || importBatchId != null) {
      map['import_batch_id'] = Variable<String>(importBatchId);
    }
    if (!nullToAbsent || externalTxId != null) {
      map['external_tx_id'] = Variable<String>(externalTxId);
    }
    if (!nullToAbsent || importFingerprint != null) {
      map['import_fingerprint'] = Variable<String>(importFingerprint);
    }
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  SavingsJarEntriesCompanion toCompanion(bool nullToAbsent) {
    return SavingsJarEntriesCompanion(
      id: Value(id),
      jarId: Value(jarId),
      kind: Value(kind),
      amountMinor: Value(amountMinor),
      currency: Value(currency),
      occurredAt: Value(occurredAt),
      title: Value(title),
      notes: Value(notes),
      linkedLedgerTxId: linkedLedgerTxId == null && nullToAbsent
          ? const Value.absent()
          : Value(linkedLedgerTxId),
      importBatchId: importBatchId == null && nullToAbsent
          ? const Value.absent()
          : Value(importBatchId),
      externalTxId: externalTxId == null && nullToAbsent
          ? const Value.absent()
          : Value(externalTxId),
      importFingerprint: importFingerprint == null && nullToAbsent
          ? const Value.absent()
          : Value(importFingerprint),
      createdAt: Value(createdAt),
    );
  }

  factory SavingsJarEntryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SavingsJarEntryRow(
      id: serializer.fromJson<String>(json['id']),
      jarId: serializer.fromJson<String>(json['jarId']),
      kind: serializer.fromJson<String>(json['kind']),
      amountMinor: serializer.fromJson<int>(json['amountMinor']),
      currency: serializer.fromJson<String>(json['currency']),
      occurredAt: serializer.fromJson<int>(json['occurredAt']),
      title: serializer.fromJson<String>(json['title']),
      notes: serializer.fromJson<String>(json['notes']),
      linkedLedgerTxId: serializer.fromJson<String?>(json['linkedLedgerTxId']),
      importBatchId: serializer.fromJson<String?>(json['importBatchId']),
      externalTxId: serializer.fromJson<String?>(json['externalTxId']),
      importFingerprint: serializer.fromJson<String?>(
        json['importFingerprint'],
      ),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'jarId': serializer.toJson<String>(jarId),
      'kind': serializer.toJson<String>(kind),
      'amountMinor': serializer.toJson<int>(amountMinor),
      'currency': serializer.toJson<String>(currency),
      'occurredAt': serializer.toJson<int>(occurredAt),
      'title': serializer.toJson<String>(title),
      'notes': serializer.toJson<String>(notes),
      'linkedLedgerTxId': serializer.toJson<String?>(linkedLedgerTxId),
      'importBatchId': serializer.toJson<String?>(importBatchId),
      'externalTxId': serializer.toJson<String?>(externalTxId),
      'importFingerprint': serializer.toJson<String?>(importFingerprint),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  SavingsJarEntryRow copyWith({
    String? id,
    String? jarId,
    String? kind,
    int? amountMinor,
    String? currency,
    int? occurredAt,
    String? title,
    String? notes,
    Value<String?> linkedLedgerTxId = const Value.absent(),
    Value<String?> importBatchId = const Value.absent(),
    Value<String?> externalTxId = const Value.absent(),
    Value<String?> importFingerprint = const Value.absent(),
    int? createdAt,
  }) => SavingsJarEntryRow(
    id: id ?? this.id,
    jarId: jarId ?? this.jarId,
    kind: kind ?? this.kind,
    amountMinor: amountMinor ?? this.amountMinor,
    currency: currency ?? this.currency,
    occurredAt: occurredAt ?? this.occurredAt,
    title: title ?? this.title,
    notes: notes ?? this.notes,
    linkedLedgerTxId: linkedLedgerTxId.present
        ? linkedLedgerTxId.value
        : this.linkedLedgerTxId,
    importBatchId: importBatchId.present
        ? importBatchId.value
        : this.importBatchId,
    externalTxId: externalTxId.present ? externalTxId.value : this.externalTxId,
    importFingerprint: importFingerprint.present
        ? importFingerprint.value
        : this.importFingerprint,
    createdAt: createdAt ?? this.createdAt,
  );
  SavingsJarEntryRow copyWithCompanion(SavingsJarEntriesCompanion data) {
    return SavingsJarEntryRow(
      id: data.id.present ? data.id.value : this.id,
      jarId: data.jarId.present ? data.jarId.value : this.jarId,
      kind: data.kind.present ? data.kind.value : this.kind,
      amountMinor: data.amountMinor.present
          ? data.amountMinor.value
          : this.amountMinor,
      currency: data.currency.present ? data.currency.value : this.currency,
      occurredAt: data.occurredAt.present
          ? data.occurredAt.value
          : this.occurredAt,
      title: data.title.present ? data.title.value : this.title,
      notes: data.notes.present ? data.notes.value : this.notes,
      linkedLedgerTxId: data.linkedLedgerTxId.present
          ? data.linkedLedgerTxId.value
          : this.linkedLedgerTxId,
      importBatchId: data.importBatchId.present
          ? data.importBatchId.value
          : this.importBatchId,
      externalTxId: data.externalTxId.present
          ? data.externalTxId.value
          : this.externalTxId,
      importFingerprint: data.importFingerprint.present
          ? data.importFingerprint.value
          : this.importFingerprint,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SavingsJarEntryRow(')
          ..write('id: $id, ')
          ..write('jarId: $jarId, ')
          ..write('kind: $kind, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('currency: $currency, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('title: $title, ')
          ..write('notes: $notes, ')
          ..write('linkedLedgerTxId: $linkedLedgerTxId, ')
          ..write('importBatchId: $importBatchId, ')
          ..write('externalTxId: $externalTxId, ')
          ..write('importFingerprint: $importFingerprint, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    jarId,
    kind,
    amountMinor,
    currency,
    occurredAt,
    title,
    notes,
    linkedLedgerTxId,
    importBatchId,
    externalTxId,
    importFingerprint,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SavingsJarEntryRow &&
          other.id == this.id &&
          other.jarId == this.jarId &&
          other.kind == this.kind &&
          other.amountMinor == this.amountMinor &&
          other.currency == this.currency &&
          other.occurredAt == this.occurredAt &&
          other.title == this.title &&
          other.notes == this.notes &&
          other.linkedLedgerTxId == this.linkedLedgerTxId &&
          other.importBatchId == this.importBatchId &&
          other.externalTxId == this.externalTxId &&
          other.importFingerprint == this.importFingerprint &&
          other.createdAt == this.createdAt);
}

class SavingsJarEntriesCompanion extends UpdateCompanion<SavingsJarEntryRow> {
  final Value<String> id;
  final Value<String> jarId;
  final Value<String> kind;
  final Value<int> amountMinor;
  final Value<String> currency;
  final Value<int> occurredAt;
  final Value<String> title;
  final Value<String> notes;
  final Value<String?> linkedLedgerTxId;
  final Value<String?> importBatchId;
  final Value<String?> externalTxId;
  final Value<String?> importFingerprint;
  final Value<int> createdAt;
  final Value<int> rowid;
  const SavingsJarEntriesCompanion({
    this.id = const Value.absent(),
    this.jarId = const Value.absent(),
    this.kind = const Value.absent(),
    this.amountMinor = const Value.absent(),
    this.currency = const Value.absent(),
    this.occurredAt = const Value.absent(),
    this.title = const Value.absent(),
    this.notes = const Value.absent(),
    this.linkedLedgerTxId = const Value.absent(),
    this.importBatchId = const Value.absent(),
    this.externalTxId = const Value.absent(),
    this.importFingerprint = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SavingsJarEntriesCompanion.insert({
    required String id,
    required String jarId,
    required String kind,
    required int amountMinor,
    required String currency,
    required int occurredAt,
    this.title = const Value.absent(),
    this.notes = const Value.absent(),
    this.linkedLedgerTxId = const Value.absent(),
    this.importBatchId = const Value.absent(),
    this.externalTxId = const Value.absent(),
    this.importFingerprint = const Value.absent(),
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       jarId = Value(jarId),
       kind = Value(kind),
       amountMinor = Value(amountMinor),
       currency = Value(currency),
       occurredAt = Value(occurredAt),
       createdAt = Value(createdAt);
  static Insertable<SavingsJarEntryRow> custom({
    Expression<String>? id,
    Expression<String>? jarId,
    Expression<String>? kind,
    Expression<int>? amountMinor,
    Expression<String>? currency,
    Expression<int>? occurredAt,
    Expression<String>? title,
    Expression<String>? notes,
    Expression<String>? linkedLedgerTxId,
    Expression<String>? importBatchId,
    Expression<String>? externalTxId,
    Expression<String>? importFingerprint,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (jarId != null) 'jar_id': jarId,
      if (kind != null) 'kind': kind,
      if (amountMinor != null) 'amount_minor': amountMinor,
      if (currency != null) 'currency': currency,
      if (occurredAt != null) 'occurred_at': occurredAt,
      if (title != null) 'title': title,
      if (notes != null) 'notes': notes,
      if (linkedLedgerTxId != null) 'linked_ledger_tx_id': linkedLedgerTxId,
      if (importBatchId != null) 'import_batch_id': importBatchId,
      if (externalTxId != null) 'external_tx_id': externalTxId,
      if (importFingerprint != null) 'import_fingerprint': importFingerprint,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SavingsJarEntriesCompanion copyWith({
    Value<String>? id,
    Value<String>? jarId,
    Value<String>? kind,
    Value<int>? amountMinor,
    Value<String>? currency,
    Value<int>? occurredAt,
    Value<String>? title,
    Value<String>? notes,
    Value<String?>? linkedLedgerTxId,
    Value<String?>? importBatchId,
    Value<String?>? externalTxId,
    Value<String?>? importFingerprint,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return SavingsJarEntriesCompanion(
      id: id ?? this.id,
      jarId: jarId ?? this.jarId,
      kind: kind ?? this.kind,
      amountMinor: amountMinor ?? this.amountMinor,
      currency: currency ?? this.currency,
      occurredAt: occurredAt ?? this.occurredAt,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      linkedLedgerTxId: linkedLedgerTxId ?? this.linkedLedgerTxId,
      importBatchId: importBatchId ?? this.importBatchId,
      externalTxId: externalTxId ?? this.externalTxId,
      importFingerprint: importFingerprint ?? this.importFingerprint,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (jarId.present) {
      map['jar_id'] = Variable<String>(jarId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (amountMinor.present) {
      map['amount_minor'] = Variable<int>(amountMinor.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    if (occurredAt.present) {
      map['occurred_at'] = Variable<int>(occurredAt.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (linkedLedgerTxId.present) {
      map['linked_ledger_tx_id'] = Variable<String>(linkedLedgerTxId.value);
    }
    if (importBatchId.present) {
      map['import_batch_id'] = Variable<String>(importBatchId.value);
    }
    if (externalTxId.present) {
      map['external_tx_id'] = Variable<String>(externalTxId.value);
    }
    if (importFingerprint.present) {
      map['import_fingerprint'] = Variable<String>(importFingerprint.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SavingsJarEntriesCompanion(')
          ..write('id: $id, ')
          ..write('jarId: $jarId, ')
          ..write('kind: $kind, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('currency: $currency, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('title: $title, ')
          ..write('notes: $notes, ')
          ..write('linkedLedgerTxId: $linkedLedgerTxId, ')
          ..write('importBatchId: $importBatchId, ')
          ..write('externalTxId: $externalTxId, ')
          ..write('importFingerprint: $importFingerprint, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CustomSubCategoriesTable extends CustomSubCategories
    with TableInfo<$CustomSubCategoriesTable, CustomSubCategoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CustomSubCategoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 36,
      maxTextLength: 36,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<LedgerCategory, String> category =
      GeneratedColumn<String>(
        'category',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<LedgerCategory>(
        $CustomSubCategoriesTable.$convertercategory,
      );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 40,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    category,
    name,
    sortOrder,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'custom_sub_categories';
  @override
  VerificationContext validateIntegrity(
    Insertable<CustomSubCategoryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CustomSubCategoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CustomSubCategoryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      category: $CustomSubCategoriesTable.$convertercategory.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}category'],
        )!,
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $CustomSubCategoriesTable createAlias(String alias) {
    return $CustomSubCategoriesTable(attachedDatabase, alias);
  }

  static TypeConverter<LedgerCategory, String> $convertercategory =
      const LedgerCategoryConverter();
}

class CustomSubCategoryRow extends DataClass
    implements Insertable<CustomSubCategoryRow> {
  /// Lowercase 36-char UUID v4.
  final String id;

  /// Parent [LedgerCategory] persisted as stable `snake_case` dbValue.
  final LedgerCategory category;

  /// Trimmed custom sub-category display label (1..40 chars).
  final String name;

  /// Ascending display sort order (default `0`).
  final int sortOrder;

  /// UTC epoch_ms creation timestamp.
  final int createdAt;
  const CustomSubCategoryRow({
    required this.id,
    required this.category,
    required this.name,
    required this.sortOrder,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    {
      map['category'] = Variable<String>(
        $CustomSubCategoriesTable.$convertercategory.toSql(category),
      );
    }
    map['name'] = Variable<String>(name);
    map['sort_order'] = Variable<int>(sortOrder);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  CustomSubCategoriesCompanion toCompanion(bool nullToAbsent) {
    return CustomSubCategoriesCompanion(
      id: Value(id),
      category: Value(category),
      name: Value(name),
      sortOrder: Value(sortOrder),
      createdAt: Value(createdAt),
    );
  }

  factory CustomSubCategoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CustomSubCategoryRow(
      id: serializer.fromJson<String>(json['id']),
      category: serializer.fromJson<LedgerCategory>(json['category']),
      name: serializer.fromJson<String>(json['name']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'category': serializer.toJson<LedgerCategory>(category),
      'name': serializer.toJson<String>(name),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  CustomSubCategoryRow copyWith({
    String? id,
    LedgerCategory? category,
    String? name,
    int? sortOrder,
    int? createdAt,
  }) => CustomSubCategoryRow(
    id: id ?? this.id,
    category: category ?? this.category,
    name: name ?? this.name,
    sortOrder: sortOrder ?? this.sortOrder,
    createdAt: createdAt ?? this.createdAt,
  );
  CustomSubCategoryRow copyWithCompanion(CustomSubCategoriesCompanion data) {
    return CustomSubCategoryRow(
      id: data.id.present ? data.id.value : this.id,
      category: data.category.present ? data.category.value : this.category,
      name: data.name.present ? data.name.value : this.name,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CustomSubCategoryRow(')
          ..write('id: $id, ')
          ..write('category: $category, ')
          ..write('name: $name, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, category, name, sortOrder, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CustomSubCategoryRow &&
          other.id == this.id &&
          other.category == this.category &&
          other.name == this.name &&
          other.sortOrder == this.sortOrder &&
          other.createdAt == this.createdAt);
}

class CustomSubCategoriesCompanion
    extends UpdateCompanion<CustomSubCategoryRow> {
  final Value<String> id;
  final Value<LedgerCategory> category;
  final Value<String> name;
  final Value<int> sortOrder;
  final Value<int> createdAt;
  final Value<int> rowid;
  const CustomSubCategoriesCompanion({
    this.id = const Value.absent(),
    this.category = const Value.absent(),
    this.name = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CustomSubCategoriesCompanion.insert({
    required String id,
    required LedgerCategory category,
    required String name,
    this.sortOrder = const Value.absent(),
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       category = Value(category),
       name = Value(name),
       createdAt = Value(createdAt);
  static Insertable<CustomSubCategoryRow> custom({
    Expression<String>? id,
    Expression<String>? category,
    Expression<String>? name,
    Expression<int>? sortOrder,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (category != null) 'category': category,
      if (name != null) 'name': name,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CustomSubCategoriesCompanion copyWith({
    Value<String>? id,
    Value<LedgerCategory>? category,
    Value<String>? name,
    Value<int>? sortOrder,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return CustomSubCategoriesCompanion(
      id: id ?? this.id,
      category: category ?? this.category,
      name: name ?? this.name,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(
        $CustomSubCategoriesTable.$convertercategory.toSql(category.value),
      );
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CustomSubCategoriesCompanion(')
          ..write('id: $id, ')
          ..write('category: $category, ')
          ..write('name: $name, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SettlementRecordsTable extends SettlementRecords
    with TableInfo<$SettlementRecordsTable, SettlementRecordRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SettlementRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 36,
      maxTextLength: 36,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<SettlementKind, String> kind =
      GeneratedColumn<String>(
        'kind',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<SettlementKind>($SettlementRecordsTable.$converterkind);
  @override
  late final GeneratedColumnWithTypeConverter<SettlementStatus, String> status =
      GeneratedColumn<String>(
        'status',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('open'),
      ).withConverter<SettlementStatus>(
        $SettlementRecordsTable.$converterstatus,
      );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 120,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _counterpartyMeta = const VerificationMeta(
    'counterparty',
  );
  @override
  late final GeneratedColumn<String> counterparty = GeneratedColumn<String>(
    'counterparty',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 0,
      maxTextLength: 80,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _amountMinorMeta = const VerificationMeta(
    'amountMinor',
  );
  @override
  late final GeneratedColumn<int> amountMinor = GeneratedColumn<int>(
    'amount_minor',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _settledAmountMinorMeta =
      const VerificationMeta('settledAmountMinor');
  @override
  late final GeneratedColumn<int> settledAmountMinor = GeneratedColumn<int>(
    'settled_amount_minor',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _currencyMeta = const VerificationMeta(
    'currency',
  );
  @override
  late final GeneratedColumn<String> currency = GeneratedColumn<String>(
    'currency',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 3,
      maxTextLength: 3,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _occurredAtMeta = const VerificationMeta(
    'occurredAt',
  );
  @override
  late final GeneratedColumn<int> occurredAt = GeneratedColumn<int>(
    'occurred_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dueAtMeta = const VerificationMeta('dueAt');
  @override
  late final GeneratedColumn<int> dueAt = GeneratedColumn<int>(
    'due_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _settledAtMeta = const VerificationMeta(
    'settledAt',
  );
  @override
  late final GeneratedColumn<int> settledAt = GeneratedColumn<int>(
    'settled_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 0,
      maxTextLength: 500,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _linkedProjectIdMeta = const VerificationMeta(
    'linkedProjectId',
  );
  @override
  late final GeneratedColumn<String> linkedProjectId = GeneratedColumn<String>(
    'linked_project_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES reimbursement_projects (id) ON UPDATE CASCADE ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    kind,
    status,
    title,
    counterparty,
    amountMinor,
    settledAmountMinor,
    currency,
    occurredAt,
    dueAt,
    settledAt,
    notes,
    linkedProjectId,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'settlement_records';
  @override
  VerificationContext validateIntegrity(
    Insertable<SettlementRecordRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('counterparty')) {
      context.handle(
        _counterpartyMeta,
        counterparty.isAcceptableOrUnknown(
          data['counterparty']!,
          _counterpartyMeta,
        ),
      );
    }
    if (data.containsKey('amount_minor')) {
      context.handle(
        _amountMinorMeta,
        amountMinor.isAcceptableOrUnknown(
          data['amount_minor']!,
          _amountMinorMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_amountMinorMeta);
    }
    if (data.containsKey('settled_amount_minor')) {
      context.handle(
        _settledAmountMinorMeta,
        settledAmountMinor.isAcceptableOrUnknown(
          data['settled_amount_minor']!,
          _settledAmountMinorMeta,
        ),
      );
    }
    if (data.containsKey('currency')) {
      context.handle(
        _currencyMeta,
        currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta),
      );
    } else if (isInserting) {
      context.missing(_currencyMeta);
    }
    if (data.containsKey('occurred_at')) {
      context.handle(
        _occurredAtMeta,
        occurredAt.isAcceptableOrUnknown(data['occurred_at']!, _occurredAtMeta),
      );
    } else if (isInserting) {
      context.missing(_occurredAtMeta);
    }
    if (data.containsKey('due_at')) {
      context.handle(
        _dueAtMeta,
        dueAt.isAcceptableOrUnknown(data['due_at']!, _dueAtMeta),
      );
    }
    if (data.containsKey('settled_at')) {
      context.handle(
        _settledAtMeta,
        settledAt.isAcceptableOrUnknown(data['settled_at']!, _settledAtMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('linked_project_id')) {
      context.handle(
        _linkedProjectIdMeta,
        linkedProjectId.isAcceptableOrUnknown(
          data['linked_project_id']!,
          _linkedProjectIdMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SettlementRecordRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SettlementRecordRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      kind: $SettlementRecordsTable.$converterkind.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}kind'],
        )!,
      ),
      status: $SettlementRecordsTable.$converterstatus.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}status'],
        )!,
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      counterparty: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}counterparty'],
      )!,
      amountMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_minor'],
      )!,
      settledAmountMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}settled_amount_minor'],
      )!,
      currency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency'],
      )!,
      occurredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}occurred_at'],
      )!,
      dueAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}due_at'],
      ),
      settledAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}settled_at'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      linkedProjectId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}linked_project_id'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $SettlementRecordsTable createAlias(String alias) {
    return $SettlementRecordsTable(attachedDatabase, alias);
  }

  static TypeConverter<SettlementKind, String> $converterkind =
      const SettlementKindConverter();
  static TypeConverter<SettlementStatus, String> $converterstatus =
      const SettlementStatusConverter();
}

class SettlementRecordRow extends DataClass
    implements Insertable<SettlementRecordRow> {
  /// Lowercase 36-char UUID v4.
  final String id;

  /// `'reimburse'` | `'lend'` | `'borrow'`.
  final SettlementKind kind;

  /// `'open'` | `'settled'`.
  final SettlementStatus status;

  /// Short purpose/title (1..120 chars).
  final String title;

  /// Optional person or organization name (0..80 chars).
  final String counterparty;

  /// Strictly positive integer minor units in [currency]. NEVER double.
  final int amountMinor;

  /// Cumulative integer minor units already settled/repaid (`0..amountMinor`).
  /// NEVER double.
  final int settledAmountMinor;

  /// ISO 4217 uppercase 3-letter currency code.
  final String currency;

  /// UTC midnight epoch_ms of the calendar date this record occurred.
  final int occurredAt;

  /// Optional UTC midnight epoch_ms due date.
  final int? dueAt;

  /// Optional UTC instant epoch_ms when marked settled.
  final int? settledAt;

  /// Optional free-form notes (0..500 chars).
  final String notes;

  /// Optional FK to `reimbursement_projects.id` (`ON DELETE SET NULL`).
  final String? linkedProjectId;

  /// UTC epoch_ms creation timestamp.
  final int createdAt;

  /// UTC epoch_ms last update timestamp.
  final int updatedAt;
  const SettlementRecordRow({
    required this.id,
    required this.kind,
    required this.status,
    required this.title,
    required this.counterparty,
    required this.amountMinor,
    required this.settledAmountMinor,
    required this.currency,
    required this.occurredAt,
    this.dueAt,
    this.settledAt,
    required this.notes,
    this.linkedProjectId,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    {
      map['kind'] = Variable<String>(
        $SettlementRecordsTable.$converterkind.toSql(kind),
      );
    }
    {
      map['status'] = Variable<String>(
        $SettlementRecordsTable.$converterstatus.toSql(status),
      );
    }
    map['title'] = Variable<String>(title);
    map['counterparty'] = Variable<String>(counterparty);
    map['amount_minor'] = Variable<int>(amountMinor);
    map['settled_amount_minor'] = Variable<int>(settledAmountMinor);
    map['currency'] = Variable<String>(currency);
    map['occurred_at'] = Variable<int>(occurredAt);
    if (!nullToAbsent || dueAt != null) {
      map['due_at'] = Variable<int>(dueAt);
    }
    if (!nullToAbsent || settledAt != null) {
      map['settled_at'] = Variable<int>(settledAt);
    }
    map['notes'] = Variable<String>(notes);
    if (!nullToAbsent || linkedProjectId != null) {
      map['linked_project_id'] = Variable<String>(linkedProjectId);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  SettlementRecordsCompanion toCompanion(bool nullToAbsent) {
    return SettlementRecordsCompanion(
      id: Value(id),
      kind: Value(kind),
      status: Value(status),
      title: Value(title),
      counterparty: Value(counterparty),
      amountMinor: Value(amountMinor),
      settledAmountMinor: Value(settledAmountMinor),
      currency: Value(currency),
      occurredAt: Value(occurredAt),
      dueAt: dueAt == null && nullToAbsent
          ? const Value.absent()
          : Value(dueAt),
      settledAt: settledAt == null && nullToAbsent
          ? const Value.absent()
          : Value(settledAt),
      notes: Value(notes),
      linkedProjectId: linkedProjectId == null && nullToAbsent
          ? const Value.absent()
          : Value(linkedProjectId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory SettlementRecordRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SettlementRecordRow(
      id: serializer.fromJson<String>(json['id']),
      kind: serializer.fromJson<SettlementKind>(json['kind']),
      status: serializer.fromJson<SettlementStatus>(json['status']),
      title: serializer.fromJson<String>(json['title']),
      counterparty: serializer.fromJson<String>(json['counterparty']),
      amountMinor: serializer.fromJson<int>(json['amountMinor']),
      settledAmountMinor: serializer.fromJson<int>(json['settledAmountMinor']),
      currency: serializer.fromJson<String>(json['currency']),
      occurredAt: serializer.fromJson<int>(json['occurredAt']),
      dueAt: serializer.fromJson<int?>(json['dueAt']),
      settledAt: serializer.fromJson<int?>(json['settledAt']),
      notes: serializer.fromJson<String>(json['notes']),
      linkedProjectId: serializer.fromJson<String?>(json['linkedProjectId']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'kind': serializer.toJson<SettlementKind>(kind),
      'status': serializer.toJson<SettlementStatus>(status),
      'title': serializer.toJson<String>(title),
      'counterparty': serializer.toJson<String>(counterparty),
      'amountMinor': serializer.toJson<int>(amountMinor),
      'settledAmountMinor': serializer.toJson<int>(settledAmountMinor),
      'currency': serializer.toJson<String>(currency),
      'occurredAt': serializer.toJson<int>(occurredAt),
      'dueAt': serializer.toJson<int?>(dueAt),
      'settledAt': serializer.toJson<int?>(settledAt),
      'notes': serializer.toJson<String>(notes),
      'linkedProjectId': serializer.toJson<String?>(linkedProjectId),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  SettlementRecordRow copyWith({
    String? id,
    SettlementKind? kind,
    SettlementStatus? status,
    String? title,
    String? counterparty,
    int? amountMinor,
    int? settledAmountMinor,
    String? currency,
    int? occurredAt,
    Value<int?> dueAt = const Value.absent(),
    Value<int?> settledAt = const Value.absent(),
    String? notes,
    Value<String?> linkedProjectId = const Value.absent(),
    int? createdAt,
    int? updatedAt,
  }) => SettlementRecordRow(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    status: status ?? this.status,
    title: title ?? this.title,
    counterparty: counterparty ?? this.counterparty,
    amountMinor: amountMinor ?? this.amountMinor,
    settledAmountMinor: settledAmountMinor ?? this.settledAmountMinor,
    currency: currency ?? this.currency,
    occurredAt: occurredAt ?? this.occurredAt,
    dueAt: dueAt.present ? dueAt.value : this.dueAt,
    settledAt: settledAt.present ? settledAt.value : this.settledAt,
    notes: notes ?? this.notes,
    linkedProjectId: linkedProjectId.present
        ? linkedProjectId.value
        : this.linkedProjectId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  SettlementRecordRow copyWithCompanion(SettlementRecordsCompanion data) {
    return SettlementRecordRow(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      status: data.status.present ? data.status.value : this.status,
      title: data.title.present ? data.title.value : this.title,
      counterparty: data.counterparty.present
          ? data.counterparty.value
          : this.counterparty,
      amountMinor: data.amountMinor.present
          ? data.amountMinor.value
          : this.amountMinor,
      settledAmountMinor: data.settledAmountMinor.present
          ? data.settledAmountMinor.value
          : this.settledAmountMinor,
      currency: data.currency.present ? data.currency.value : this.currency,
      occurredAt: data.occurredAt.present
          ? data.occurredAt.value
          : this.occurredAt,
      dueAt: data.dueAt.present ? data.dueAt.value : this.dueAt,
      settledAt: data.settledAt.present ? data.settledAt.value : this.settledAt,
      notes: data.notes.present ? data.notes.value : this.notes,
      linkedProjectId: data.linkedProjectId.present
          ? data.linkedProjectId.value
          : this.linkedProjectId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SettlementRecordRow(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('status: $status, ')
          ..write('title: $title, ')
          ..write('counterparty: $counterparty, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('settledAmountMinor: $settledAmountMinor, ')
          ..write('currency: $currency, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('dueAt: $dueAt, ')
          ..write('settledAt: $settledAt, ')
          ..write('notes: $notes, ')
          ..write('linkedProjectId: $linkedProjectId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    status,
    title,
    counterparty,
    amountMinor,
    settledAmountMinor,
    currency,
    occurredAt,
    dueAt,
    settledAt,
    notes,
    linkedProjectId,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SettlementRecordRow &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.status == this.status &&
          other.title == this.title &&
          other.counterparty == this.counterparty &&
          other.amountMinor == this.amountMinor &&
          other.settledAmountMinor == this.settledAmountMinor &&
          other.currency == this.currency &&
          other.occurredAt == this.occurredAt &&
          other.dueAt == this.dueAt &&
          other.settledAt == this.settledAt &&
          other.notes == this.notes &&
          other.linkedProjectId == this.linkedProjectId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class SettlementRecordsCompanion extends UpdateCompanion<SettlementRecordRow> {
  final Value<String> id;
  final Value<SettlementKind> kind;
  final Value<SettlementStatus> status;
  final Value<String> title;
  final Value<String> counterparty;
  final Value<int> amountMinor;
  final Value<int> settledAmountMinor;
  final Value<String> currency;
  final Value<int> occurredAt;
  final Value<int?> dueAt;
  final Value<int?> settledAt;
  final Value<String> notes;
  final Value<String?> linkedProjectId;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const SettlementRecordsCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.status = const Value.absent(),
    this.title = const Value.absent(),
    this.counterparty = const Value.absent(),
    this.amountMinor = const Value.absent(),
    this.settledAmountMinor = const Value.absent(),
    this.currency = const Value.absent(),
    this.occurredAt = const Value.absent(),
    this.dueAt = const Value.absent(),
    this.settledAt = const Value.absent(),
    this.notes = const Value.absent(),
    this.linkedProjectId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SettlementRecordsCompanion.insert({
    required String id,
    required SettlementKind kind,
    this.status = const Value.absent(),
    required String title,
    this.counterparty = const Value.absent(),
    required int amountMinor,
    this.settledAmountMinor = const Value.absent(),
    required String currency,
    required int occurredAt,
    this.dueAt = const Value.absent(),
    this.settledAt = const Value.absent(),
    this.notes = const Value.absent(),
    this.linkedProjectId = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       kind = Value(kind),
       title = Value(title),
       amountMinor = Value(amountMinor),
       currency = Value(currency),
       occurredAt = Value(occurredAt),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<SettlementRecordRow> custom({
    Expression<String>? id,
    Expression<String>? kind,
    Expression<String>? status,
    Expression<String>? title,
    Expression<String>? counterparty,
    Expression<int>? amountMinor,
    Expression<int>? settledAmountMinor,
    Expression<String>? currency,
    Expression<int>? occurredAt,
    Expression<int>? dueAt,
    Expression<int>? settledAt,
    Expression<String>? notes,
    Expression<String>? linkedProjectId,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (status != null) 'status': status,
      if (title != null) 'title': title,
      if (counterparty != null) 'counterparty': counterparty,
      if (amountMinor != null) 'amount_minor': amountMinor,
      if (settledAmountMinor != null)
        'settled_amount_minor': settledAmountMinor,
      if (currency != null) 'currency': currency,
      if (occurredAt != null) 'occurred_at': occurredAt,
      if (dueAt != null) 'due_at': dueAt,
      if (settledAt != null) 'settled_at': settledAt,
      if (notes != null) 'notes': notes,
      if (linkedProjectId != null) 'linked_project_id': linkedProjectId,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SettlementRecordsCompanion copyWith({
    Value<String>? id,
    Value<SettlementKind>? kind,
    Value<SettlementStatus>? status,
    Value<String>? title,
    Value<String>? counterparty,
    Value<int>? amountMinor,
    Value<int>? settledAmountMinor,
    Value<String>? currency,
    Value<int>? occurredAt,
    Value<int?>? dueAt,
    Value<int?>? settledAt,
    Value<String>? notes,
    Value<String?>? linkedProjectId,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return SettlementRecordsCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      status: status ?? this.status,
      title: title ?? this.title,
      counterparty: counterparty ?? this.counterparty,
      amountMinor: amountMinor ?? this.amountMinor,
      settledAmountMinor: settledAmountMinor ?? this.settledAmountMinor,
      currency: currency ?? this.currency,
      occurredAt: occurredAt ?? this.occurredAt,
      dueAt: dueAt ?? this.dueAt,
      settledAt: settledAt ?? this.settledAt,
      notes: notes ?? this.notes,
      linkedProjectId: linkedProjectId ?? this.linkedProjectId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(
        $SettlementRecordsTable.$converterkind.toSql(kind.value),
      );
    }
    if (status.present) {
      map['status'] = Variable<String>(
        $SettlementRecordsTable.$converterstatus.toSql(status.value),
      );
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (counterparty.present) {
      map['counterparty'] = Variable<String>(counterparty.value);
    }
    if (amountMinor.present) {
      map['amount_minor'] = Variable<int>(amountMinor.value);
    }
    if (settledAmountMinor.present) {
      map['settled_amount_minor'] = Variable<int>(settledAmountMinor.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    if (occurredAt.present) {
      map['occurred_at'] = Variable<int>(occurredAt.value);
    }
    if (dueAt.present) {
      map['due_at'] = Variable<int>(dueAt.value);
    }
    if (settledAt.present) {
      map['settled_at'] = Variable<int>(settledAt.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (linkedProjectId.present) {
      map['linked_project_id'] = Variable<String>(linkedProjectId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SettlementRecordsCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('status: $status, ')
          ..write('title: $title, ')
          ..write('counterparty: $counterparty, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('settledAmountMinor: $settledAmountMinor, ')
          ..write('currency: $currency, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('dueAt: $dueAt, ')
          ..write('settledAt: $settledAt, ')
          ..write('notes: $notes, ')
          ..write('linkedProjectId: $linkedProjectId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SettlementPaymentsTable extends SettlementPayments
    with TableInfo<$SettlementPaymentsTable, SettlementPaymentRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SettlementPaymentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 36,
      maxTextLength: 36,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _settlementIdMeta = const VerificationMeta(
    'settlementId',
  );
  @override
  late final GeneratedColumn<String> settlementId = GeneratedColumn<String>(
    'settlement_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES settlement_records (id) ON UPDATE CASCADE ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _amountMinorMeta = const VerificationMeta(
    'amountMinor',
  );
  @override
  late final GeneratedColumn<int> amountMinor = GeneratedColumn<int>(
    'amount_minor',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _occurredAtMeta = const VerificationMeta(
    'occurredAt',
  );
  @override
  late final GeneratedColumn<int> occurredAt = GeneratedColumn<int>(
    'occurred_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 0,
      maxTextLength: 300,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    settlementId,
    amountMinor,
    occurredAt,
    notes,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'settlement_payments';
  @override
  VerificationContext validateIntegrity(
    Insertable<SettlementPaymentRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('settlement_id')) {
      context.handle(
        _settlementIdMeta,
        settlementId.isAcceptableOrUnknown(
          data['settlement_id']!,
          _settlementIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_settlementIdMeta);
    }
    if (data.containsKey('amount_minor')) {
      context.handle(
        _amountMinorMeta,
        amountMinor.isAcceptableOrUnknown(
          data['amount_minor']!,
          _amountMinorMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_amountMinorMeta);
    }
    if (data.containsKey('occurred_at')) {
      context.handle(
        _occurredAtMeta,
        occurredAt.isAcceptableOrUnknown(data['occurred_at']!, _occurredAtMeta),
      );
    } else if (isInserting) {
      context.missing(_occurredAtMeta);
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SettlementPaymentRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SettlementPaymentRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      settlementId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}settlement_id'],
      )!,
      amountMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_minor'],
      )!,
      occurredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}occurred_at'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $SettlementPaymentsTable createAlias(String alias) {
    return $SettlementPaymentsTable(attachedDatabase, alias);
  }
}

class SettlementPaymentRow extends DataClass
    implements Insertable<SettlementPaymentRow> {
  /// Lowercase 36-char UUID v4.
  final String id;

  /// Parent `settlement_records.id` (`ON DELETE CASCADE`).
  final String settlementId;

  /// Strictly positive integer minor units in the parent record's currency.
  /// NEVER double.
  final int amountMinor;

  /// UTC midnight epoch_ms of the calendar date this payment occurred.
  final int occurredAt;

  /// Optional free-form notes (0..300 chars).
  final String notes;

  /// UTC epoch_ms creation timestamp.
  final int createdAt;
  const SettlementPaymentRow({
    required this.id,
    required this.settlementId,
    required this.amountMinor,
    required this.occurredAt,
    required this.notes,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['settlement_id'] = Variable<String>(settlementId);
    map['amount_minor'] = Variable<int>(amountMinor);
    map['occurred_at'] = Variable<int>(occurredAt);
    map['notes'] = Variable<String>(notes);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  SettlementPaymentsCompanion toCompanion(bool nullToAbsent) {
    return SettlementPaymentsCompanion(
      id: Value(id),
      settlementId: Value(settlementId),
      amountMinor: Value(amountMinor),
      occurredAt: Value(occurredAt),
      notes: Value(notes),
      createdAt: Value(createdAt),
    );
  }

  factory SettlementPaymentRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SettlementPaymentRow(
      id: serializer.fromJson<String>(json['id']),
      settlementId: serializer.fromJson<String>(json['settlementId']),
      amountMinor: serializer.fromJson<int>(json['amountMinor']),
      occurredAt: serializer.fromJson<int>(json['occurredAt']),
      notes: serializer.fromJson<String>(json['notes']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'settlementId': serializer.toJson<String>(settlementId),
      'amountMinor': serializer.toJson<int>(amountMinor),
      'occurredAt': serializer.toJson<int>(occurredAt),
      'notes': serializer.toJson<String>(notes),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  SettlementPaymentRow copyWith({
    String? id,
    String? settlementId,
    int? amountMinor,
    int? occurredAt,
    String? notes,
    int? createdAt,
  }) => SettlementPaymentRow(
    id: id ?? this.id,
    settlementId: settlementId ?? this.settlementId,
    amountMinor: amountMinor ?? this.amountMinor,
    occurredAt: occurredAt ?? this.occurredAt,
    notes: notes ?? this.notes,
    createdAt: createdAt ?? this.createdAt,
  );
  SettlementPaymentRow copyWithCompanion(SettlementPaymentsCompanion data) {
    return SettlementPaymentRow(
      id: data.id.present ? data.id.value : this.id,
      settlementId: data.settlementId.present
          ? data.settlementId.value
          : this.settlementId,
      amountMinor: data.amountMinor.present
          ? data.amountMinor.value
          : this.amountMinor,
      occurredAt: data.occurredAt.present
          ? data.occurredAt.value
          : this.occurredAt,
      notes: data.notes.present ? data.notes.value : this.notes,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SettlementPaymentRow(')
          ..write('id: $id, ')
          ..write('settlementId: $settlementId, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('notes: $notes, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, settlementId, amountMinor, occurredAt, notes, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SettlementPaymentRow &&
          other.id == this.id &&
          other.settlementId == this.settlementId &&
          other.amountMinor == this.amountMinor &&
          other.occurredAt == this.occurredAt &&
          other.notes == this.notes &&
          other.createdAt == this.createdAt);
}

class SettlementPaymentsCompanion
    extends UpdateCompanion<SettlementPaymentRow> {
  final Value<String> id;
  final Value<String> settlementId;
  final Value<int> amountMinor;
  final Value<int> occurredAt;
  final Value<String> notes;
  final Value<int> createdAt;
  final Value<int> rowid;
  const SettlementPaymentsCompanion({
    this.id = const Value.absent(),
    this.settlementId = const Value.absent(),
    this.amountMinor = const Value.absent(),
    this.occurredAt = const Value.absent(),
    this.notes = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SettlementPaymentsCompanion.insert({
    required String id,
    required String settlementId,
    required int amountMinor,
    required int occurredAt,
    this.notes = const Value.absent(),
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       settlementId = Value(settlementId),
       amountMinor = Value(amountMinor),
       occurredAt = Value(occurredAt),
       createdAt = Value(createdAt);
  static Insertable<SettlementPaymentRow> custom({
    Expression<String>? id,
    Expression<String>? settlementId,
    Expression<int>? amountMinor,
    Expression<int>? occurredAt,
    Expression<String>? notes,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (settlementId != null) 'settlement_id': settlementId,
      if (amountMinor != null) 'amount_minor': amountMinor,
      if (occurredAt != null) 'occurred_at': occurredAt,
      if (notes != null) 'notes': notes,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SettlementPaymentsCompanion copyWith({
    Value<String>? id,
    Value<String>? settlementId,
    Value<int>? amountMinor,
    Value<int>? occurredAt,
    Value<String>? notes,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return SettlementPaymentsCompanion(
      id: id ?? this.id,
      settlementId: settlementId ?? this.settlementId,
      amountMinor: amountMinor ?? this.amountMinor,
      occurredAt: occurredAt ?? this.occurredAt,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (settlementId.present) {
      map['settlement_id'] = Variable<String>(settlementId.value);
    }
    if (amountMinor.present) {
      map['amount_minor'] = Variable<int>(amountMinor.value);
    }
    if (occurredAt.present) {
      map['occurred_at'] = Variable<int>(occurredAt.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SettlementPaymentsCompanion(')
          ..write('id: $id, ')
          ..write('settlementId: $settlementId, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('notes: $notes, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ReimbursementProjectsTable reimbursementProjects =
      $ReimbursementProjectsTable(this);
  late final $ExpenseItemsTable expenseItems = $ExpenseItemsTable(this);
  late final $AttachmentFilesTable attachmentFiles = $AttachmentFilesTable(
    this,
  );
  late final $SubscriptionsTable subscriptions = $SubscriptionsTable(this);
  late final $ReminderLogsTable reminderLogs = $ReminderLogsTable(this);
  late final $ExchangeRatesTable exchangeRates = $ExchangeRatesTable(this);
  late final $ImportBatchesTable importBatches = $ImportBatchesTable(this);
  late final $LedgerTransactionsTable ledgerTransactions =
      $LedgerTransactionsTable(this);
  late final $MonthlyBudgetsTable monthlyBudgets = $MonthlyBudgetsTable(this);
  late final $SavingsJarsTable savingsJars = $SavingsJarsTable(this);
  late final $SavingsJarEntriesTable savingsJarEntries =
      $SavingsJarEntriesTable(this);
  late final $CustomSubCategoriesTable customSubCategories =
      $CustomSubCategoriesTable(this);
  late final $SettlementRecordsTable settlementRecords =
      $SettlementRecordsTable(this);
  late final $SettlementPaymentsTable settlementPayments =
      $SettlementPaymentsTable(this);
  late final Index idxProjectsStatusDeadline = Index(
    'idx_projects_status_deadline',
    'CREATE INDEX idx_projects_status_deadline ON reimbursement_projects (status, deadline_at)',
  );
  late final Index idxProjectsUpdatedAt = Index(
    'idx_projects_updated_at',
    'CREATE INDEX idx_projects_updated_at ON reimbursement_projects (updated_at)',
  );
  late final Index idxExpensesProjectDate = Index(
    'idx_expenses_project_date',
    'CREATE INDEX idx_expenses_project_date ON expense_items (project_id, incurred_at, created_at)',
  );
  late final Index idxExpensesDupFingerprint = Index(
    'idx_expenses_dup_fingerprint',
    'CREATE INDEX idx_expenses_dup_fingerprint ON expense_items (incurred_at, amount_minor, currency)',
  );
  late final Index idxAttachmentsExpenseSort = Index(
    'idx_attachments_expense_sort',
    'CREATE INDEX idx_attachments_expense_sort ON attachment_files (expense_id, sort_order, created_at)',
  );
  late final Index idxAttachmentsSha256 = Index(
    'idx_attachments_sha256',
    'CREATE INDEX idx_attachments_sha256 ON attachment_files (sha256_hash)',
  );
  late final Index idxSubscriptionsStatusNextBilling = Index(
    'idx_subscriptions_status_next_billing',
    'CREATE INDEX idx_subscriptions_status_next_billing ON subscriptions (status, next_billing_at)',
  );
  late final Index idxSubscriptionsTrial = Index(
    'idx_subscriptions_trial',
    'CREATE INDEX idx_subscriptions_trial ON subscriptions (is_trial, status, trial_ends_at)',
  );
  late final Index idxReminderStatusScheduled = Index(
    'idx_reminder_status_scheduled',
    'CREATE INDEX idx_reminder_status_scheduled ON reminder_logs (status, scheduled_at)',
  );
  late final Index idxReminderTarget = Index(
    'idx_reminder_target',
    'CREATE INDEX idx_reminder_target ON reminder_logs (target_type, target_id)',
  );
  late final Index idxImportBatchesCreated = Index(
    'idx_import_batches_created',
    'CREATE INDEX idx_import_batches_created ON import_batches (created_at)',
  );
  late final Index idxLedgerOccurredType = Index(
    'idx_ledger_occurred_type',
    'CREATE INDEX idx_ledger_occurred_type ON ledger_transactions (occurred_at, type, created_at)',
  );
  late final Index idxLedgerCategoryDate = Index(
    'idx_ledger_category_date',
    'CREATE INDEX idx_ledger_category_date ON ledger_transactions (category, occurred_at)',
  );
  late final Index idxLedgerAccountDate = Index(
    'idx_ledger_account_date',
    'CREATE INDEX idx_ledger_account_date ON ledger_transactions (account, occurred_at)',
  );
  late final Index idxLedgerReimbursable = Index(
    'idx_ledger_reimbursable',
    'CREATE INDEX idx_ledger_reimbursable ON ledger_transactions (is_reimbursable, linked_expense_id, occurred_at)',
  );
  late final Index idxBudgetsYearMonth = Index(
    'idx_budgets_year_month',
    'CREATE INDEX idx_budgets_year_month ON monthly_budgets (year_month)',
  );
  late final Index uxCustomSubCatName = Index(
    'ux_custom_sub_cat_name',
    'CREATE UNIQUE INDEX ux_custom_sub_cat_name ON custom_sub_categories (category, name)',
  );
  late final Index idxSettlementsStatusKindDate = Index(
    'idx_settlements_status_kind_date',
    'CREATE INDEX idx_settlements_status_kind_date ON settlement_records (status, kind, occurred_at)',
  );
  late final Index idxSettlementPaymentsRecordDate = Index(
    'idx_settlement_payments_record_date',
    'CREATE INDEX idx_settlement_payments_record_date ON settlement_payments (settlement_id, occurred_at)',
  );
  late final ClaimsDao claimsDao = ClaimsDao(this as AppDatabase);
  late final SubscriptionsDao subscriptionsDao = SubscriptionsDao(
    this as AppDatabase,
  );
  late final RemindersDao remindersDao = RemindersDao(this as AppDatabase);
  late final ExchangeRatesDao exchangeRatesDao = ExchangeRatesDao(
    this as AppDatabase,
  );
  late final LedgerDao ledgerDao = LedgerDao(this as AppDatabase);
  late final PiggyBankDao piggyBankDao = PiggyBankDao(this as AppDatabase);
  late final SettlementsDao settlementsDao = SettlementsDao(
    this as AppDatabase,
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    reimbursementProjects,
    expenseItems,
    attachmentFiles,
    subscriptions,
    reminderLogs,
    exchangeRates,
    importBatches,
    ledgerTransactions,
    monthlyBudgets,
    savingsJars,
    savingsJarEntries,
    customSubCategories,
    settlementRecords,
    settlementPayments,
    idxProjectsStatusDeadline,
    idxProjectsUpdatedAt,
    idxExpensesProjectDate,
    idxExpensesDupFingerprint,
    idxAttachmentsExpenseSort,
    idxAttachmentsSha256,
    idxSubscriptionsStatusNextBilling,
    idxSubscriptionsTrial,
    idxReminderStatusScheduled,
    idxReminderTarget,
    idxImportBatchesCreated,
    idxLedgerOccurredType,
    idxLedgerCategoryDate,
    idxLedgerAccountDate,
    idxLedgerReimbursable,
    idxBudgetsYearMonth,
    uxCustomSubCatName,
    idxSettlementsStatusKindDate,
    idxSettlementPaymentsRecordDate,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'reimbursement_projects',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [TableUpdate('expense_items', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'expense_items',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('attachment_files', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'expense_items',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [TableUpdate('attachment_files', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'expense_items',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('ledger_transactions', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'expense_items',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [TableUpdate('ledger_transactions', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'subscriptions',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('ledger_transactions', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'subscriptions',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [TableUpdate('ledger_transactions', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'import_batches',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('ledger_transactions', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'import_batches',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [TableUpdate('ledger_transactions', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'savings_jars',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('savings_jar_entries', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'savings_jars',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [TableUpdate('savings_jar_entries', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'reimbursement_projects',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('settlement_records', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'reimbursement_projects',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [TableUpdate('settlement_records', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'settlement_records',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('settlement_payments', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'settlement_records',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [TableUpdate('settlement_payments', kind: UpdateKind.update)],
    ),
  ]);
}

typedef $$ReimbursementProjectsTableCreateCompanionBuilder =
    ReimbursementProjectsCompanion Function({
      required String id,
      required String title,
      Value<ProjectStatus> status,
      required String baseCurrency,
      Value<int?> budgetMinor,
      Value<int?> deadlineAt,
      Value<int?> submittedAt,
      Value<int?> reimbursedAt,
      Value<int> deadlineRemindDays,
      Value<int> unpaidFollowUpDays,
      Value<String> notes,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$ReimbursementProjectsTableUpdateCompanionBuilder =
    ReimbursementProjectsCompanion Function({
      Value<String> id,
      Value<String> title,
      Value<ProjectStatus> status,
      Value<String> baseCurrency,
      Value<int?> budgetMinor,
      Value<int?> deadlineAt,
      Value<int?> submittedAt,
      Value<int?> reimbursedAt,
      Value<int> deadlineRemindDays,
      Value<int> unpaidFollowUpDays,
      Value<String> notes,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

final class $$ReimbursementProjectsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $ReimbursementProjectsTable,
          ReimbursementProjectRow
        > {
  $$ReimbursementProjectsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$ExpenseItemsTable, List<ExpenseItemRow>>
  _expenseItemsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.expenseItems,
    aliasName: 'reimbursement_projects__id__expense_items__project_id',
  );

  $$ExpenseItemsTableProcessedTableManager get expenseItemsRefs {
    final manager = $$ExpenseItemsTableTableManager(
      $_db,
      $_db.expenseItems,
    ).filter((f) => f.projectId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_expenseItemsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$SettlementRecordsTable, List<SettlementRecordRow>>
  _settlementRecordsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.settlementRecords,
        aliasName:
            'reimbursement_projects__id__settlement_records__linked_project_id',
      );

  $$SettlementRecordsTableProcessedTableManager get settlementRecordsRefs {
    final manager =
        $$SettlementRecordsTableTableManager(
          $_db,
          $_db.settlementRecords,
        ).filter(
          (f) => f.linkedProjectId.id.sqlEquals($_itemColumn<String>('id')!),
        );

    final cache = $_typedResult.readTableOrNull(
      _settlementRecordsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ReimbursementProjectsTableFilterComposer
    extends Composer<_$AppDatabase, $ReimbursementProjectsTable> {
  $$ReimbursementProjectsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ProjectStatus, ProjectStatus, String>
  get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get baseCurrency => $composableBuilder(
    column: $table.baseCurrency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get budgetMinor => $composableBuilder(
    column: $table.budgetMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deadlineAt => $composableBuilder(
    column: $table.deadlineAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get submittedAt => $composableBuilder(
    column: $table.submittedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get reimbursedAt => $composableBuilder(
    column: $table.reimbursedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deadlineRemindDays => $composableBuilder(
    column: $table.deadlineRemindDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get unpaidFollowUpDays => $composableBuilder(
    column: $table.unpaidFollowUpDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> expenseItemsRefs(
    Expression<bool> Function($$ExpenseItemsTableFilterComposer f) f,
  ) {
    final $$ExpenseItemsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.expenseItems,
      getReferencedColumn: (t) => t.projectId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExpenseItemsTableFilterComposer(
            $db: $db,
            $table: $db.expenseItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> settlementRecordsRefs(
    Expression<bool> Function($$SettlementRecordsTableFilterComposer f) f,
  ) {
    final $$SettlementRecordsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.settlementRecords,
      getReferencedColumn: (t) => t.linkedProjectId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SettlementRecordsTableFilterComposer(
            $db: $db,
            $table: $db.settlementRecords,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ReimbursementProjectsTableOrderingComposer
    extends Composer<_$AppDatabase, $ReimbursementProjectsTable> {
  $$ReimbursementProjectsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get baseCurrency => $composableBuilder(
    column: $table.baseCurrency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get budgetMinor => $composableBuilder(
    column: $table.budgetMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deadlineAt => $composableBuilder(
    column: $table.deadlineAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get submittedAt => $composableBuilder(
    column: $table.submittedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get reimbursedAt => $composableBuilder(
    column: $table.reimbursedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deadlineRemindDays => $composableBuilder(
    column: $table.deadlineRemindDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get unpaidFollowUpDays => $composableBuilder(
    column: $table.unpaidFollowUpDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReimbursementProjectsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReimbursementProjectsTable> {
  $$ReimbursementProjectsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumnWithTypeConverter<ProjectStatus, String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get baseCurrency => $composableBuilder(
    column: $table.baseCurrency,
    builder: (column) => column,
  );

  GeneratedColumn<int> get budgetMinor => $composableBuilder(
    column: $table.budgetMinor,
    builder: (column) => column,
  );

  GeneratedColumn<int> get deadlineAt => $composableBuilder(
    column: $table.deadlineAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get submittedAt => $composableBuilder(
    column: $table.submittedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get reimbursedAt => $composableBuilder(
    column: $table.reimbursedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get deadlineRemindDays => $composableBuilder(
    column: $table.deadlineRemindDays,
    builder: (column) => column,
  );

  GeneratedColumn<int> get unpaidFollowUpDays => $composableBuilder(
    column: $table.unpaidFollowUpDays,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> expenseItemsRefs<T extends Object>(
    Expression<T> Function($$ExpenseItemsTableAnnotationComposer a) f,
  ) {
    final $$ExpenseItemsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.expenseItems,
      getReferencedColumn: (t) => t.projectId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExpenseItemsTableAnnotationComposer(
            $db: $db,
            $table: $db.expenseItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> settlementRecordsRefs<T extends Object>(
    Expression<T> Function($$SettlementRecordsTableAnnotationComposer a) f,
  ) {
    final $$SettlementRecordsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.settlementRecords,
          getReferencedColumn: (t) => t.linkedProjectId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$SettlementRecordsTableAnnotationComposer(
                $db: $db,
                $table: $db.settlementRecords,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$ReimbursementProjectsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReimbursementProjectsTable,
          ReimbursementProjectRow,
          $$ReimbursementProjectsTableFilterComposer,
          $$ReimbursementProjectsTableOrderingComposer,
          $$ReimbursementProjectsTableAnnotationComposer,
          $$ReimbursementProjectsTableCreateCompanionBuilder,
          $$ReimbursementProjectsTableUpdateCompanionBuilder,
          (ReimbursementProjectRow, $$ReimbursementProjectsTableReferences),
          ReimbursementProjectRow,
          PrefetchHooks Function({
            bool expenseItemsRefs,
            bool settlementRecordsRefs,
          })
        > {
  $$ReimbursementProjectsTableTableManager(
    _$AppDatabase db,
    $ReimbursementProjectsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReimbursementProjectsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$ReimbursementProjectsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$ReimbursementProjectsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<ProjectStatus> status = const Value.absent(),
                Value<String> baseCurrency = const Value.absent(),
                Value<int?> budgetMinor = const Value.absent(),
                Value<int?> deadlineAt = const Value.absent(),
                Value<int?> submittedAt = const Value.absent(),
                Value<int?> reimbursedAt = const Value.absent(),
                Value<int> deadlineRemindDays = const Value.absent(),
                Value<int> unpaidFollowUpDays = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReimbursementProjectsCompanion(
                id: id,
                title: title,
                status: status,
                baseCurrency: baseCurrency,
                budgetMinor: budgetMinor,
                deadlineAt: deadlineAt,
                submittedAt: submittedAt,
                reimbursedAt: reimbursedAt,
                deadlineRemindDays: deadlineRemindDays,
                unpaidFollowUpDays: unpaidFollowUpDays,
                notes: notes,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String title,
                Value<ProjectStatus> status = const Value.absent(),
                required String baseCurrency,
                Value<int?> budgetMinor = const Value.absent(),
                Value<int?> deadlineAt = const Value.absent(),
                Value<int?> submittedAt = const Value.absent(),
                Value<int?> reimbursedAt = const Value.absent(),
                Value<int> deadlineRemindDays = const Value.absent(),
                Value<int> unpaidFollowUpDays = const Value.absent(),
                Value<String> notes = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ReimbursementProjectsCompanion.insert(
                id: id,
                title: title,
                status: status,
                baseCurrency: baseCurrency,
                budgetMinor: budgetMinor,
                deadlineAt: deadlineAt,
                submittedAt: submittedAt,
                reimbursedAt: reimbursedAt,
                deadlineRemindDays: deadlineRemindDays,
                unpaidFollowUpDays: unpaidFollowUpDays,
                notes: notes,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $ReimbursementProjectsTable,
                    ReimbursementProjectRow
                  >(table),
                  $$ReimbursementProjectsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({expenseItemsRefs = false, settlementRecordsRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (expenseItemsRefs) db.expenseItems,
                    if (settlementRecordsRefs) db.settlementRecords,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (expenseItemsRefs)
                        await $_getPrefetchedDataByColumns<
                          ReimbursementProjectRow,
                          $ReimbursementProjectsTable,
                          ExpenseItemRow,
                          $ExpenseItemsTable
                        >(
                          currentTable: table,
                          referencedTable:
                              $$ReimbursementProjectsTableReferences
                                  ._expenseItemsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ReimbursementProjectsTableReferences(
                                db,
                                table,
                                p0,
                              ).expenseItemsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'project_id',
                          typedResults: items,
                        ),
                      if (settlementRecordsRefs)
                        await $_getPrefetchedDataByColumns<
                          ReimbursementProjectRow,
                          $ReimbursementProjectsTable,
                          SettlementRecordRow,
                          $SettlementRecordsTable
                        >(
                          currentTable: table,
                          referencedTable:
                              $$ReimbursementProjectsTableReferences
                                  ._settlementRecordsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ReimbursementProjectsTableReferences(
                                db,
                                table,
                                p0,
                              ).settlementRecordsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'linked_project_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ReimbursementProjectsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReimbursementProjectsTable,
      ReimbursementProjectRow,
      $$ReimbursementProjectsTableFilterComposer,
      $$ReimbursementProjectsTableOrderingComposer,
      $$ReimbursementProjectsTableAnnotationComposer,
      $$ReimbursementProjectsTableCreateCompanionBuilder,
      $$ReimbursementProjectsTableUpdateCompanionBuilder,
      (ReimbursementProjectRow, $$ReimbursementProjectsTableReferences),
      ReimbursementProjectRow,
      PrefetchHooks Function({
        bool expenseItemsRefs,
        bool settlementRecordsRefs,
      })
    >;
typedef $$ExpenseItemsTableCreateCompanionBuilder =
    ExpenseItemsCompanion Function({
      required String id,
      required String projectId,
      required int amountMinor,
      required String currency,
      Value<int> exchangeRateMicros,
      required int convertedAmountMinor,
      required int incurredAt,
      Value<String> merchant,
      Value<String> merchantNormalized,
      Value<ExpenseCategory> category,
      Value<String?> invoiceNumber,
      Value<String?> invoiceCode,
      Value<String?> invoiceNumberNormalized,
      Value<String?> ocrRawText,
      Value<bool> ocrVerified,
      Value<bool> duplicateWarningDismissed,
      Value<String> notes,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$ExpenseItemsTableUpdateCompanionBuilder =
    ExpenseItemsCompanion Function({
      Value<String> id,
      Value<String> projectId,
      Value<int> amountMinor,
      Value<String> currency,
      Value<int> exchangeRateMicros,
      Value<int> convertedAmountMinor,
      Value<int> incurredAt,
      Value<String> merchant,
      Value<String> merchantNormalized,
      Value<ExpenseCategory> category,
      Value<String?> invoiceNumber,
      Value<String?> invoiceCode,
      Value<String?> invoiceNumberNormalized,
      Value<String?> ocrRawText,
      Value<bool> ocrVerified,
      Value<bool> duplicateWarningDismissed,
      Value<String> notes,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

final class $$ExpenseItemsTableReferences
    extends BaseReferences<_$AppDatabase, $ExpenseItemsTable, ExpenseItemRow> {
  $$ExpenseItemsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ReimbursementProjectsTable _projectIdTable(_$AppDatabase db) => db
      .reimbursementProjects
      .createAlias('expense_items__project_id__reimbursement_projects__id');

  $$ReimbursementProjectsTableProcessedTableManager get projectId {
    final $_column = $_itemColumn<String>('project_id')!;

    final manager = $$ReimbursementProjectsTableTableManager(
      $_db,
      $_db.reimbursementProjects,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_projectIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$AttachmentFilesTable, List<AttachmentFileRow>>
  _attachmentFilesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.attachmentFiles,
    aliasName: 'expense_items__id__attachment_files__expense_id',
  );

  $$AttachmentFilesTableProcessedTableManager get attachmentFilesRefs {
    final manager = $$AttachmentFilesTableTableManager(
      $_db,
      $_db.attachmentFiles,
    ).filter((f) => f.expenseId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _attachmentFilesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $LedgerTransactionsTable,
    List<LedgerTransactionRow>
  >
  _ledgerTransactionsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.ledgerTransactions,
        aliasName: 'expense_items__id__ledger_transactions__linked_expense_id',
      );

  $$LedgerTransactionsTableProcessedTableManager get ledgerTransactionsRefs {
    final manager =
        $$LedgerTransactionsTableTableManager(
          $_db,
          $_db.ledgerTransactions,
        ).filter(
          (f) => f.linkedExpenseId.id.sqlEquals($_itemColumn<String>('id')!),
        );

    final cache = $_typedResult.readTableOrNull(
      _ledgerTransactionsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ExpenseItemsTableFilterComposer
    extends Composer<_$AppDatabase, $ExpenseItemsTable> {
  $$ExpenseItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get exchangeRateMicros => $composableBuilder(
    column: $table.exchangeRateMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get convertedAmountMinor => $composableBuilder(
    column: $table.convertedAmountMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get incurredAt => $composableBuilder(
    column: $table.incurredAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get merchant => $composableBuilder(
    column: $table.merchant,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get merchantNormalized => $composableBuilder(
    column: $table.merchantNormalized,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ExpenseCategory, ExpenseCategory, String>
  get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get invoiceNumber => $composableBuilder(
    column: $table.invoiceNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get invoiceCode => $composableBuilder(
    column: $table.invoiceCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get invoiceNumberNormalized => $composableBuilder(
    column: $table.invoiceNumberNormalized,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ocrRawText => $composableBuilder(
    column: $table.ocrRawText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get ocrVerified => $composableBuilder(
    column: $table.ocrVerified,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get duplicateWarningDismissed => $composableBuilder(
    column: $table.duplicateWarningDismissed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$ReimbursementProjectsTableFilterComposer get projectId {
    final $$ReimbursementProjectsTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.projectId,
          referencedTable: $db.reimbursementProjects,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ReimbursementProjectsTableFilterComposer(
                $db: $db,
                $table: $db.reimbursementProjects,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  Expression<bool> attachmentFilesRefs(
    Expression<bool> Function($$AttachmentFilesTableFilterComposer f) f,
  ) {
    final $$AttachmentFilesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.attachmentFiles,
      getReferencedColumn: (t) => t.expenseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AttachmentFilesTableFilterComposer(
            $db: $db,
            $table: $db.attachmentFiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> ledgerTransactionsRefs(
    Expression<bool> Function($$LedgerTransactionsTableFilterComposer f) f,
  ) {
    final $$LedgerTransactionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.ledgerTransactions,
      getReferencedColumn: (t) => t.linkedExpenseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LedgerTransactionsTableFilterComposer(
            $db: $db,
            $table: $db.ledgerTransactions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ExpenseItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $ExpenseItemsTable> {
  $$ExpenseItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get exchangeRateMicros => $composableBuilder(
    column: $table.exchangeRateMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get convertedAmountMinor => $composableBuilder(
    column: $table.convertedAmountMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get incurredAt => $composableBuilder(
    column: $table.incurredAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get merchant => $composableBuilder(
    column: $table.merchant,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get merchantNormalized => $composableBuilder(
    column: $table.merchantNormalized,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get invoiceNumber => $composableBuilder(
    column: $table.invoiceNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get invoiceCode => $composableBuilder(
    column: $table.invoiceCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get invoiceNumberNormalized => $composableBuilder(
    column: $table.invoiceNumberNormalized,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ocrRawText => $composableBuilder(
    column: $table.ocrRawText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get ocrVerified => $composableBuilder(
    column: $table.ocrVerified,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get duplicateWarningDismissed => $composableBuilder(
    column: $table.duplicateWarningDismissed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$ReimbursementProjectsTableOrderingComposer get projectId {
    final $$ReimbursementProjectsTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.projectId,
          referencedTable: $db.reimbursementProjects,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ReimbursementProjectsTableOrderingComposer(
                $db: $db,
                $table: $db.reimbursementProjects,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$ExpenseItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ExpenseItemsTable> {
  $$ExpenseItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get currency =>
      $composableBuilder(column: $table.currency, builder: (column) => column);

  GeneratedColumn<int> get exchangeRateMicros => $composableBuilder(
    column: $table.exchangeRateMicros,
    builder: (column) => column,
  );

  GeneratedColumn<int> get convertedAmountMinor => $composableBuilder(
    column: $table.convertedAmountMinor,
    builder: (column) => column,
  );

  GeneratedColumn<int> get incurredAt => $composableBuilder(
    column: $table.incurredAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get merchant =>
      $composableBuilder(column: $table.merchant, builder: (column) => column);

  GeneratedColumn<String> get merchantNormalized => $composableBuilder(
    column: $table.merchantNormalized,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<ExpenseCategory, String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get invoiceNumber => $composableBuilder(
    column: $table.invoiceNumber,
    builder: (column) => column,
  );

  GeneratedColumn<String> get invoiceCode => $composableBuilder(
    column: $table.invoiceCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get invoiceNumberNormalized => $composableBuilder(
    column: $table.invoiceNumberNormalized,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ocrRawText => $composableBuilder(
    column: $table.ocrRawText,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get ocrVerified => $composableBuilder(
    column: $table.ocrVerified,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get duplicateWarningDismissed => $composableBuilder(
    column: $table.duplicateWarningDismissed,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$ReimbursementProjectsTableAnnotationComposer get projectId {
    final $$ReimbursementProjectsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.projectId,
          referencedTable: $db.reimbursementProjects,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ReimbursementProjectsTableAnnotationComposer(
                $db: $db,
                $table: $db.reimbursementProjects,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  Expression<T> attachmentFilesRefs<T extends Object>(
    Expression<T> Function($$AttachmentFilesTableAnnotationComposer a) f,
  ) {
    final $$AttachmentFilesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.attachmentFiles,
      getReferencedColumn: (t) => t.expenseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AttachmentFilesTableAnnotationComposer(
            $db: $db,
            $table: $db.attachmentFiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> ledgerTransactionsRefs<T extends Object>(
    Expression<T> Function($$LedgerTransactionsTableAnnotationComposer a) f,
  ) {
    final $$LedgerTransactionsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.ledgerTransactions,
          getReferencedColumn: (t) => t.linkedExpenseId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LedgerTransactionsTableAnnotationComposer(
                $db: $db,
                $table: $db.ledgerTransactions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$ExpenseItemsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ExpenseItemsTable,
          ExpenseItemRow,
          $$ExpenseItemsTableFilterComposer,
          $$ExpenseItemsTableOrderingComposer,
          $$ExpenseItemsTableAnnotationComposer,
          $$ExpenseItemsTableCreateCompanionBuilder,
          $$ExpenseItemsTableUpdateCompanionBuilder,
          (ExpenseItemRow, $$ExpenseItemsTableReferences),
          ExpenseItemRow,
          PrefetchHooks Function({
            bool projectId,
            bool attachmentFilesRefs,
            bool ledgerTransactionsRefs,
          })
        > {
  $$ExpenseItemsTableTableManager(_$AppDatabase db, $ExpenseItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExpenseItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExpenseItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExpenseItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> projectId = const Value.absent(),
                Value<int> amountMinor = const Value.absent(),
                Value<String> currency = const Value.absent(),
                Value<int> exchangeRateMicros = const Value.absent(),
                Value<int> convertedAmountMinor = const Value.absent(),
                Value<int> incurredAt = const Value.absent(),
                Value<String> merchant = const Value.absent(),
                Value<String> merchantNormalized = const Value.absent(),
                Value<ExpenseCategory> category = const Value.absent(),
                Value<String?> invoiceNumber = const Value.absent(),
                Value<String?> invoiceCode = const Value.absent(),
                Value<String?> invoiceNumberNormalized = const Value.absent(),
                Value<String?> ocrRawText = const Value.absent(),
                Value<bool> ocrVerified = const Value.absent(),
                Value<bool> duplicateWarningDismissed = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExpenseItemsCompanion(
                id: id,
                projectId: projectId,
                amountMinor: amountMinor,
                currency: currency,
                exchangeRateMicros: exchangeRateMicros,
                convertedAmountMinor: convertedAmountMinor,
                incurredAt: incurredAt,
                merchant: merchant,
                merchantNormalized: merchantNormalized,
                category: category,
                invoiceNumber: invoiceNumber,
                invoiceCode: invoiceCode,
                invoiceNumberNormalized: invoiceNumberNormalized,
                ocrRawText: ocrRawText,
                ocrVerified: ocrVerified,
                duplicateWarningDismissed: duplicateWarningDismissed,
                notes: notes,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String projectId,
                required int amountMinor,
                required String currency,
                Value<int> exchangeRateMicros = const Value.absent(),
                required int convertedAmountMinor,
                required int incurredAt,
                Value<String> merchant = const Value.absent(),
                Value<String> merchantNormalized = const Value.absent(),
                Value<ExpenseCategory> category = const Value.absent(),
                Value<String?> invoiceNumber = const Value.absent(),
                Value<String?> invoiceCode = const Value.absent(),
                Value<String?> invoiceNumberNormalized = const Value.absent(),
                Value<String?> ocrRawText = const Value.absent(),
                Value<bool> ocrVerified = const Value.absent(),
                Value<bool> duplicateWarningDismissed = const Value.absent(),
                Value<String> notes = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ExpenseItemsCompanion.insert(
                id: id,
                projectId: projectId,
                amountMinor: amountMinor,
                currency: currency,
                exchangeRateMicros: exchangeRateMicros,
                convertedAmountMinor: convertedAmountMinor,
                incurredAt: incurredAt,
                merchant: merchant,
                merchantNormalized: merchantNormalized,
                category: category,
                invoiceNumber: invoiceNumber,
                invoiceCode: invoiceCode,
                invoiceNumberNormalized: invoiceNumberNormalized,
                ocrRawText: ocrRawText,
                ocrVerified: ocrVerified,
                duplicateWarningDismissed: duplicateWarningDismissed,
                notes: notes,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ExpenseItemsTable, ExpenseItemRow>(table),
                  $$ExpenseItemsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                projectId = false,
                attachmentFilesRefs = false,
                ledgerTransactionsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (attachmentFilesRefs) db.attachmentFiles,
                    if (ledgerTransactionsRefs) db.ledgerTransactions,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (projectId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.projectId,
                            referencedTable: $$ExpenseItemsTableReferences
                                ._projectIdTable(db),
                            referencedColumn: $$ExpenseItemsTableReferences
                                ._projectIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (attachmentFilesRefs)
                        await $_getPrefetchedDataByColumns<
                          ExpenseItemRow,
                          $ExpenseItemsTable,
                          AttachmentFileRow,
                          $AttachmentFilesTable
                        >(
                          currentTable: table,
                          referencedTable: $$ExpenseItemsTableReferences
                              ._attachmentFilesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ExpenseItemsTableReferences(
                                db,
                                table,
                                p0,
                              ).attachmentFilesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'expense_id',
                          typedResults: items,
                        ),
                      if (ledgerTransactionsRefs)
                        await $_getPrefetchedDataByColumns<
                          ExpenseItemRow,
                          $ExpenseItemsTable,
                          LedgerTransactionRow,
                          $LedgerTransactionsTable
                        >(
                          currentTable: table,
                          referencedTable: $$ExpenseItemsTableReferences
                              ._ledgerTransactionsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ExpenseItemsTableReferences(
                                db,
                                table,
                                p0,
                              ).ledgerTransactionsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'linked_expense_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ExpenseItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ExpenseItemsTable,
      ExpenseItemRow,
      $$ExpenseItemsTableFilterComposer,
      $$ExpenseItemsTableOrderingComposer,
      $$ExpenseItemsTableAnnotationComposer,
      $$ExpenseItemsTableCreateCompanionBuilder,
      $$ExpenseItemsTableUpdateCompanionBuilder,
      (ExpenseItemRow, $$ExpenseItemsTableReferences),
      ExpenseItemRow,
      PrefetchHooks Function({
        bool projectId,
        bool attachmentFilesRefs,
        bool ledgerTransactionsRefs,
      })
    >;
typedef $$AttachmentFilesTableCreateCompanionBuilder =
    AttachmentFilesCompanion Function({
      required String id,
      required String expenseId,
      required AttachmentFileType fileType,
      required String mimeType,
      required String localRelPath,
      Value<String> originalFilename,
      required String sha256Hash,
      required int fileSizeBytes,
      Value<int> pageCount,
      Value<int> sortOrder,
      required int createdAt,
      Value<int> rowid,
    });
typedef $$AttachmentFilesTableUpdateCompanionBuilder =
    AttachmentFilesCompanion Function({
      Value<String> id,
      Value<String> expenseId,
      Value<AttachmentFileType> fileType,
      Value<String> mimeType,
      Value<String> localRelPath,
      Value<String> originalFilename,
      Value<String> sha256Hash,
      Value<int> fileSizeBytes,
      Value<int> pageCount,
      Value<int> sortOrder,
      Value<int> createdAt,
      Value<int> rowid,
    });

final class $$AttachmentFilesTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $AttachmentFilesTable,
          AttachmentFileRow
        > {
  $$AttachmentFilesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ExpenseItemsTable _expenseIdTable(_$AppDatabase db) => db.expenseItems
      .createAlias('attachment_files__expense_id__expense_items__id');

  $$ExpenseItemsTableProcessedTableManager get expenseId {
    final $_column = $_itemColumn<String>('expense_id')!;

    final manager = $$ExpenseItemsTableTableManager(
      $_db,
      $_db.expenseItems,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_expenseIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$AttachmentFilesTableFilterComposer
    extends Composer<_$AppDatabase, $AttachmentFilesTable> {
  $$AttachmentFilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<AttachmentFileType, AttachmentFileType, String>
  get fileType => $composableBuilder(
    column: $table.fileType,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localRelPath => $composableBuilder(
    column: $table.localRelPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originalFilename => $composableBuilder(
    column: $table.originalFilename,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sha256Hash => $composableBuilder(
    column: $table.sha256Hash,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fileSizeBytes => $composableBuilder(
    column: $table.fileSizeBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pageCount => $composableBuilder(
    column: $table.pageCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$ExpenseItemsTableFilterComposer get expenseId {
    final $$ExpenseItemsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.expenseId,
      referencedTable: $db.expenseItems,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExpenseItemsTableFilterComposer(
            $db: $db,
            $table: $db.expenseItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AttachmentFilesTableOrderingComposer
    extends Composer<_$AppDatabase, $AttachmentFilesTable> {
  $$AttachmentFilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileType => $composableBuilder(
    column: $table.fileType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localRelPath => $composableBuilder(
    column: $table.localRelPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originalFilename => $composableBuilder(
    column: $table.originalFilename,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sha256Hash => $composableBuilder(
    column: $table.sha256Hash,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fileSizeBytes => $composableBuilder(
    column: $table.fileSizeBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pageCount => $composableBuilder(
    column: $table.pageCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$ExpenseItemsTableOrderingComposer get expenseId {
    final $$ExpenseItemsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.expenseId,
      referencedTable: $db.expenseItems,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExpenseItemsTableOrderingComposer(
            $db: $db,
            $table: $db.expenseItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AttachmentFilesTableAnnotationComposer
    extends Composer<_$AppDatabase, $AttachmentFilesTable> {
  $$AttachmentFilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<AttachmentFileType, String> get fileType =>
      $composableBuilder(column: $table.fileType, builder: (column) => column);

  GeneratedColumn<String> get mimeType =>
      $composableBuilder(column: $table.mimeType, builder: (column) => column);

  GeneratedColumn<String> get localRelPath => $composableBuilder(
    column: $table.localRelPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get originalFilename => $composableBuilder(
    column: $table.originalFilename,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sha256Hash => $composableBuilder(
    column: $table.sha256Hash,
    builder: (column) => column,
  );

  GeneratedColumn<int> get fileSizeBytes => $composableBuilder(
    column: $table.fileSizeBytes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get pageCount =>
      $composableBuilder(column: $table.pageCount, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$ExpenseItemsTableAnnotationComposer get expenseId {
    final $$ExpenseItemsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.expenseId,
      referencedTable: $db.expenseItems,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExpenseItemsTableAnnotationComposer(
            $db: $db,
            $table: $db.expenseItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AttachmentFilesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AttachmentFilesTable,
          AttachmentFileRow,
          $$AttachmentFilesTableFilterComposer,
          $$AttachmentFilesTableOrderingComposer,
          $$AttachmentFilesTableAnnotationComposer,
          $$AttachmentFilesTableCreateCompanionBuilder,
          $$AttachmentFilesTableUpdateCompanionBuilder,
          (AttachmentFileRow, $$AttachmentFilesTableReferences),
          AttachmentFileRow,
          PrefetchHooks Function({bool expenseId})
        > {
  $$AttachmentFilesTableTableManager(
    _$AppDatabase db,
    $AttachmentFilesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AttachmentFilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AttachmentFilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AttachmentFilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> expenseId = const Value.absent(),
                Value<AttachmentFileType> fileType = const Value.absent(),
                Value<String> mimeType = const Value.absent(),
                Value<String> localRelPath = const Value.absent(),
                Value<String> originalFilename = const Value.absent(),
                Value<String> sha256Hash = const Value.absent(),
                Value<int> fileSizeBytes = const Value.absent(),
                Value<int> pageCount = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AttachmentFilesCompanion(
                id: id,
                expenseId: expenseId,
                fileType: fileType,
                mimeType: mimeType,
                localRelPath: localRelPath,
                originalFilename: originalFilename,
                sha256Hash: sha256Hash,
                fileSizeBytes: fileSizeBytes,
                pageCount: pageCount,
                sortOrder: sortOrder,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String expenseId,
                required AttachmentFileType fileType,
                required String mimeType,
                required String localRelPath,
                Value<String> originalFilename = const Value.absent(),
                required String sha256Hash,
                required int fileSizeBytes,
                Value<int> pageCount = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => AttachmentFilesCompanion.insert(
                id: id,
                expenseId: expenseId,
                fileType: fileType,
                mimeType: mimeType,
                localRelPath: localRelPath,
                originalFilename: originalFilename,
                sha256Hash: sha256Hash,
                fileSizeBytes: fileSizeBytes,
                pageCount: pageCount,
                sortOrder: sortOrder,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AttachmentFilesTable, AttachmentFileRow>(table),
                  $$AttachmentFilesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({expenseId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (expenseId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.expenseId,
                        referencedTable: $$AttachmentFilesTableReferences
                            ._expenseIdTable(db),
                        referencedColumn: $$AttachmentFilesTableReferences
                            ._expenseIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$AttachmentFilesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AttachmentFilesTable,
      AttachmentFileRow,
      $$AttachmentFilesTableFilterComposer,
      $$AttachmentFilesTableOrderingComposer,
      $$AttachmentFilesTableAnnotationComposer,
      $$AttachmentFilesTableCreateCompanionBuilder,
      $$AttachmentFilesTableUpdateCompanionBuilder,
      (AttachmentFileRow, $$AttachmentFilesTableReferences),
      AttachmentFileRow,
      PrefetchHooks Function({bool expenseId})
    >;
typedef $$SubscriptionsTableCreateCompanionBuilder =
    SubscriptionsCompanion Function({
      required String id,
      required String name,
      Value<String?> templateKey,
      Value<BillingChannel> providerChannel,
      Value<SubscriptionCategory> category,
      required int amountMinor,
      required String currency,
      required BillingCycle billingCycle,
      Value<int?> customCycleDays,
      required int anchorDayOfMonth,
      required int nextBillingAt,
      Value<bool> isTrial,
      Value<int?> trialEndsAt,
      Value<SubscriptionStatus> status,
      Value<List<int>> remindDaysJson,
      Value<int> reminderHour,
      Value<int> reminderMinute,
      Value<String> cancelGuideNote,
      Value<String> notes,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$SubscriptionsTableUpdateCompanionBuilder =
    SubscriptionsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String?> templateKey,
      Value<BillingChannel> providerChannel,
      Value<SubscriptionCategory> category,
      Value<int> amountMinor,
      Value<String> currency,
      Value<BillingCycle> billingCycle,
      Value<int?> customCycleDays,
      Value<int> anchorDayOfMonth,
      Value<int> nextBillingAt,
      Value<bool> isTrial,
      Value<int?> trialEndsAt,
      Value<SubscriptionStatus> status,
      Value<List<int>> remindDaysJson,
      Value<int> reminderHour,
      Value<int> reminderMinute,
      Value<String> cancelGuideNote,
      Value<String> notes,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

final class $$SubscriptionsTableReferences
    extends
        BaseReferences<_$AppDatabase, $SubscriptionsTable, SubscriptionRow> {
  $$SubscriptionsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<
    $LedgerTransactionsTable,
    List<LedgerTransactionRow>
  >
  _ledgerTransactionsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.ledgerTransactions,
        aliasName:
            'subscriptions__id__ledger_transactions__linked_subscription_id',
      );

  $$LedgerTransactionsTableProcessedTableManager get ledgerTransactionsRefs {
    final manager =
        $$LedgerTransactionsTableTableManager(
          $_db,
          $_db.ledgerTransactions,
        ).filter(
          (f) =>
              f.linkedSubscriptionId.id.sqlEquals($_itemColumn<String>('id')!),
        );

    final cache = $_typedResult.readTableOrNull(
      _ledgerTransactionsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SubscriptionsTableFilterComposer
    extends Composer<_$AppDatabase, $SubscriptionsTable> {
  $$SubscriptionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get templateKey => $composableBuilder(
    column: $table.templateKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<BillingChannel, BillingChannel, String>
  get providerChannel => $composableBuilder(
    column: $table.providerChannel,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnWithTypeConverterFilters<
    SubscriptionCategory,
    SubscriptionCategory,
    String
  >
  get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<BillingCycle, BillingCycle, String>
  get billingCycle => $composableBuilder(
    column: $table.billingCycle,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<int> get customCycleDays => $composableBuilder(
    column: $table.customCycleDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get anchorDayOfMonth => $composableBuilder(
    column: $table.anchorDayOfMonth,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get nextBillingAt => $composableBuilder(
    column: $table.nextBillingAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isTrial => $composableBuilder(
    column: $table.isTrial,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get trialEndsAt => $composableBuilder(
    column: $table.trialEndsAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<SubscriptionStatus, SubscriptionStatus, String>
  get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnWithTypeConverterFilters<List<int>, List<int>, String>
  get remindDaysJson => $composableBuilder(
    column: $table.remindDaysJson,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<int> get reminderHour => $composableBuilder(
    column: $table.reminderHour,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get reminderMinute => $composableBuilder(
    column: $table.reminderMinute,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cancelGuideNote => $composableBuilder(
    column: $table.cancelGuideNote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> ledgerTransactionsRefs(
    Expression<bool> Function($$LedgerTransactionsTableFilterComposer f) f,
  ) {
    final $$LedgerTransactionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.ledgerTransactions,
      getReferencedColumn: (t) => t.linkedSubscriptionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LedgerTransactionsTableFilterComposer(
            $db: $db,
            $table: $db.ledgerTransactions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SubscriptionsTableOrderingComposer
    extends Composer<_$AppDatabase, $SubscriptionsTable> {
  $$SubscriptionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get templateKey => $composableBuilder(
    column: $table.templateKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get providerChannel => $composableBuilder(
    column: $table.providerChannel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get billingCycle => $composableBuilder(
    column: $table.billingCycle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get customCycleDays => $composableBuilder(
    column: $table.customCycleDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get anchorDayOfMonth => $composableBuilder(
    column: $table.anchorDayOfMonth,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get nextBillingAt => $composableBuilder(
    column: $table.nextBillingAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isTrial => $composableBuilder(
    column: $table.isTrial,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get trialEndsAt => $composableBuilder(
    column: $table.trialEndsAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remindDaysJson => $composableBuilder(
    column: $table.remindDaysJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get reminderHour => $composableBuilder(
    column: $table.reminderHour,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get reminderMinute => $composableBuilder(
    column: $table.reminderMinute,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cancelGuideNote => $composableBuilder(
    column: $table.cancelGuideNote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SubscriptionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SubscriptionsTable> {
  $$SubscriptionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get templateKey => $composableBuilder(
    column: $table.templateKey,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<BillingChannel, String>
  get providerChannel => $composableBuilder(
    column: $table.providerChannel,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<SubscriptionCategory, String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get currency =>
      $composableBuilder(column: $table.currency, builder: (column) => column);

  GeneratedColumnWithTypeConverter<BillingCycle, String> get billingCycle =>
      $composableBuilder(
        column: $table.billingCycle,
        builder: (column) => column,
      );

  GeneratedColumn<int> get customCycleDays => $composableBuilder(
    column: $table.customCycleDays,
    builder: (column) => column,
  );

  GeneratedColumn<int> get anchorDayOfMonth => $composableBuilder(
    column: $table.anchorDayOfMonth,
    builder: (column) => column,
  );

  GeneratedColumn<int> get nextBillingAt => $composableBuilder(
    column: $table.nextBillingAt,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isTrial =>
      $composableBuilder(column: $table.isTrial, builder: (column) => column);

  GeneratedColumn<int> get trialEndsAt => $composableBuilder(
    column: $table.trialEndsAt,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<SubscriptionStatus, String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumnWithTypeConverter<List<int>, String> get remindDaysJson =>
      $composableBuilder(
        column: $table.remindDaysJson,
        builder: (column) => column,
      );

  GeneratedColumn<int> get reminderHour => $composableBuilder(
    column: $table.reminderHour,
    builder: (column) => column,
  );

  GeneratedColumn<int> get reminderMinute => $composableBuilder(
    column: $table.reminderMinute,
    builder: (column) => column,
  );

  GeneratedColumn<String> get cancelGuideNote => $composableBuilder(
    column: $table.cancelGuideNote,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> ledgerTransactionsRefs<T extends Object>(
    Expression<T> Function($$LedgerTransactionsTableAnnotationComposer a) f,
  ) {
    final $$LedgerTransactionsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.ledgerTransactions,
          getReferencedColumn: (t) => t.linkedSubscriptionId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LedgerTransactionsTableAnnotationComposer(
                $db: $db,
                $table: $db.ledgerTransactions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$SubscriptionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SubscriptionsTable,
          SubscriptionRow,
          $$SubscriptionsTableFilterComposer,
          $$SubscriptionsTableOrderingComposer,
          $$SubscriptionsTableAnnotationComposer,
          $$SubscriptionsTableCreateCompanionBuilder,
          $$SubscriptionsTableUpdateCompanionBuilder,
          (SubscriptionRow, $$SubscriptionsTableReferences),
          SubscriptionRow,
          PrefetchHooks Function({bool ledgerTransactionsRefs})
        > {
  $$SubscriptionsTableTableManager(_$AppDatabase db, $SubscriptionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SubscriptionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SubscriptionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SubscriptionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> templateKey = const Value.absent(),
                Value<BillingChannel> providerChannel = const Value.absent(),
                Value<SubscriptionCategory> category = const Value.absent(),
                Value<int> amountMinor = const Value.absent(),
                Value<String> currency = const Value.absent(),
                Value<BillingCycle> billingCycle = const Value.absent(),
                Value<int?> customCycleDays = const Value.absent(),
                Value<int> anchorDayOfMonth = const Value.absent(),
                Value<int> nextBillingAt = const Value.absent(),
                Value<bool> isTrial = const Value.absent(),
                Value<int?> trialEndsAt = const Value.absent(),
                Value<SubscriptionStatus> status = const Value.absent(),
                Value<List<int>> remindDaysJson = const Value.absent(),
                Value<int> reminderHour = const Value.absent(),
                Value<int> reminderMinute = const Value.absent(),
                Value<String> cancelGuideNote = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SubscriptionsCompanion(
                id: id,
                name: name,
                templateKey: templateKey,
                providerChannel: providerChannel,
                category: category,
                amountMinor: amountMinor,
                currency: currency,
                billingCycle: billingCycle,
                customCycleDays: customCycleDays,
                anchorDayOfMonth: anchorDayOfMonth,
                nextBillingAt: nextBillingAt,
                isTrial: isTrial,
                trialEndsAt: trialEndsAt,
                status: status,
                remindDaysJson: remindDaysJson,
                reminderHour: reminderHour,
                reminderMinute: reminderMinute,
                cancelGuideNote: cancelGuideNote,
                notes: notes,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String?> templateKey = const Value.absent(),
                Value<BillingChannel> providerChannel = const Value.absent(),
                Value<SubscriptionCategory> category = const Value.absent(),
                required int amountMinor,
                required String currency,
                required BillingCycle billingCycle,
                Value<int?> customCycleDays = const Value.absent(),
                required int anchorDayOfMonth,
                required int nextBillingAt,
                Value<bool> isTrial = const Value.absent(),
                Value<int?> trialEndsAt = const Value.absent(),
                Value<SubscriptionStatus> status = const Value.absent(),
                Value<List<int>> remindDaysJson = const Value.absent(),
                Value<int> reminderHour = const Value.absent(),
                Value<int> reminderMinute = const Value.absent(),
                Value<String> cancelGuideNote = const Value.absent(),
                Value<String> notes = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => SubscriptionsCompanion.insert(
                id: id,
                name: name,
                templateKey: templateKey,
                providerChannel: providerChannel,
                category: category,
                amountMinor: amountMinor,
                currency: currency,
                billingCycle: billingCycle,
                customCycleDays: customCycleDays,
                anchorDayOfMonth: anchorDayOfMonth,
                nextBillingAt: nextBillingAt,
                isTrial: isTrial,
                trialEndsAt: trialEndsAt,
                status: status,
                remindDaysJson: remindDaysJson,
                reminderHour: reminderHour,
                reminderMinute: reminderMinute,
                cancelGuideNote: cancelGuideNote,
                notes: notes,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SubscriptionsTable, SubscriptionRow>(table),
                  $$SubscriptionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({ledgerTransactionsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (ledgerTransactionsRefs) db.ledgerTransactions,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (ledgerTransactionsRefs)
                    await $_getPrefetchedDataByColumns<
                      SubscriptionRow,
                      $SubscriptionsTable,
                      LedgerTransactionRow,
                      $LedgerTransactionsTable
                    >(
                      currentTable: table,
                      referencedTable: $$SubscriptionsTableReferences
                          ._ledgerTransactionsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$SubscriptionsTableReferences(
                            db,
                            table,
                            p0,
                          ).ledgerTransactionsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'linked_subscription_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$SubscriptionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SubscriptionsTable,
      SubscriptionRow,
      $$SubscriptionsTableFilterComposer,
      $$SubscriptionsTableOrderingComposer,
      $$SubscriptionsTableAnnotationComposer,
      $$SubscriptionsTableCreateCompanionBuilder,
      $$SubscriptionsTableUpdateCompanionBuilder,
      (SubscriptionRow, $$SubscriptionsTableReferences),
      SubscriptionRow,
      PrefetchHooks Function({bool ledgerTransactionsRefs})
    >;
typedef $$ReminderLogsTableCreateCompanionBuilder =
    ReminderLogsCompanion Function({
      required String id,
      required int notificationId,
      required ReminderTargetType targetType,
      required String targetId,
      required ReminderKind reminderKind,
      required int offsetDays,
      required int cycleAnchorAt,
      required int scheduledAt,
      Value<int?> triggeredAt,
      Value<ReminderLogStatus> status,
      required int createdAt,
      Value<int> rowid,
    });
typedef $$ReminderLogsTableUpdateCompanionBuilder =
    ReminderLogsCompanion Function({
      Value<String> id,
      Value<int> notificationId,
      Value<ReminderTargetType> targetType,
      Value<String> targetId,
      Value<ReminderKind> reminderKind,
      Value<int> offsetDays,
      Value<int> cycleAnchorAt,
      Value<int> scheduledAt,
      Value<int?> triggeredAt,
      Value<ReminderLogStatus> status,
      Value<int> createdAt,
      Value<int> rowid,
    });

class $$ReminderLogsTableFilterComposer
    extends Composer<_$AppDatabase, $ReminderLogsTable> {
  $$ReminderLogsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get notificationId => $composableBuilder(
    column: $table.notificationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ReminderTargetType, ReminderTargetType, String>
  get targetType => $composableBuilder(
    column: $table.targetType,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get targetId => $composableBuilder(
    column: $table.targetId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ReminderKind, ReminderKind, String>
  get reminderKind => $composableBuilder(
    column: $table.reminderKind,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<int> get offsetDays => $composableBuilder(
    column: $table.offsetDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get cycleAnchorAt => $composableBuilder(
    column: $table.cycleAnchorAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get scheduledAt => $composableBuilder(
    column: $table.scheduledAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get triggeredAt => $composableBuilder(
    column: $table.triggeredAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ReminderLogStatus, ReminderLogStatus, String>
  get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReminderLogsTableOrderingComposer
    extends Composer<_$AppDatabase, $ReminderLogsTable> {
  $$ReminderLogsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get notificationId => $composableBuilder(
    column: $table.notificationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get targetType => $composableBuilder(
    column: $table.targetType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get targetId => $composableBuilder(
    column: $table.targetId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reminderKind => $composableBuilder(
    column: $table.reminderKind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get offsetDays => $composableBuilder(
    column: $table.offsetDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get cycleAnchorAt => $composableBuilder(
    column: $table.cycleAnchorAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get scheduledAt => $composableBuilder(
    column: $table.scheduledAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get triggeredAt => $composableBuilder(
    column: $table.triggeredAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReminderLogsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReminderLogsTable> {
  $$ReminderLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get notificationId => $composableBuilder(
    column: $table.notificationId,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<ReminderTargetType, String> get targetType =>
      $composableBuilder(
        column: $table.targetType,
        builder: (column) => column,
      );

  GeneratedColumn<String> get targetId =>
      $composableBuilder(column: $table.targetId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<ReminderKind, String> get reminderKind =>
      $composableBuilder(
        column: $table.reminderKind,
        builder: (column) => column,
      );

  GeneratedColumn<int> get offsetDays => $composableBuilder(
    column: $table.offsetDays,
    builder: (column) => column,
  );

  GeneratedColumn<int> get cycleAnchorAt => $composableBuilder(
    column: $table.cycleAnchorAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get scheduledAt => $composableBuilder(
    column: $table.scheduledAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get triggeredAt => $composableBuilder(
    column: $table.triggeredAt,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<ReminderLogStatus, String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$ReminderLogsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReminderLogsTable,
          ReminderLogRow,
          $$ReminderLogsTableFilterComposer,
          $$ReminderLogsTableOrderingComposer,
          $$ReminderLogsTableAnnotationComposer,
          $$ReminderLogsTableCreateCompanionBuilder,
          $$ReminderLogsTableUpdateCompanionBuilder,
          (
            ReminderLogRow,
            BaseReferences<_$AppDatabase, $ReminderLogsTable, ReminderLogRow>,
          ),
          ReminderLogRow,
          PrefetchHooks Function()
        > {
  $$ReminderLogsTableTableManager(_$AppDatabase db, $ReminderLogsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReminderLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReminderLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReminderLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> notificationId = const Value.absent(),
                Value<ReminderTargetType> targetType = const Value.absent(),
                Value<String> targetId = const Value.absent(),
                Value<ReminderKind> reminderKind = const Value.absent(),
                Value<int> offsetDays = const Value.absent(),
                Value<int> cycleAnchorAt = const Value.absent(),
                Value<int> scheduledAt = const Value.absent(),
                Value<int?> triggeredAt = const Value.absent(),
                Value<ReminderLogStatus> status = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReminderLogsCompanion(
                id: id,
                notificationId: notificationId,
                targetType: targetType,
                targetId: targetId,
                reminderKind: reminderKind,
                offsetDays: offsetDays,
                cycleAnchorAt: cycleAnchorAt,
                scheduledAt: scheduledAt,
                triggeredAt: triggeredAt,
                status: status,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int notificationId,
                required ReminderTargetType targetType,
                required String targetId,
                required ReminderKind reminderKind,
                required int offsetDays,
                required int cycleAnchorAt,
                required int scheduledAt,
                Value<int?> triggeredAt = const Value.absent(),
                Value<ReminderLogStatus> status = const Value.absent(),
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => ReminderLogsCompanion.insert(
                id: id,
                notificationId: notificationId,
                targetType: targetType,
                targetId: targetId,
                reminderKind: reminderKind,
                offsetDays: offsetDays,
                cycleAnchorAt: cycleAnchorAt,
                scheduledAt: scheduledAt,
                triggeredAt: triggeredAt,
                status: status,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ReminderLogsTable, ReminderLogRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ReminderLogsTable,
                    ReminderLogRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReminderLogsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReminderLogsTable,
      ReminderLogRow,
      $$ReminderLogsTableFilterComposer,
      $$ReminderLogsTableOrderingComposer,
      $$ReminderLogsTableAnnotationComposer,
      $$ReminderLogsTableCreateCompanionBuilder,
      $$ReminderLogsTableUpdateCompanionBuilder,
      (
        ReminderLogRow,
        BaseReferences<_$AppDatabase, $ReminderLogsTable, ReminderLogRow>,
      ),
      ReminderLogRow,
      PrefetchHooks Function()
    >;
typedef $$ExchangeRatesTableCreateCompanionBuilder =
    ExchangeRatesCompanion Function({
      required String fromCurrency,
      required String toCurrency,
      required int rateMicros,
      Value<bool> isUserOverride,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$ExchangeRatesTableUpdateCompanionBuilder =
    ExchangeRatesCompanion Function({
      Value<String> fromCurrency,
      Value<String> toCurrency,
      Value<int> rateMicros,
      Value<bool> isUserOverride,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$ExchangeRatesTableFilterComposer
    extends Composer<_$AppDatabase, $ExchangeRatesTable> {
  $$ExchangeRatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get fromCurrency => $composableBuilder(
    column: $table.fromCurrency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get toCurrency => $composableBuilder(
    column: $table.toCurrency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rateMicros => $composableBuilder(
    column: $table.rateMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isUserOverride => $composableBuilder(
    column: $table.isUserOverride,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ExchangeRatesTableOrderingComposer
    extends Composer<_$AppDatabase, $ExchangeRatesTable> {
  $$ExchangeRatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get fromCurrency => $composableBuilder(
    column: $table.fromCurrency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get toCurrency => $composableBuilder(
    column: $table.toCurrency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rateMicros => $composableBuilder(
    column: $table.rateMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isUserOverride => $composableBuilder(
    column: $table.isUserOverride,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ExchangeRatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ExchangeRatesTable> {
  $$ExchangeRatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get fromCurrency => $composableBuilder(
    column: $table.fromCurrency,
    builder: (column) => column,
  );

  GeneratedColumn<String> get toCurrency => $composableBuilder(
    column: $table.toCurrency,
    builder: (column) => column,
  );

  GeneratedColumn<int> get rateMicros => $composableBuilder(
    column: $table.rateMicros,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isUserOverride => $composableBuilder(
    column: $table.isUserOverride,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ExchangeRatesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ExchangeRatesTable,
          ExchangeRateRow,
          $$ExchangeRatesTableFilterComposer,
          $$ExchangeRatesTableOrderingComposer,
          $$ExchangeRatesTableAnnotationComposer,
          $$ExchangeRatesTableCreateCompanionBuilder,
          $$ExchangeRatesTableUpdateCompanionBuilder,
          (
            ExchangeRateRow,
            BaseReferences<_$AppDatabase, $ExchangeRatesTable, ExchangeRateRow>,
          ),
          ExchangeRateRow,
          PrefetchHooks Function()
        > {
  $$ExchangeRatesTableTableManager(_$AppDatabase db, $ExchangeRatesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExchangeRatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExchangeRatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExchangeRatesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> fromCurrency = const Value.absent(),
                Value<String> toCurrency = const Value.absent(),
                Value<int> rateMicros = const Value.absent(),
                Value<bool> isUserOverride = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExchangeRatesCompanion(
                fromCurrency: fromCurrency,
                toCurrency: toCurrency,
                rateMicros: rateMicros,
                isUserOverride: isUserOverride,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String fromCurrency,
                required String toCurrency,
                required int rateMicros,
                Value<bool> isUserOverride = const Value.absent(),
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ExchangeRatesCompanion.insert(
                fromCurrency: fromCurrency,
                toCurrency: toCurrency,
                rateMicros: rateMicros,
                isUserOverride: isUserOverride,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ExchangeRatesTable, ExchangeRateRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ExchangeRatesTable,
                    ExchangeRateRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ExchangeRatesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ExchangeRatesTable,
      ExchangeRateRow,
      $$ExchangeRatesTableFilterComposer,
      $$ExchangeRatesTableOrderingComposer,
      $$ExchangeRatesTableAnnotationComposer,
      $$ExchangeRatesTableCreateCompanionBuilder,
      $$ExchangeRatesTableUpdateCompanionBuilder,
      (
        ExchangeRateRow,
        BaseReferences<_$AppDatabase, $ExchangeRatesTable, ExchangeRateRow>,
      ),
      ExchangeRateRow,
      PrefetchHooks Function()
    >;
typedef $$ImportBatchesTableCreateCompanionBuilder =
    ImportBatchesCompanion Function({
      required String id,
      required LedgerImportSource source,
      required String filename,
      required int importedCount,
      Value<int> skippedCount,
      Value<int> duplicateCount,
      required int createdAt,
      Value<int> rowid,
    });
typedef $$ImportBatchesTableUpdateCompanionBuilder =
    ImportBatchesCompanion Function({
      Value<String> id,
      Value<LedgerImportSource> source,
      Value<String> filename,
      Value<int> importedCount,
      Value<int> skippedCount,
      Value<int> duplicateCount,
      Value<int> createdAt,
      Value<int> rowid,
    });

final class $$ImportBatchesTableReferences
    extends BaseReferences<_$AppDatabase, $ImportBatchesTable, ImportBatchRow> {
  $$ImportBatchesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<
    $LedgerTransactionsTable,
    List<LedgerTransactionRow>
  >
  _ledgerTransactionsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.ledgerTransactions,
        aliasName: 'import_batches__id__ledger_transactions__import_batch_id',
      );

  $$LedgerTransactionsTableProcessedTableManager get ledgerTransactionsRefs {
    final manager = $$LedgerTransactionsTableTableManager(
      $_db,
      $_db.ledgerTransactions,
    ).filter((f) => f.importBatchId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _ledgerTransactionsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ImportBatchesTableFilterComposer
    extends Composer<_$AppDatabase, $ImportBatchesTable> {
  $$ImportBatchesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<LedgerImportSource, LedgerImportSource, String>
  get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get filename => $composableBuilder(
    column: $table.filename,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get importedCount => $composableBuilder(
    column: $table.importedCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get skippedCount => $composableBuilder(
    column: $table.skippedCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get duplicateCount => $composableBuilder(
    column: $table.duplicateCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> ledgerTransactionsRefs(
    Expression<bool> Function($$LedgerTransactionsTableFilterComposer f) f,
  ) {
    final $$LedgerTransactionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.ledgerTransactions,
      getReferencedColumn: (t) => t.importBatchId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LedgerTransactionsTableFilterComposer(
            $db: $db,
            $table: $db.ledgerTransactions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ImportBatchesTableOrderingComposer
    extends Composer<_$AppDatabase, $ImportBatchesTable> {
  $$ImportBatchesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filename => $composableBuilder(
    column: $table.filename,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get importedCount => $composableBuilder(
    column: $table.importedCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get skippedCount => $composableBuilder(
    column: $table.skippedCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get duplicateCount => $composableBuilder(
    column: $table.duplicateCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ImportBatchesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ImportBatchesTable> {
  $$ImportBatchesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<LedgerImportSource, String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get filename =>
      $composableBuilder(column: $table.filename, builder: (column) => column);

  GeneratedColumn<int> get importedCount => $composableBuilder(
    column: $table.importedCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get skippedCount => $composableBuilder(
    column: $table.skippedCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get duplicateCount => $composableBuilder(
    column: $table.duplicateCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  Expression<T> ledgerTransactionsRefs<T extends Object>(
    Expression<T> Function($$LedgerTransactionsTableAnnotationComposer a) f,
  ) {
    final $$LedgerTransactionsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.ledgerTransactions,
          getReferencedColumn: (t) => t.importBatchId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LedgerTransactionsTableAnnotationComposer(
                $db: $db,
                $table: $db.ledgerTransactions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$ImportBatchesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ImportBatchesTable,
          ImportBatchRow,
          $$ImportBatchesTableFilterComposer,
          $$ImportBatchesTableOrderingComposer,
          $$ImportBatchesTableAnnotationComposer,
          $$ImportBatchesTableCreateCompanionBuilder,
          $$ImportBatchesTableUpdateCompanionBuilder,
          (ImportBatchRow, $$ImportBatchesTableReferences),
          ImportBatchRow,
          PrefetchHooks Function({bool ledgerTransactionsRefs})
        > {
  $$ImportBatchesTableTableManager(_$AppDatabase db, $ImportBatchesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ImportBatchesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ImportBatchesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ImportBatchesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<LedgerImportSource> source = const Value.absent(),
                Value<String> filename = const Value.absent(),
                Value<int> importedCount = const Value.absent(),
                Value<int> skippedCount = const Value.absent(),
                Value<int> duplicateCount = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ImportBatchesCompanion(
                id: id,
                source: source,
                filename: filename,
                importedCount: importedCount,
                skippedCount: skippedCount,
                duplicateCount: duplicateCount,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required LedgerImportSource source,
                required String filename,
                required int importedCount,
                Value<int> skippedCount = const Value.absent(),
                Value<int> duplicateCount = const Value.absent(),
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => ImportBatchesCompanion.insert(
                id: id,
                source: source,
                filename: filename,
                importedCount: importedCount,
                skippedCount: skippedCount,
                duplicateCount: duplicateCount,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ImportBatchesTable, ImportBatchRow>(table),
                  $$ImportBatchesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({ledgerTransactionsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (ledgerTransactionsRefs) db.ledgerTransactions,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (ledgerTransactionsRefs)
                    await $_getPrefetchedDataByColumns<
                      ImportBatchRow,
                      $ImportBatchesTable,
                      LedgerTransactionRow,
                      $LedgerTransactionsTable
                    >(
                      currentTable: table,
                      referencedTable: $$ImportBatchesTableReferences
                          ._ledgerTransactionsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$ImportBatchesTableReferences(
                            db,
                            table,
                            p0,
                          ).ledgerTransactionsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'import_batch_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$ImportBatchesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ImportBatchesTable,
      ImportBatchRow,
      $$ImportBatchesTableFilterComposer,
      $$ImportBatchesTableOrderingComposer,
      $$ImportBatchesTableAnnotationComposer,
      $$ImportBatchesTableCreateCompanionBuilder,
      $$ImportBatchesTableUpdateCompanionBuilder,
      (ImportBatchRow, $$ImportBatchesTableReferences),
      ImportBatchRow,
      PrefetchHooks Function({bool ledgerTransactionsRefs})
    >;
typedef $$LedgerTransactionsTableCreateCompanionBuilder =
    LedgerTransactionsCompanion Function({
      required String id,
      required LedgerTransactionType type,
      required LedgerCategory category,
      Value<String> subCategory,
      required int amountMinor,
      required String currency,
      required String baseCurrency,
      Value<int> exchangeRateMicros,
      required int convertedAmountMinor,
      Value<PaymentAccount> account,
      required int occurredAt,
      Value<String> merchant,
      Value<String> notes,
      Value<bool> isReimbursable,
      Value<String?> linkedExpenseId,
      Value<String?> linkedSubscriptionId,
      Value<int?> subscriptionCycleDateUtc,
      Value<LedgerImportSource?> importSource,
      Value<String?> externalTxId,
      Value<String?> importBatchId,
      Value<String?> importFingerprint,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$LedgerTransactionsTableUpdateCompanionBuilder =
    LedgerTransactionsCompanion Function({
      Value<String> id,
      Value<LedgerTransactionType> type,
      Value<LedgerCategory> category,
      Value<String> subCategory,
      Value<int> amountMinor,
      Value<String> currency,
      Value<String> baseCurrency,
      Value<int> exchangeRateMicros,
      Value<int> convertedAmountMinor,
      Value<PaymentAccount> account,
      Value<int> occurredAt,
      Value<String> merchant,
      Value<String> notes,
      Value<bool> isReimbursable,
      Value<String?> linkedExpenseId,
      Value<String?> linkedSubscriptionId,
      Value<int?> subscriptionCycleDateUtc,
      Value<LedgerImportSource?> importSource,
      Value<String?> externalTxId,
      Value<String?> importBatchId,
      Value<String?> importFingerprint,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

final class $$LedgerTransactionsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $LedgerTransactionsTable,
          LedgerTransactionRow
        > {
  $$LedgerTransactionsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ExpenseItemsTable _linkedExpenseIdTable(_$AppDatabase db) => db
      .expenseItems
      .createAlias('ledger_transactions__linked_expense_id__expense_items__id');

  $$ExpenseItemsTableProcessedTableManager? get linkedExpenseId {
    final $_column = $_itemColumn<String>('linked_expense_id');
    if ($_column == null) return null;
    final manager = $$ExpenseItemsTableTableManager(
      $_db,
      $_db.expenseItems,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_linkedExpenseIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $SubscriptionsTable _linkedSubscriptionIdTable(_$AppDatabase db) =>
      db.subscriptions.createAlias(
        'ledger_transactions__linked_subscription_id__subscriptions__id',
      );

  $$SubscriptionsTableProcessedTableManager? get linkedSubscriptionId {
    final $_column = $_itemColumn<String>('linked_subscription_id');
    if ($_column == null) return null;
    final manager = $$SubscriptionsTableTableManager(
      $_db,
      $_db.subscriptions,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(
      _linkedSubscriptionIdTable($_db),
    );
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $ImportBatchesTable _importBatchIdTable(_$AppDatabase db) => db
      .importBatches
      .createAlias('ledger_transactions__import_batch_id__import_batches__id');

  $$ImportBatchesTableProcessedTableManager? get importBatchId {
    final $_column = $_itemColumn<String>('import_batch_id');
    if ($_column == null) return null;
    final manager = $$ImportBatchesTableTableManager(
      $_db,
      $_db.importBatches,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_importBatchIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$LedgerTransactionsTableFilterComposer
    extends Composer<_$AppDatabase, $LedgerTransactionsTable> {
  $$LedgerTransactionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<
    LedgerTransactionType,
    LedgerTransactionType,
    String
  >
  get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnWithTypeConverterFilters<LedgerCategory, LedgerCategory, String>
  get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get subCategory => $composableBuilder(
    column: $table.subCategory,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get baseCurrency => $composableBuilder(
    column: $table.baseCurrency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get exchangeRateMicros => $composableBuilder(
    column: $table.exchangeRateMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get convertedAmountMinor => $composableBuilder(
    column: $table.convertedAmountMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<PaymentAccount, PaymentAccount, String>
  get account => $composableBuilder(
    column: $table.account,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<int> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get merchant => $composableBuilder(
    column: $table.merchant,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isReimbursable => $composableBuilder(
    column: $table.isReimbursable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get subscriptionCycleDateUtc => $composableBuilder(
    column: $table.subscriptionCycleDateUtc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<
    LedgerImportSource?,
    LedgerImportSource,
    String
  >
  get importSource => $composableBuilder(
    column: $table.importSource,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get externalTxId => $composableBuilder(
    column: $table.externalTxId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get importFingerprint => $composableBuilder(
    column: $table.importFingerprint,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$ExpenseItemsTableFilterComposer get linkedExpenseId {
    final $$ExpenseItemsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.linkedExpenseId,
      referencedTable: $db.expenseItems,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExpenseItemsTableFilterComposer(
            $db: $db,
            $table: $db.expenseItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$SubscriptionsTableFilterComposer get linkedSubscriptionId {
    final $$SubscriptionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.linkedSubscriptionId,
      referencedTable: $db.subscriptions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SubscriptionsTableFilterComposer(
            $db: $db,
            $table: $db.subscriptions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ImportBatchesTableFilterComposer get importBatchId {
    final $$ImportBatchesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.importBatchId,
      referencedTable: $db.importBatches,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ImportBatchesTableFilterComposer(
            $db: $db,
            $table: $db.importBatches,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LedgerTransactionsTableOrderingComposer
    extends Composer<_$AppDatabase, $LedgerTransactionsTable> {
  $$LedgerTransactionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get subCategory => $composableBuilder(
    column: $table.subCategory,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get baseCurrency => $composableBuilder(
    column: $table.baseCurrency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get exchangeRateMicros => $composableBuilder(
    column: $table.exchangeRateMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get convertedAmountMinor => $composableBuilder(
    column: $table.convertedAmountMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get account => $composableBuilder(
    column: $table.account,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get merchant => $composableBuilder(
    column: $table.merchant,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isReimbursable => $composableBuilder(
    column: $table.isReimbursable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get subscriptionCycleDateUtc => $composableBuilder(
    column: $table.subscriptionCycleDateUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get importSource => $composableBuilder(
    column: $table.importSource,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get externalTxId => $composableBuilder(
    column: $table.externalTxId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get importFingerprint => $composableBuilder(
    column: $table.importFingerprint,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$ExpenseItemsTableOrderingComposer get linkedExpenseId {
    final $$ExpenseItemsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.linkedExpenseId,
      referencedTable: $db.expenseItems,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExpenseItemsTableOrderingComposer(
            $db: $db,
            $table: $db.expenseItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$SubscriptionsTableOrderingComposer get linkedSubscriptionId {
    final $$SubscriptionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.linkedSubscriptionId,
      referencedTable: $db.subscriptions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SubscriptionsTableOrderingComposer(
            $db: $db,
            $table: $db.subscriptions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ImportBatchesTableOrderingComposer get importBatchId {
    final $$ImportBatchesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.importBatchId,
      referencedTable: $db.importBatches,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ImportBatchesTableOrderingComposer(
            $db: $db,
            $table: $db.importBatches,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LedgerTransactionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LedgerTransactionsTable> {
  $$LedgerTransactionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<LedgerTransactionType, String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumnWithTypeConverter<LedgerCategory, String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get subCategory => $composableBuilder(
    column: $table.subCategory,
    builder: (column) => column,
  );

  GeneratedColumn<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get currency =>
      $composableBuilder(column: $table.currency, builder: (column) => column);

  GeneratedColumn<String> get baseCurrency => $composableBuilder(
    column: $table.baseCurrency,
    builder: (column) => column,
  );

  GeneratedColumn<int> get exchangeRateMicros => $composableBuilder(
    column: $table.exchangeRateMicros,
    builder: (column) => column,
  );

  GeneratedColumn<int> get convertedAmountMinor => $composableBuilder(
    column: $table.convertedAmountMinor,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<PaymentAccount, String> get account =>
      $composableBuilder(column: $table.account, builder: (column) => column);

  GeneratedColumn<int> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get merchant =>
      $composableBuilder(column: $table.merchant, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<bool> get isReimbursable => $composableBuilder(
    column: $table.isReimbursable,
    builder: (column) => column,
  );

  GeneratedColumn<int> get subscriptionCycleDateUtc => $composableBuilder(
    column: $table.subscriptionCycleDateUtc,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<LedgerImportSource?, String>
  get importSource => $composableBuilder(
    column: $table.importSource,
    builder: (column) => column,
  );

  GeneratedColumn<String> get externalTxId => $composableBuilder(
    column: $table.externalTxId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get importFingerprint => $composableBuilder(
    column: $table.importFingerprint,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$ExpenseItemsTableAnnotationComposer get linkedExpenseId {
    final $$ExpenseItemsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.linkedExpenseId,
      referencedTable: $db.expenseItems,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExpenseItemsTableAnnotationComposer(
            $db: $db,
            $table: $db.expenseItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$SubscriptionsTableAnnotationComposer get linkedSubscriptionId {
    final $$SubscriptionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.linkedSubscriptionId,
      referencedTable: $db.subscriptions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SubscriptionsTableAnnotationComposer(
            $db: $db,
            $table: $db.subscriptions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ImportBatchesTableAnnotationComposer get importBatchId {
    final $$ImportBatchesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.importBatchId,
      referencedTable: $db.importBatches,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ImportBatchesTableAnnotationComposer(
            $db: $db,
            $table: $db.importBatches,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LedgerTransactionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LedgerTransactionsTable,
          LedgerTransactionRow,
          $$LedgerTransactionsTableFilterComposer,
          $$LedgerTransactionsTableOrderingComposer,
          $$LedgerTransactionsTableAnnotationComposer,
          $$LedgerTransactionsTableCreateCompanionBuilder,
          $$LedgerTransactionsTableUpdateCompanionBuilder,
          (LedgerTransactionRow, $$LedgerTransactionsTableReferences),
          LedgerTransactionRow,
          PrefetchHooks Function({
            bool linkedExpenseId,
            bool linkedSubscriptionId,
            bool importBatchId,
          })
        > {
  $$LedgerTransactionsTableTableManager(
    _$AppDatabase db,
    $LedgerTransactionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LedgerTransactionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LedgerTransactionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LedgerTransactionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<LedgerTransactionType> type = const Value.absent(),
                Value<LedgerCategory> category = const Value.absent(),
                Value<String> subCategory = const Value.absent(),
                Value<int> amountMinor = const Value.absent(),
                Value<String> currency = const Value.absent(),
                Value<String> baseCurrency = const Value.absent(),
                Value<int> exchangeRateMicros = const Value.absent(),
                Value<int> convertedAmountMinor = const Value.absent(),
                Value<PaymentAccount> account = const Value.absent(),
                Value<int> occurredAt = const Value.absent(),
                Value<String> merchant = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<bool> isReimbursable = const Value.absent(),
                Value<String?> linkedExpenseId = const Value.absent(),
                Value<String?> linkedSubscriptionId = const Value.absent(),
                Value<int?> subscriptionCycleDateUtc = const Value.absent(),
                Value<LedgerImportSource?> importSource = const Value.absent(),
                Value<String?> externalTxId = const Value.absent(),
                Value<String?> importBatchId = const Value.absent(),
                Value<String?> importFingerprint = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LedgerTransactionsCompanion(
                id: id,
                type: type,
                category: category,
                subCategory: subCategory,
                amountMinor: amountMinor,
                currency: currency,
                baseCurrency: baseCurrency,
                exchangeRateMicros: exchangeRateMicros,
                convertedAmountMinor: convertedAmountMinor,
                account: account,
                occurredAt: occurredAt,
                merchant: merchant,
                notes: notes,
                isReimbursable: isReimbursable,
                linkedExpenseId: linkedExpenseId,
                linkedSubscriptionId: linkedSubscriptionId,
                subscriptionCycleDateUtc: subscriptionCycleDateUtc,
                importSource: importSource,
                externalTxId: externalTxId,
                importBatchId: importBatchId,
                importFingerprint: importFingerprint,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required LedgerTransactionType type,
                required LedgerCategory category,
                Value<String> subCategory = const Value.absent(),
                required int amountMinor,
                required String currency,
                required String baseCurrency,
                Value<int> exchangeRateMicros = const Value.absent(),
                required int convertedAmountMinor,
                Value<PaymentAccount> account = const Value.absent(),
                required int occurredAt,
                Value<String> merchant = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<bool> isReimbursable = const Value.absent(),
                Value<String?> linkedExpenseId = const Value.absent(),
                Value<String?> linkedSubscriptionId = const Value.absent(),
                Value<int?> subscriptionCycleDateUtc = const Value.absent(),
                Value<LedgerImportSource?> importSource = const Value.absent(),
                Value<String?> externalTxId = const Value.absent(),
                Value<String?> importBatchId = const Value.absent(),
                Value<String?> importFingerprint = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LedgerTransactionsCompanion.insert(
                id: id,
                type: type,
                category: category,
                subCategory: subCategory,
                amountMinor: amountMinor,
                currency: currency,
                baseCurrency: baseCurrency,
                exchangeRateMicros: exchangeRateMicros,
                convertedAmountMinor: convertedAmountMinor,
                account: account,
                occurredAt: occurredAt,
                merchant: merchant,
                notes: notes,
                isReimbursable: isReimbursable,
                linkedExpenseId: linkedExpenseId,
                linkedSubscriptionId: linkedSubscriptionId,
                subscriptionCycleDateUtc: subscriptionCycleDateUtc,
                importSource: importSource,
                externalTxId: externalTxId,
                importBatchId: importBatchId,
                importFingerprint: importFingerprint,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LedgerTransactionsTable, LedgerTransactionRow>(
                    table,
                  ),
                  $$LedgerTransactionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                linkedExpenseId = false,
                linkedSubscriptionId = false,
                importBatchId = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (linkedExpenseId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.linkedExpenseId,
                            referencedTable: $$LedgerTransactionsTableReferences
                                ._linkedExpenseIdTable(db),
                            referencedColumn:
                                $$LedgerTransactionsTableReferences
                                    ._linkedExpenseIdTable(db)
                                    .id,
                          ) as T;
                        }
                        if (linkedSubscriptionId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.linkedSubscriptionId,
                            referencedTable: $$LedgerTransactionsTableReferences
                                ._linkedSubscriptionIdTable(db),
                            referencedColumn:
                                $$LedgerTransactionsTableReferences
                                    ._linkedSubscriptionIdTable(db)
                                    .id,
                          ) as T;
                        }
                        if (importBatchId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.importBatchId,
                            referencedTable: $$LedgerTransactionsTableReferences
                                ._importBatchIdTable(db),
                            referencedColumn:
                                $$LedgerTransactionsTableReferences
                                    ._importBatchIdTable(db)
                                    .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [];
                  },
                );
              },
        ),
      );
}

typedef $$LedgerTransactionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LedgerTransactionsTable,
      LedgerTransactionRow,
      $$LedgerTransactionsTableFilterComposer,
      $$LedgerTransactionsTableOrderingComposer,
      $$LedgerTransactionsTableAnnotationComposer,
      $$LedgerTransactionsTableCreateCompanionBuilder,
      $$LedgerTransactionsTableUpdateCompanionBuilder,
      (LedgerTransactionRow, $$LedgerTransactionsTableReferences),
      LedgerTransactionRow,
      PrefetchHooks Function({
        bool linkedExpenseId,
        bool linkedSubscriptionId,
        bool importBatchId,
      })
    >;
typedef $$MonthlyBudgetsTableCreateCompanionBuilder =
    MonthlyBudgetsCompanion Function({
      required String yearMonth,
      Value<String> category,
      required String currency,
      required int budgetMinor,
      Value<bool> excludeReimbursable,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$MonthlyBudgetsTableUpdateCompanionBuilder =
    MonthlyBudgetsCompanion Function({
      Value<String> yearMonth,
      Value<String> category,
      Value<String> currency,
      Value<int> budgetMinor,
      Value<bool> excludeReimbursable,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$MonthlyBudgetsTableFilterComposer
    extends Composer<_$AppDatabase, $MonthlyBudgetsTable> {
  $$MonthlyBudgetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get yearMonth => $composableBuilder(
    column: $table.yearMonth,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get budgetMinor => $composableBuilder(
    column: $table.budgetMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get excludeReimbursable => $composableBuilder(
    column: $table.excludeReimbursable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MonthlyBudgetsTableOrderingComposer
    extends Composer<_$AppDatabase, $MonthlyBudgetsTable> {
  $$MonthlyBudgetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get yearMonth => $composableBuilder(
    column: $table.yearMonth,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get budgetMinor => $composableBuilder(
    column: $table.budgetMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get excludeReimbursable => $composableBuilder(
    column: $table.excludeReimbursable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MonthlyBudgetsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MonthlyBudgetsTable> {
  $$MonthlyBudgetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get yearMonth =>
      $composableBuilder(column: $table.yearMonth, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get currency =>
      $composableBuilder(column: $table.currency, builder: (column) => column);

  GeneratedColumn<int> get budgetMinor => $composableBuilder(
    column: $table.budgetMinor,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get excludeReimbursable => $composableBuilder(
    column: $table.excludeReimbursable,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$MonthlyBudgetsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MonthlyBudgetsTable,
          MonthlyBudgetRow,
          $$MonthlyBudgetsTableFilterComposer,
          $$MonthlyBudgetsTableOrderingComposer,
          $$MonthlyBudgetsTableAnnotationComposer,
          $$MonthlyBudgetsTableCreateCompanionBuilder,
          $$MonthlyBudgetsTableUpdateCompanionBuilder,
          (
            MonthlyBudgetRow,
            BaseReferences<
              _$AppDatabase,
              $MonthlyBudgetsTable,
              MonthlyBudgetRow
            >,
          ),
          MonthlyBudgetRow,
          PrefetchHooks Function()
        > {
  $$MonthlyBudgetsTableTableManager(
    _$AppDatabase db,
    $MonthlyBudgetsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MonthlyBudgetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MonthlyBudgetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MonthlyBudgetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> yearMonth = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String> currency = const Value.absent(),
                Value<int> budgetMinor = const Value.absent(),
                Value<bool> excludeReimbursable = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MonthlyBudgetsCompanion(
                yearMonth: yearMonth,
                category: category,
                currency: currency,
                budgetMinor: budgetMinor,
                excludeReimbursable: excludeReimbursable,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String yearMonth,
                Value<String> category = const Value.absent(),
                required String currency,
                required int budgetMinor,
                Value<bool> excludeReimbursable = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => MonthlyBudgetsCompanion.insert(
                yearMonth: yearMonth,
                category: category,
                currency: currency,
                budgetMinor: budgetMinor,
                excludeReimbursable: excludeReimbursable,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MonthlyBudgetsTable, MonthlyBudgetRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $MonthlyBudgetsTable,
                    MonthlyBudgetRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MonthlyBudgetsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MonthlyBudgetsTable,
      MonthlyBudgetRow,
      $$MonthlyBudgetsTableFilterComposer,
      $$MonthlyBudgetsTableOrderingComposer,
      $$MonthlyBudgetsTableAnnotationComposer,
      $$MonthlyBudgetsTableCreateCompanionBuilder,
      $$MonthlyBudgetsTableUpdateCompanionBuilder,
      (
        MonthlyBudgetRow,
        BaseReferences<_$AppDatabase, $MonthlyBudgetsTable, MonthlyBudgetRow>,
      ),
      MonthlyBudgetRow,
      PrefetchHooks Function()
    >;
typedef $$SavingsJarsTableCreateCompanionBuilder =
    SavingsJarsCompanion Function({
      required String id,
      required String name,
      Value<String> iconKey,
      Value<String> colorKey,
      Value<int?> targetAmountMinor,
      Value<String> currency,
      Value<bool> archived,
      Value<int> sortOrder,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$SavingsJarsTableUpdateCompanionBuilder =
    SavingsJarsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> iconKey,
      Value<String> colorKey,
      Value<int?> targetAmountMinor,
      Value<String> currency,
      Value<bool> archived,
      Value<int> sortOrder,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

final class $$SavingsJarsTableReferences
    extends BaseReferences<_$AppDatabase, $SavingsJarsTable, SavingsJarRow> {
  $$SavingsJarsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$SavingsJarEntriesTable, List<SavingsJarEntryRow>>
  _savingsJarEntriesRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.savingsJarEntries,
        aliasName: 'savings_jars__id__savings_jar_entries__jar_id',
      );

  $$SavingsJarEntriesTableProcessedTableManager get savingsJarEntriesRefs {
    final manager = $$SavingsJarEntriesTableTableManager(
      $_db,
      $_db.savingsJarEntries,
    ).filter((f) => f.jarId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _savingsJarEntriesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SavingsJarsTableFilterComposer
    extends Composer<_$AppDatabase, $SavingsJarsTable> {
  $$SavingsJarsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get iconKey => $composableBuilder(
    column: $table.iconKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get colorKey => $composableBuilder(
    column: $table.colorKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetAmountMinor => $composableBuilder(
    column: $table.targetAmountMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> savingsJarEntriesRefs(
    Expression<bool> Function($$SavingsJarEntriesTableFilterComposer f) f,
  ) {
    final $$SavingsJarEntriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.savingsJarEntries,
      getReferencedColumn: (t) => t.jarId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SavingsJarEntriesTableFilterComposer(
            $db: $db,
            $table: $db.savingsJarEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SavingsJarsTableOrderingComposer
    extends Composer<_$AppDatabase, $SavingsJarsTable> {
  $$SavingsJarsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get iconKey => $composableBuilder(
    column: $table.iconKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get colorKey => $composableBuilder(
    column: $table.colorKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetAmountMinor => $composableBuilder(
    column: $table.targetAmountMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SavingsJarsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SavingsJarsTable> {
  $$SavingsJarsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get iconKey =>
      $composableBuilder(column: $table.iconKey, builder: (column) => column);

  GeneratedColumn<String> get colorKey =>
      $composableBuilder(column: $table.colorKey, builder: (column) => column);

  GeneratedColumn<int> get targetAmountMinor => $composableBuilder(
    column: $table.targetAmountMinor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get currency =>
      $composableBuilder(column: $table.currency, builder: (column) => column);

  GeneratedColumn<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> savingsJarEntriesRefs<T extends Object>(
    Expression<T> Function($$SavingsJarEntriesTableAnnotationComposer a) f,
  ) {
    final $$SavingsJarEntriesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.savingsJarEntries,
          getReferencedColumn: (t) => t.jarId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$SavingsJarEntriesTableAnnotationComposer(
                $db: $db,
                $table: $db.savingsJarEntries,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$SavingsJarsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SavingsJarsTable,
          SavingsJarRow,
          $$SavingsJarsTableFilterComposer,
          $$SavingsJarsTableOrderingComposer,
          $$SavingsJarsTableAnnotationComposer,
          $$SavingsJarsTableCreateCompanionBuilder,
          $$SavingsJarsTableUpdateCompanionBuilder,
          (SavingsJarRow, $$SavingsJarsTableReferences),
          SavingsJarRow,
          PrefetchHooks Function({bool savingsJarEntriesRefs})
        > {
  $$SavingsJarsTableTableManager(_$AppDatabase db, $SavingsJarsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SavingsJarsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SavingsJarsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SavingsJarsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> iconKey = const Value.absent(),
                Value<String> colorKey = const Value.absent(),
                Value<int?> targetAmountMinor = const Value.absent(),
                Value<String> currency = const Value.absent(),
                Value<bool> archived = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SavingsJarsCompanion(
                id: id,
                name: name,
                iconKey: iconKey,
                colorKey: colorKey,
                targetAmountMinor: targetAmountMinor,
                currency: currency,
                archived: archived,
                sortOrder: sortOrder,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String> iconKey = const Value.absent(),
                Value<String> colorKey = const Value.absent(),
                Value<int?> targetAmountMinor = const Value.absent(),
                Value<String> currency = const Value.absent(),
                Value<bool> archived = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => SavingsJarsCompanion.insert(
                id: id,
                name: name,
                iconKey: iconKey,
                colorKey: colorKey,
                targetAmountMinor: targetAmountMinor,
                currency: currency,
                archived: archived,
                sortOrder: sortOrder,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SavingsJarsTable, SavingsJarRow>(table),
                  $$SavingsJarsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({savingsJarEntriesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (savingsJarEntriesRefs) db.savingsJarEntries,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (savingsJarEntriesRefs)
                    await $_getPrefetchedDataByColumns<
                      SavingsJarRow,
                      $SavingsJarsTable,
                      SavingsJarEntryRow,
                      $SavingsJarEntriesTable
                    >(
                      currentTable: table,
                      referencedTable: $$SavingsJarsTableReferences
                          ._savingsJarEntriesRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$SavingsJarsTableReferences(
                            db,
                            table,
                            p0,
                          ).savingsJarEntriesRefs,
                      currentColumn: 'id',
                      referencedColumn: 'jar_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$SavingsJarsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SavingsJarsTable,
      SavingsJarRow,
      $$SavingsJarsTableFilterComposer,
      $$SavingsJarsTableOrderingComposer,
      $$SavingsJarsTableAnnotationComposer,
      $$SavingsJarsTableCreateCompanionBuilder,
      $$SavingsJarsTableUpdateCompanionBuilder,
      (SavingsJarRow, $$SavingsJarsTableReferences),
      SavingsJarRow,
      PrefetchHooks Function({bool savingsJarEntriesRefs})
    >;
typedef $$SavingsJarEntriesTableCreateCompanionBuilder =
    SavingsJarEntriesCompanion Function({
      required String id,
      required String jarId,
      required String kind,
      required int amountMinor,
      required String currency,
      required int occurredAt,
      Value<String> title,
      Value<String> notes,
      Value<String?> linkedLedgerTxId,
      Value<String?> importBatchId,
      Value<String?> externalTxId,
      Value<String?> importFingerprint,
      required int createdAt,
      Value<int> rowid,
    });
typedef $$SavingsJarEntriesTableUpdateCompanionBuilder =
    SavingsJarEntriesCompanion Function({
      Value<String> id,
      Value<String> jarId,
      Value<String> kind,
      Value<int> amountMinor,
      Value<String> currency,
      Value<int> occurredAt,
      Value<String> title,
      Value<String> notes,
      Value<String?> linkedLedgerTxId,
      Value<String?> importBatchId,
      Value<String?> externalTxId,
      Value<String?> importFingerprint,
      Value<int> createdAt,
      Value<int> rowid,
    });

final class $$SavingsJarEntriesTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $SavingsJarEntriesTable,
          SavingsJarEntryRow
        > {
  $$SavingsJarEntriesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $SavingsJarsTable _jarIdTable(_$AppDatabase db) => db.savingsJars
      .createAlias('savings_jar_entries__jar_id__savings_jars__id');

  $$SavingsJarsTableProcessedTableManager get jarId {
    final $_column = $_itemColumn<String>('jar_id')!;

    final manager = $$SavingsJarsTableTableManager(
      $_db,
      $_db.savingsJars,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_jarIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$SavingsJarEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $SavingsJarEntriesTable> {
  $$SavingsJarEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get linkedLedgerTxId => $composableBuilder(
    column: $table.linkedLedgerTxId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get importBatchId => $composableBuilder(
    column: $table.importBatchId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get externalTxId => $composableBuilder(
    column: $table.externalTxId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get importFingerprint => $composableBuilder(
    column: $table.importFingerprint,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$SavingsJarsTableFilterComposer get jarId {
    final $$SavingsJarsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.jarId,
      referencedTable: $db.savingsJars,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SavingsJarsTableFilterComposer(
            $db: $db,
            $table: $db.savingsJars,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SavingsJarEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $SavingsJarEntriesTable> {
  $$SavingsJarEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get linkedLedgerTxId => $composableBuilder(
    column: $table.linkedLedgerTxId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get importBatchId => $composableBuilder(
    column: $table.importBatchId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get externalTxId => $composableBuilder(
    column: $table.externalTxId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get importFingerprint => $composableBuilder(
    column: $table.importFingerprint,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$SavingsJarsTableOrderingComposer get jarId {
    final $$SavingsJarsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.jarId,
      referencedTable: $db.savingsJars,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SavingsJarsTableOrderingComposer(
            $db: $db,
            $table: $db.savingsJars,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SavingsJarEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $SavingsJarEntriesTable> {
  $$SavingsJarEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get currency =>
      $composableBuilder(column: $table.currency, builder: (column) => column);

  GeneratedColumn<int> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get linkedLedgerTxId => $composableBuilder(
    column: $table.linkedLedgerTxId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get importBatchId => $composableBuilder(
    column: $table.importBatchId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get externalTxId => $composableBuilder(
    column: $table.externalTxId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get importFingerprint => $composableBuilder(
    column: $table.importFingerprint,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$SavingsJarsTableAnnotationComposer get jarId {
    final $$SavingsJarsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.jarId,
      referencedTable: $db.savingsJars,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SavingsJarsTableAnnotationComposer(
            $db: $db,
            $table: $db.savingsJars,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SavingsJarEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SavingsJarEntriesTable,
          SavingsJarEntryRow,
          $$SavingsJarEntriesTableFilterComposer,
          $$SavingsJarEntriesTableOrderingComposer,
          $$SavingsJarEntriesTableAnnotationComposer,
          $$SavingsJarEntriesTableCreateCompanionBuilder,
          $$SavingsJarEntriesTableUpdateCompanionBuilder,
          (SavingsJarEntryRow, $$SavingsJarEntriesTableReferences),
          SavingsJarEntryRow,
          PrefetchHooks Function({bool jarId})
        > {
  $$SavingsJarEntriesTableTableManager(
    _$AppDatabase db,
    $SavingsJarEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SavingsJarEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SavingsJarEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SavingsJarEntriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> jarId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<int> amountMinor = const Value.absent(),
                Value<String> currency = const Value.absent(),
                Value<int> occurredAt = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<String?> linkedLedgerTxId = const Value.absent(),
                Value<String?> importBatchId = const Value.absent(),
                Value<String?> externalTxId = const Value.absent(),
                Value<String?> importFingerprint = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SavingsJarEntriesCompanion(
                id: id,
                jarId: jarId,
                kind: kind,
                amountMinor: amountMinor,
                currency: currency,
                occurredAt: occurredAt,
                title: title,
                notes: notes,
                linkedLedgerTxId: linkedLedgerTxId,
                importBatchId: importBatchId,
                externalTxId: externalTxId,
                importFingerprint: importFingerprint,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String jarId,
                required String kind,
                required int amountMinor,
                required String currency,
                required int occurredAt,
                Value<String> title = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<String?> linkedLedgerTxId = const Value.absent(),
                Value<String?> importBatchId = const Value.absent(),
                Value<String?> externalTxId = const Value.absent(),
                Value<String?> importFingerprint = const Value.absent(),
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => SavingsJarEntriesCompanion.insert(
                id: id,
                jarId: jarId,
                kind: kind,
                amountMinor: amountMinor,
                currency: currency,
                occurredAt: occurredAt,
                title: title,
                notes: notes,
                linkedLedgerTxId: linkedLedgerTxId,
                importBatchId: importBatchId,
                externalTxId: externalTxId,
                importFingerprint: importFingerprint,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SavingsJarEntriesTable, SavingsJarEntryRow>(
                    table,
                  ),
                  $$SavingsJarEntriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({jarId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (jarId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.jarId,
                        referencedTable: $$SavingsJarEntriesTableReferences
                            ._jarIdTable(db),
                        referencedColumn: $$SavingsJarEntriesTableReferences
                            ._jarIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$SavingsJarEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SavingsJarEntriesTable,
      SavingsJarEntryRow,
      $$SavingsJarEntriesTableFilterComposer,
      $$SavingsJarEntriesTableOrderingComposer,
      $$SavingsJarEntriesTableAnnotationComposer,
      $$SavingsJarEntriesTableCreateCompanionBuilder,
      $$SavingsJarEntriesTableUpdateCompanionBuilder,
      (SavingsJarEntryRow, $$SavingsJarEntriesTableReferences),
      SavingsJarEntryRow,
      PrefetchHooks Function({bool jarId})
    >;
typedef $$CustomSubCategoriesTableCreateCompanionBuilder =
    CustomSubCategoriesCompanion Function({
      required String id,
      required LedgerCategory category,
      required String name,
      Value<int> sortOrder,
      required int createdAt,
      Value<int> rowid,
    });
typedef $$CustomSubCategoriesTableUpdateCompanionBuilder =
    CustomSubCategoriesCompanion Function({
      Value<String> id,
      Value<LedgerCategory> category,
      Value<String> name,
      Value<int> sortOrder,
      Value<int> createdAt,
      Value<int> rowid,
    });

class $$CustomSubCategoriesTableFilterComposer
    extends Composer<_$AppDatabase, $CustomSubCategoriesTable> {
  $$CustomSubCategoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<LedgerCategory, LedgerCategory, String>
  get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CustomSubCategoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $CustomSubCategoriesTable> {
  $$CustomSubCategoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CustomSubCategoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CustomSubCategoriesTable> {
  $$CustomSubCategoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<LedgerCategory, String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$CustomSubCategoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CustomSubCategoriesTable,
          CustomSubCategoryRow,
          $$CustomSubCategoriesTableFilterComposer,
          $$CustomSubCategoriesTableOrderingComposer,
          $$CustomSubCategoriesTableAnnotationComposer,
          $$CustomSubCategoriesTableCreateCompanionBuilder,
          $$CustomSubCategoriesTableUpdateCompanionBuilder,
          (
            CustomSubCategoryRow,
            BaseReferences<
              _$AppDatabase,
              $CustomSubCategoriesTable,
              CustomSubCategoryRow
            >,
          ),
          CustomSubCategoryRow,
          PrefetchHooks Function()
        > {
  $$CustomSubCategoriesTableTableManager(
    _$AppDatabase db,
    $CustomSubCategoriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CustomSubCategoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CustomSubCategoriesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$CustomSubCategoriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<LedgerCategory> category = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CustomSubCategoriesCompanion(
                id: id,
                category: category,
                name: name,
                sortOrder: sortOrder,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required LedgerCategory category,
                required String name,
                Value<int> sortOrder = const Value.absent(),
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => CustomSubCategoriesCompanion.insert(
                id: id,
                category: category,
                name: name,
                sortOrder: sortOrder,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CustomSubCategoriesTable, CustomSubCategoryRow>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $CustomSubCategoriesTable,
                    CustomSubCategoryRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CustomSubCategoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CustomSubCategoriesTable,
      CustomSubCategoryRow,
      $$CustomSubCategoriesTableFilterComposer,
      $$CustomSubCategoriesTableOrderingComposer,
      $$CustomSubCategoriesTableAnnotationComposer,
      $$CustomSubCategoriesTableCreateCompanionBuilder,
      $$CustomSubCategoriesTableUpdateCompanionBuilder,
      (
        CustomSubCategoryRow,
        BaseReferences<
          _$AppDatabase,
          $CustomSubCategoriesTable,
          CustomSubCategoryRow
        >,
      ),
      CustomSubCategoryRow,
      PrefetchHooks Function()
    >;
typedef $$SettlementRecordsTableCreateCompanionBuilder =
    SettlementRecordsCompanion Function({
      required String id,
      required SettlementKind kind,
      Value<SettlementStatus> status,
      required String title,
      Value<String> counterparty,
      required int amountMinor,
      Value<int> settledAmountMinor,
      required String currency,
      required int occurredAt,
      Value<int?> dueAt,
      Value<int?> settledAt,
      Value<String> notes,
      Value<String?> linkedProjectId,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$SettlementRecordsTableUpdateCompanionBuilder =
    SettlementRecordsCompanion Function({
      Value<String> id,
      Value<SettlementKind> kind,
      Value<SettlementStatus> status,
      Value<String> title,
      Value<String> counterparty,
      Value<int> amountMinor,
      Value<int> settledAmountMinor,
      Value<String> currency,
      Value<int> occurredAt,
      Value<int?> dueAt,
      Value<int?> settledAt,
      Value<String> notes,
      Value<String?> linkedProjectId,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

final class $$SettlementRecordsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $SettlementRecordsTable,
          SettlementRecordRow
        > {
  $$SettlementRecordsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ReimbursementProjectsTable _linkedProjectIdTable(_$AppDatabase db) =>
      db.reimbursementProjects.createAlias(
        'settlement_records__linked_project_id__reimbursement_projects__id',
      );

  $$ReimbursementProjectsTableProcessedTableManager? get linkedProjectId {
    final $_column = $_itemColumn<String>('linked_project_id');
    if ($_column == null) return null;
    final manager = $$ReimbursementProjectsTableTableManager(
      $_db,
      $_db.reimbursementProjects,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_linkedProjectIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<
    $SettlementPaymentsTable,
    List<SettlementPaymentRow>
  >
  _settlementPaymentsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.settlementPayments,
        aliasName: 'settlement_records__id__settlement_payments__settlement_id',
      );

  $$SettlementPaymentsTableProcessedTableManager get settlementPaymentsRefs {
    final manager = $$SettlementPaymentsTableTableManager(
      $_db,
      $_db.settlementPayments,
    ).filter((f) => f.settlementId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _settlementPaymentsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SettlementRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $SettlementRecordsTable> {
  $$SettlementRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<SettlementKind, SettlementKind, String>
  get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnWithTypeConverterFilters<SettlementStatus, SettlementStatus, String>
  get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get counterparty => $composableBuilder(
    column: $table.counterparty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get settledAmountMinor => $composableBuilder(
    column: $table.settledAmountMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dueAt => $composableBuilder(
    column: $table.dueAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get settledAt => $composableBuilder(
    column: $table.settledAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$ReimbursementProjectsTableFilterComposer get linkedProjectId {
    final $$ReimbursementProjectsTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.linkedProjectId,
          referencedTable: $db.reimbursementProjects,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ReimbursementProjectsTableFilterComposer(
                $db: $db,
                $table: $db.reimbursementProjects,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  Expression<bool> settlementPaymentsRefs(
    Expression<bool> Function($$SettlementPaymentsTableFilterComposer f) f,
  ) {
    final $$SettlementPaymentsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.settlementPayments,
      getReferencedColumn: (t) => t.settlementId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SettlementPaymentsTableFilterComposer(
            $db: $db,
            $table: $db.settlementPayments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SettlementRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $SettlementRecordsTable> {
  $$SettlementRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get counterparty => $composableBuilder(
    column: $table.counterparty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get settledAmountMinor => $composableBuilder(
    column: $table.settledAmountMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dueAt => $composableBuilder(
    column: $table.dueAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get settledAt => $composableBuilder(
    column: $table.settledAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$ReimbursementProjectsTableOrderingComposer get linkedProjectId {
    final $$ReimbursementProjectsTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.linkedProjectId,
          referencedTable: $db.reimbursementProjects,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ReimbursementProjectsTableOrderingComposer(
                $db: $db,
                $table: $db.reimbursementProjects,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$SettlementRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SettlementRecordsTable> {
  $$SettlementRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<SettlementKind, String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumnWithTypeConverter<SettlementStatus, String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get counterparty => $composableBuilder(
    column: $table.counterparty,
    builder: (column) => column,
  );

  GeneratedColumn<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => column,
  );

  GeneratedColumn<int> get settledAmountMinor => $composableBuilder(
    column: $table.settledAmountMinor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get currency =>
      $composableBuilder(column: $table.currency, builder: (column) => column);

  GeneratedColumn<int> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dueAt =>
      $composableBuilder(column: $table.dueAt, builder: (column) => column);

  GeneratedColumn<int> get settledAt =>
      $composableBuilder(column: $table.settledAt, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$ReimbursementProjectsTableAnnotationComposer get linkedProjectId {
    final $$ReimbursementProjectsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.linkedProjectId,
          referencedTable: $db.reimbursementProjects,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ReimbursementProjectsTableAnnotationComposer(
                $db: $db,
                $table: $db.reimbursementProjects,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  Expression<T> settlementPaymentsRefs<T extends Object>(
    Expression<T> Function($$SettlementPaymentsTableAnnotationComposer a) f,
  ) {
    final $$SettlementPaymentsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.settlementPayments,
          getReferencedColumn: (t) => t.settlementId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$SettlementPaymentsTableAnnotationComposer(
                $db: $db,
                $table: $db.settlementPayments,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$SettlementRecordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SettlementRecordsTable,
          SettlementRecordRow,
          $$SettlementRecordsTableFilterComposer,
          $$SettlementRecordsTableOrderingComposer,
          $$SettlementRecordsTableAnnotationComposer,
          $$SettlementRecordsTableCreateCompanionBuilder,
          $$SettlementRecordsTableUpdateCompanionBuilder,
          (SettlementRecordRow, $$SettlementRecordsTableReferences),
          SettlementRecordRow,
          PrefetchHooks Function({
            bool linkedProjectId,
            bool settlementPaymentsRefs,
          })
        > {
  $$SettlementRecordsTableTableManager(
    _$AppDatabase db,
    $SettlementRecordsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SettlementRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SettlementRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SettlementRecordsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<SettlementKind> kind = const Value.absent(),
                Value<SettlementStatus> status = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> counterparty = const Value.absent(),
                Value<int> amountMinor = const Value.absent(),
                Value<int> settledAmountMinor = const Value.absent(),
                Value<String> currency = const Value.absent(),
                Value<int> occurredAt = const Value.absent(),
                Value<int?> dueAt = const Value.absent(),
                Value<int?> settledAt = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<String?> linkedProjectId = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SettlementRecordsCompanion(
                id: id,
                kind: kind,
                status: status,
                title: title,
                counterparty: counterparty,
                amountMinor: amountMinor,
                settledAmountMinor: settledAmountMinor,
                currency: currency,
                occurredAt: occurredAt,
                dueAt: dueAt,
                settledAt: settledAt,
                notes: notes,
                linkedProjectId: linkedProjectId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required SettlementKind kind,
                Value<SettlementStatus> status = const Value.absent(),
                required String title,
                Value<String> counterparty = const Value.absent(),
                required int amountMinor,
                Value<int> settledAmountMinor = const Value.absent(),
                required String currency,
                required int occurredAt,
                Value<int?> dueAt = const Value.absent(),
                Value<int?> settledAt = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<String?> linkedProjectId = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => SettlementRecordsCompanion.insert(
                id: id,
                kind: kind,
                status: status,
                title: title,
                counterparty: counterparty,
                amountMinor: amountMinor,
                settledAmountMinor: settledAmountMinor,
                currency: currency,
                occurredAt: occurredAt,
                dueAt: dueAt,
                settledAt: settledAt,
                notes: notes,
                linkedProjectId: linkedProjectId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SettlementRecordsTable, SettlementRecordRow>(
                    table,
                  ),
                  $$SettlementRecordsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({linkedProjectId = false, settlementPaymentsRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (settlementPaymentsRefs) db.settlementPayments,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (linkedProjectId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.linkedProjectId,
                            referencedTable: $$SettlementRecordsTableReferences
                                ._linkedProjectIdTable(db),
                            referencedColumn: $$SettlementRecordsTableReferences
                                ._linkedProjectIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (settlementPaymentsRefs)
                        await $_getPrefetchedDataByColumns<
                          SettlementRecordRow,
                          $SettlementRecordsTable,
                          SettlementPaymentRow,
                          $SettlementPaymentsTable
                        >(
                          currentTable: table,
                          referencedTable: $$SettlementRecordsTableReferences
                              ._settlementPaymentsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SettlementRecordsTableReferences(
                                db,
                                table,
                                p0,
                              ).settlementPaymentsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'settlement_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$SettlementRecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SettlementRecordsTable,
      SettlementRecordRow,
      $$SettlementRecordsTableFilterComposer,
      $$SettlementRecordsTableOrderingComposer,
      $$SettlementRecordsTableAnnotationComposer,
      $$SettlementRecordsTableCreateCompanionBuilder,
      $$SettlementRecordsTableUpdateCompanionBuilder,
      (SettlementRecordRow, $$SettlementRecordsTableReferences),
      SettlementRecordRow,
      PrefetchHooks Function({
        bool linkedProjectId,
        bool settlementPaymentsRefs,
      })
    >;
typedef $$SettlementPaymentsTableCreateCompanionBuilder =
    SettlementPaymentsCompanion Function({
      required String id,
      required String settlementId,
      required int amountMinor,
      required int occurredAt,
      Value<String> notes,
      required int createdAt,
      Value<int> rowid,
    });
typedef $$SettlementPaymentsTableUpdateCompanionBuilder =
    SettlementPaymentsCompanion Function({
      Value<String> id,
      Value<String> settlementId,
      Value<int> amountMinor,
      Value<int> occurredAt,
      Value<String> notes,
      Value<int> createdAt,
      Value<int> rowid,
    });

final class $$SettlementPaymentsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $SettlementPaymentsTable,
          SettlementPaymentRow
        > {
  $$SettlementPaymentsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $SettlementRecordsTable _settlementIdTable(_$AppDatabase db) =>
      db.settlementRecords.createAlias(
        'settlement_payments__settlement_id__settlement_records__id',
      );

  $$SettlementRecordsTableProcessedTableManager get settlementId {
    final $_column = $_itemColumn<String>('settlement_id')!;

    final manager = $$SettlementRecordsTableTableManager(
      $_db,
      $_db.settlementRecords,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_settlementIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$SettlementPaymentsTableFilterComposer
    extends Composer<_$AppDatabase, $SettlementPaymentsTable> {
  $$SettlementPaymentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$SettlementRecordsTableFilterComposer get settlementId {
    final $$SettlementRecordsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.settlementId,
      referencedTable: $db.settlementRecords,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SettlementRecordsTableFilterComposer(
            $db: $db,
            $table: $db.settlementRecords,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SettlementPaymentsTableOrderingComposer
    extends Composer<_$AppDatabase, $SettlementPaymentsTable> {
  $$SettlementPaymentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$SettlementRecordsTableOrderingComposer get settlementId {
    final $$SettlementRecordsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.settlementId,
      referencedTable: $db.settlementRecords,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SettlementRecordsTableOrderingComposer(
            $db: $db,
            $table: $db.settlementRecords,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SettlementPaymentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SettlementPaymentsTable> {
  $$SettlementPaymentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => column,
  );

  GeneratedColumn<int> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$SettlementRecordsTableAnnotationComposer get settlementId {
    final $$SettlementRecordsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.settlementId,
          referencedTable: $db.settlementRecords,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$SettlementRecordsTableAnnotationComposer(
                $db: $db,
                $table: $db.settlementRecords,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$SettlementPaymentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SettlementPaymentsTable,
          SettlementPaymentRow,
          $$SettlementPaymentsTableFilterComposer,
          $$SettlementPaymentsTableOrderingComposer,
          $$SettlementPaymentsTableAnnotationComposer,
          $$SettlementPaymentsTableCreateCompanionBuilder,
          $$SettlementPaymentsTableUpdateCompanionBuilder,
          (SettlementPaymentRow, $$SettlementPaymentsTableReferences),
          SettlementPaymentRow,
          PrefetchHooks Function({bool settlementId})
        > {
  $$SettlementPaymentsTableTableManager(
    _$AppDatabase db,
    $SettlementPaymentsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SettlementPaymentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SettlementPaymentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SettlementPaymentsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> settlementId = const Value.absent(),
                Value<int> amountMinor = const Value.absent(),
                Value<int> occurredAt = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SettlementPaymentsCompanion(
                id: id,
                settlementId: settlementId,
                amountMinor: amountMinor,
                occurredAt: occurredAt,
                notes: notes,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String settlementId,
                required int amountMinor,
                required int occurredAt,
                Value<String> notes = const Value.absent(),
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => SettlementPaymentsCompanion.insert(
                id: id,
                settlementId: settlementId,
                amountMinor: amountMinor,
                occurredAt: occurredAt,
                notes: notes,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SettlementPaymentsTable, SettlementPaymentRow>(
                    table,
                  ),
                  $$SettlementPaymentsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({settlementId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (settlementId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.settlementId,
                        referencedTable: $$SettlementPaymentsTableReferences
                            ._settlementIdTable(db),
                        referencedColumn: $$SettlementPaymentsTableReferences
                            ._settlementIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$SettlementPaymentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SettlementPaymentsTable,
      SettlementPaymentRow,
      $$SettlementPaymentsTableFilterComposer,
      $$SettlementPaymentsTableOrderingComposer,
      $$SettlementPaymentsTableAnnotationComposer,
      $$SettlementPaymentsTableCreateCompanionBuilder,
      $$SettlementPaymentsTableUpdateCompanionBuilder,
      (SettlementPaymentRow, $$SettlementPaymentsTableReferences),
      SettlementPaymentRow,
      PrefetchHooks Function({bool settlementId})
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ReimbursementProjectsTableTableManager get reimbursementProjects =>
      $$ReimbursementProjectsTableTableManager(_db, _db.reimbursementProjects);
  $$ExpenseItemsTableTableManager get expenseItems =>
      $$ExpenseItemsTableTableManager(_db, _db.expenseItems);
  $$AttachmentFilesTableTableManager get attachmentFiles =>
      $$AttachmentFilesTableTableManager(_db, _db.attachmentFiles);
  $$SubscriptionsTableTableManager get subscriptions =>
      $$SubscriptionsTableTableManager(_db, _db.subscriptions);
  $$ReminderLogsTableTableManager get reminderLogs =>
      $$ReminderLogsTableTableManager(_db, _db.reminderLogs);
  $$ExchangeRatesTableTableManager get exchangeRates =>
      $$ExchangeRatesTableTableManager(_db, _db.exchangeRates);
  $$ImportBatchesTableTableManager get importBatches =>
      $$ImportBatchesTableTableManager(_db, _db.importBatches);
  $$LedgerTransactionsTableTableManager get ledgerTransactions =>
      $$LedgerTransactionsTableTableManager(_db, _db.ledgerTransactions);
  $$MonthlyBudgetsTableTableManager get monthlyBudgets =>
      $$MonthlyBudgetsTableTableManager(_db, _db.monthlyBudgets);
  $$SavingsJarsTableTableManager get savingsJars =>
      $$SavingsJarsTableTableManager(_db, _db.savingsJars);
  $$SavingsJarEntriesTableTableManager get savingsJarEntries =>
      $$SavingsJarEntriesTableTableManager(_db, _db.savingsJarEntries);
  $$CustomSubCategoriesTableTableManager get customSubCategories =>
      $$CustomSubCategoriesTableTableManager(_db, _db.customSubCategories);
  $$SettlementRecordsTableTableManager get settlementRecords =>
      $$SettlementRecordsTableTableManager(_db, _db.settlementRecords);
  $$SettlementPaymentsTableTableManager get settlementPayments =>
      $$SettlementPaymentsTableTableManager(_db, _db.settlementPayments);
}
