// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $JobsTable extends Jobs with TableInfo<$JobsTable, StoredJob> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $JobsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _excerptMeta = const VerificationMeta(
    'excerpt',
  );
  @override
  late final GeneratedColumn<String> excerpt = GeneratedColumn<String>(
    'excerpt',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoriesMeta = const VerificationMeta(
    'categories',
  );
  @override
  late final GeneratedColumn<String> categories = GeneratedColumn<String>(
    'categories',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<int> sourceId = GeneratedColumn<int>(
    'source_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _postedAtMeta = const VerificationMeta(
    'postedAt',
  );
  @override
  late final GeneratedColumn<DateTime> postedAt = GeneratedColumn<DateTime>(
    'posted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deadlineMeta = const VerificationMeta(
    'deadline',
  );
  @override
  late final GeneratedColumn<DateTime> deadline = GeneratedColumn<DateTime>(
    'deadline',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _firstSeenAtMeta = const VerificationMeta(
    'firstSeenAt',
  );
  @override
  late final GeneratedColumn<DateTime> firstSeenAt = GeneratedColumn<DateTime>(
    'first_seen_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _matchedTermsMeta = const VerificationMeta(
    'matchedTerms',
  );
  @override
  late final GeneratedColumn<String> matchedTerms = GeneratedColumn<String>(
    'matched_terms',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scoreMeta = const VerificationMeta('score');
  @override
  late final GeneratedColumn<int> score = GeneratedColumn<int>(
    'score',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isMatchMeta = const VerificationMeta(
    'isMatch',
  );
  @override
  late final GeneratedColumn<bool> isMatch = GeneratedColumn<bool>(
    'is_match',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_match" IN (0, 1))',
    ),
  );
  static const VerificationMeta _isReadMeta = const VerificationMeta('isRead');
  @override
  late final GeneratedColumn<bool> isRead = GeneratedColumn<bool>(
    'is_read',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_read" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isSavedMeta = const VerificationMeta(
    'isSaved',
  );
  @override
  late final GeneratedColumn<bool> isSaved = GeneratedColumn<bool>(
    'is_saved',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_saved" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isDismissedMeta = const VerificationMeta(
    'isDismissed',
  );
  @override
  late final GeneratedColumn<bool> isDismissed = GeneratedColumn<bool>(
    'is_dismissed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_dismissed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _notifiedMeta = const VerificationMeta(
    'notified',
  );
  @override
  late final GeneratedColumn<bool> notified = GeneratedColumn<bool>(
    'notified',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("notified" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _bodyCacheMeta = const VerificationMeta(
    'bodyCache',
  );
  @override
  late final GeneratedColumn<String> bodyCache = GeneratedColumn<String>(
    'body_cache',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _applyLinksMeta = const VerificationMeta(
    'applyLinks',
  );
  @override
  late final GeneratedColumn<String> applyLinks = GeneratedColumn<String>(
    'apply_links',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    url,
    title,
    excerpt,
    categories,
    sourceId,
    postedAt,
    deadline,
    firstSeenAt,
    matchedTerms,
    score,
    isMatch,
    isRead,
    isSaved,
    isDismissed,
    notified,
    bodyCache,
    applyLinks,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'jobs';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredJob> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    } else if (isInserting) {
      context.missing(_urlMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('excerpt')) {
      context.handle(
        _excerptMeta,
        excerpt.isAcceptableOrUnknown(data['excerpt']!, _excerptMeta),
      );
    } else if (isInserting) {
      context.missing(_excerptMeta);
    }
    if (data.containsKey('categories')) {
      context.handle(
        _categoriesMeta,
        categories.isAcceptableOrUnknown(data['categories']!, _categoriesMeta),
      );
    } else if (isInserting) {
      context.missing(_categoriesMeta);
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    }
    if (data.containsKey('posted_at')) {
      context.handle(
        _postedAtMeta,
        postedAt.isAcceptableOrUnknown(data['posted_at']!, _postedAtMeta),
      );
    }
    if (data.containsKey('deadline')) {
      context.handle(
        _deadlineMeta,
        deadline.isAcceptableOrUnknown(data['deadline']!, _deadlineMeta),
      );
    }
    if (data.containsKey('first_seen_at')) {
      context.handle(
        _firstSeenAtMeta,
        firstSeenAt.isAcceptableOrUnknown(
          data['first_seen_at']!,
          _firstSeenAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_firstSeenAtMeta);
    }
    if (data.containsKey('matched_terms')) {
      context.handle(
        _matchedTermsMeta,
        matchedTerms.isAcceptableOrUnknown(
          data['matched_terms']!,
          _matchedTermsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_matchedTermsMeta);
    }
    if (data.containsKey('score')) {
      context.handle(
        _scoreMeta,
        score.isAcceptableOrUnknown(data['score']!, _scoreMeta),
      );
    } else if (isInserting) {
      context.missing(_scoreMeta);
    }
    if (data.containsKey('is_match')) {
      context.handle(
        _isMatchMeta,
        isMatch.isAcceptableOrUnknown(data['is_match']!, _isMatchMeta),
      );
    } else if (isInserting) {
      context.missing(_isMatchMeta);
    }
    if (data.containsKey('is_read')) {
      context.handle(
        _isReadMeta,
        isRead.isAcceptableOrUnknown(data['is_read']!, _isReadMeta),
      );
    }
    if (data.containsKey('is_saved')) {
      context.handle(
        _isSavedMeta,
        isSaved.isAcceptableOrUnknown(data['is_saved']!, _isSavedMeta),
      );
    }
    if (data.containsKey('is_dismissed')) {
      context.handle(
        _isDismissedMeta,
        isDismissed.isAcceptableOrUnknown(
          data['is_dismissed']!,
          _isDismissedMeta,
        ),
      );
    }
    if (data.containsKey('notified')) {
      context.handle(
        _notifiedMeta,
        notified.isAcceptableOrUnknown(data['notified']!, _notifiedMeta),
      );
    }
    if (data.containsKey('body_cache')) {
      context.handle(
        _bodyCacheMeta,
        bodyCache.isAcceptableOrUnknown(data['body_cache']!, _bodyCacheMeta),
      );
    }
    if (data.containsKey('apply_links')) {
      context.handle(
        _applyLinksMeta,
        applyLinks.isAcceptableOrUnknown(data['apply_links']!, _applyLinksMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StoredJob map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredJob(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      excerpt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}excerpt'],
      )!,
      categories: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}categories'],
      )!,
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}source_id'],
      ),
      postedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}posted_at'],
      ),
      deadline: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deadline'],
      ),
      firstSeenAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}first_seen_at'],
      )!,
      matchedTerms: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}matched_terms'],
      )!,
      score: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}score'],
      )!,
      isMatch: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_match'],
      )!,
      isRead: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_read'],
      )!,
      isSaved: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_saved'],
      )!,
      isDismissed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_dismissed'],
      )!,
      notified: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}notified'],
      )!,
      bodyCache: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body_cache'],
      ),
      applyLinks: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}apply_links'],
      ),
    );
  }

  @override
  $JobsTable createAlias(String alias) {
    return $JobsTable(attachedDatabase, alias);
  }
}

class StoredJob extends DataClass implements Insertable<StoredJob> {
  final int id;
  final String url;
  final String title;
  final String excerpt;
  final String categories;
  final int? sourceId;
  final DateTime? postedAt;
  final DateTime? deadline;
  final DateTime firstSeenAt;
  final String matchedTerms;
  final int score;
  final bool isMatch;
  final bool isRead;
  final bool isSaved;
  final bool isDismissed;
  final bool notified;
  final String? bodyCache;
  final String? applyLinks;
  const StoredJob({
    required this.id,
    required this.url,
    required this.title,
    required this.excerpt,
    required this.categories,
    this.sourceId,
    this.postedAt,
    this.deadline,
    required this.firstSeenAt,
    required this.matchedTerms,
    required this.score,
    required this.isMatch,
    required this.isRead,
    required this.isSaved,
    required this.isDismissed,
    required this.notified,
    this.bodyCache,
    this.applyLinks,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['url'] = Variable<String>(url);
    map['title'] = Variable<String>(title);
    map['excerpt'] = Variable<String>(excerpt);
    map['categories'] = Variable<String>(categories);
    if (!nullToAbsent || sourceId != null) {
      map['source_id'] = Variable<int>(sourceId);
    }
    if (!nullToAbsent || postedAt != null) {
      map['posted_at'] = Variable<DateTime>(postedAt);
    }
    if (!nullToAbsent || deadline != null) {
      map['deadline'] = Variable<DateTime>(deadline);
    }
    map['first_seen_at'] = Variable<DateTime>(firstSeenAt);
    map['matched_terms'] = Variable<String>(matchedTerms);
    map['score'] = Variable<int>(score);
    map['is_match'] = Variable<bool>(isMatch);
    map['is_read'] = Variable<bool>(isRead);
    map['is_saved'] = Variable<bool>(isSaved);
    map['is_dismissed'] = Variable<bool>(isDismissed);
    map['notified'] = Variable<bool>(notified);
    if (!nullToAbsent || bodyCache != null) {
      map['body_cache'] = Variable<String>(bodyCache);
    }
    if (!nullToAbsent || applyLinks != null) {
      map['apply_links'] = Variable<String>(applyLinks);
    }
    return map;
  }

  JobsCompanion toCompanion(bool nullToAbsent) {
    return JobsCompanion(
      id: Value(id),
      url: Value(url),
      title: Value(title),
      excerpt: Value(excerpt),
      categories: Value(categories),
      sourceId: sourceId == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceId),
      postedAt: postedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(postedAt),
      deadline: deadline == null && nullToAbsent
          ? const Value.absent()
          : Value(deadline),
      firstSeenAt: Value(firstSeenAt),
      matchedTerms: Value(matchedTerms),
      score: Value(score),
      isMatch: Value(isMatch),
      isRead: Value(isRead),
      isSaved: Value(isSaved),
      isDismissed: Value(isDismissed),
      notified: Value(notified),
      bodyCache: bodyCache == null && nullToAbsent
          ? const Value.absent()
          : Value(bodyCache),
      applyLinks: applyLinks == null && nullToAbsent
          ? const Value.absent()
          : Value(applyLinks),
    );
  }

  factory StoredJob.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredJob(
      id: serializer.fromJson<int>(json['id']),
      url: serializer.fromJson<String>(json['url']),
      title: serializer.fromJson<String>(json['title']),
      excerpt: serializer.fromJson<String>(json['excerpt']),
      categories: serializer.fromJson<String>(json['categories']),
      sourceId: serializer.fromJson<int?>(json['sourceId']),
      postedAt: serializer.fromJson<DateTime?>(json['postedAt']),
      deadline: serializer.fromJson<DateTime?>(json['deadline']),
      firstSeenAt: serializer.fromJson<DateTime>(json['firstSeenAt']),
      matchedTerms: serializer.fromJson<String>(json['matchedTerms']),
      score: serializer.fromJson<int>(json['score']),
      isMatch: serializer.fromJson<bool>(json['isMatch']),
      isRead: serializer.fromJson<bool>(json['isRead']),
      isSaved: serializer.fromJson<bool>(json['isSaved']),
      isDismissed: serializer.fromJson<bool>(json['isDismissed']),
      notified: serializer.fromJson<bool>(json['notified']),
      bodyCache: serializer.fromJson<String?>(json['bodyCache']),
      applyLinks: serializer.fromJson<String?>(json['applyLinks']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'url': serializer.toJson<String>(url),
      'title': serializer.toJson<String>(title),
      'excerpt': serializer.toJson<String>(excerpt),
      'categories': serializer.toJson<String>(categories),
      'sourceId': serializer.toJson<int?>(sourceId),
      'postedAt': serializer.toJson<DateTime?>(postedAt),
      'deadline': serializer.toJson<DateTime?>(deadline),
      'firstSeenAt': serializer.toJson<DateTime>(firstSeenAt),
      'matchedTerms': serializer.toJson<String>(matchedTerms),
      'score': serializer.toJson<int>(score),
      'isMatch': serializer.toJson<bool>(isMatch),
      'isRead': serializer.toJson<bool>(isRead),
      'isSaved': serializer.toJson<bool>(isSaved),
      'isDismissed': serializer.toJson<bool>(isDismissed),
      'notified': serializer.toJson<bool>(notified),
      'bodyCache': serializer.toJson<String?>(bodyCache),
      'applyLinks': serializer.toJson<String?>(applyLinks),
    };
  }

  StoredJob copyWith({
    int? id,
    String? url,
    String? title,
    String? excerpt,
    String? categories,
    Value<int?> sourceId = const Value.absent(),
    Value<DateTime?> postedAt = const Value.absent(),
    Value<DateTime?> deadline = const Value.absent(),
    DateTime? firstSeenAt,
    String? matchedTerms,
    int? score,
    bool? isMatch,
    bool? isRead,
    bool? isSaved,
    bool? isDismissed,
    bool? notified,
    Value<String?> bodyCache = const Value.absent(),
    Value<String?> applyLinks = const Value.absent(),
  }) => StoredJob(
    id: id ?? this.id,
    url: url ?? this.url,
    title: title ?? this.title,
    excerpt: excerpt ?? this.excerpt,
    categories: categories ?? this.categories,
    sourceId: sourceId.present ? sourceId.value : this.sourceId,
    postedAt: postedAt.present ? postedAt.value : this.postedAt,
    deadline: deadline.present ? deadline.value : this.deadline,
    firstSeenAt: firstSeenAt ?? this.firstSeenAt,
    matchedTerms: matchedTerms ?? this.matchedTerms,
    score: score ?? this.score,
    isMatch: isMatch ?? this.isMatch,
    isRead: isRead ?? this.isRead,
    isSaved: isSaved ?? this.isSaved,
    isDismissed: isDismissed ?? this.isDismissed,
    notified: notified ?? this.notified,
    bodyCache: bodyCache.present ? bodyCache.value : this.bodyCache,
    applyLinks: applyLinks.present ? applyLinks.value : this.applyLinks,
  );
  StoredJob copyWithCompanion(JobsCompanion data) {
    return StoredJob(
      id: data.id.present ? data.id.value : this.id,
      url: data.url.present ? data.url.value : this.url,
      title: data.title.present ? data.title.value : this.title,
      excerpt: data.excerpt.present ? data.excerpt.value : this.excerpt,
      categories: data.categories.present
          ? data.categories.value
          : this.categories,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      postedAt: data.postedAt.present ? data.postedAt.value : this.postedAt,
      deadline: data.deadline.present ? data.deadline.value : this.deadline,
      firstSeenAt: data.firstSeenAt.present
          ? data.firstSeenAt.value
          : this.firstSeenAt,
      matchedTerms: data.matchedTerms.present
          ? data.matchedTerms.value
          : this.matchedTerms,
      score: data.score.present ? data.score.value : this.score,
      isMatch: data.isMatch.present ? data.isMatch.value : this.isMatch,
      isRead: data.isRead.present ? data.isRead.value : this.isRead,
      isSaved: data.isSaved.present ? data.isSaved.value : this.isSaved,
      isDismissed: data.isDismissed.present
          ? data.isDismissed.value
          : this.isDismissed,
      notified: data.notified.present ? data.notified.value : this.notified,
      bodyCache: data.bodyCache.present ? data.bodyCache.value : this.bodyCache,
      applyLinks: data.applyLinks.present
          ? data.applyLinks.value
          : this.applyLinks,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredJob(')
          ..write('id: $id, ')
          ..write('url: $url, ')
          ..write('title: $title, ')
          ..write('excerpt: $excerpt, ')
          ..write('categories: $categories, ')
          ..write('sourceId: $sourceId, ')
          ..write('postedAt: $postedAt, ')
          ..write('deadline: $deadline, ')
          ..write('firstSeenAt: $firstSeenAt, ')
          ..write('matchedTerms: $matchedTerms, ')
          ..write('score: $score, ')
          ..write('isMatch: $isMatch, ')
          ..write('isRead: $isRead, ')
          ..write('isSaved: $isSaved, ')
          ..write('isDismissed: $isDismissed, ')
          ..write('notified: $notified, ')
          ..write('bodyCache: $bodyCache, ')
          ..write('applyLinks: $applyLinks')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    url,
    title,
    excerpt,
    categories,
    sourceId,
    postedAt,
    deadline,
    firstSeenAt,
    matchedTerms,
    score,
    isMatch,
    isRead,
    isSaved,
    isDismissed,
    notified,
    bodyCache,
    applyLinks,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredJob &&
          other.id == this.id &&
          other.url == this.url &&
          other.title == this.title &&
          other.excerpt == this.excerpt &&
          other.categories == this.categories &&
          other.sourceId == this.sourceId &&
          other.postedAt == this.postedAt &&
          other.deadline == this.deadline &&
          other.firstSeenAt == this.firstSeenAt &&
          other.matchedTerms == this.matchedTerms &&
          other.score == this.score &&
          other.isMatch == this.isMatch &&
          other.isRead == this.isRead &&
          other.isSaved == this.isSaved &&
          other.isDismissed == this.isDismissed &&
          other.notified == this.notified &&
          other.bodyCache == this.bodyCache &&
          other.applyLinks == this.applyLinks);
}

class JobsCompanion extends UpdateCompanion<StoredJob> {
  final Value<int> id;
  final Value<String> url;
  final Value<String> title;
  final Value<String> excerpt;
  final Value<String> categories;
  final Value<int?> sourceId;
  final Value<DateTime?> postedAt;
  final Value<DateTime?> deadline;
  final Value<DateTime> firstSeenAt;
  final Value<String> matchedTerms;
  final Value<int> score;
  final Value<bool> isMatch;
  final Value<bool> isRead;
  final Value<bool> isSaved;
  final Value<bool> isDismissed;
  final Value<bool> notified;
  final Value<String?> bodyCache;
  final Value<String?> applyLinks;
  const JobsCompanion({
    this.id = const Value.absent(),
    this.url = const Value.absent(),
    this.title = const Value.absent(),
    this.excerpt = const Value.absent(),
    this.categories = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.postedAt = const Value.absent(),
    this.deadline = const Value.absent(),
    this.firstSeenAt = const Value.absent(),
    this.matchedTerms = const Value.absent(),
    this.score = const Value.absent(),
    this.isMatch = const Value.absent(),
    this.isRead = const Value.absent(),
    this.isSaved = const Value.absent(),
    this.isDismissed = const Value.absent(),
    this.notified = const Value.absent(),
    this.bodyCache = const Value.absent(),
    this.applyLinks = const Value.absent(),
  });
  JobsCompanion.insert({
    this.id = const Value.absent(),
    required String url,
    required String title,
    required String excerpt,
    required String categories,
    this.sourceId = const Value.absent(),
    this.postedAt = const Value.absent(),
    this.deadline = const Value.absent(),
    required DateTime firstSeenAt,
    required String matchedTerms,
    required int score,
    required bool isMatch,
    this.isRead = const Value.absent(),
    this.isSaved = const Value.absent(),
    this.isDismissed = const Value.absent(),
    this.notified = const Value.absent(),
    this.bodyCache = const Value.absent(),
    this.applyLinks = const Value.absent(),
  }) : url = Value(url),
       title = Value(title),
       excerpt = Value(excerpt),
       categories = Value(categories),
       firstSeenAt = Value(firstSeenAt),
       matchedTerms = Value(matchedTerms),
       score = Value(score),
       isMatch = Value(isMatch);
  static Insertable<StoredJob> custom({
    Expression<int>? id,
    Expression<String>? url,
    Expression<String>? title,
    Expression<String>? excerpt,
    Expression<String>? categories,
    Expression<int>? sourceId,
    Expression<DateTime>? postedAt,
    Expression<DateTime>? deadline,
    Expression<DateTime>? firstSeenAt,
    Expression<String>? matchedTerms,
    Expression<int>? score,
    Expression<bool>? isMatch,
    Expression<bool>? isRead,
    Expression<bool>? isSaved,
    Expression<bool>? isDismissed,
    Expression<bool>? notified,
    Expression<String>? bodyCache,
    Expression<String>? applyLinks,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (url != null) 'url': url,
      if (title != null) 'title': title,
      if (excerpt != null) 'excerpt': excerpt,
      if (categories != null) 'categories': categories,
      if (sourceId != null) 'source_id': sourceId,
      if (postedAt != null) 'posted_at': postedAt,
      if (deadline != null) 'deadline': deadline,
      if (firstSeenAt != null) 'first_seen_at': firstSeenAt,
      if (matchedTerms != null) 'matched_terms': matchedTerms,
      if (score != null) 'score': score,
      if (isMatch != null) 'is_match': isMatch,
      if (isRead != null) 'is_read': isRead,
      if (isSaved != null) 'is_saved': isSaved,
      if (isDismissed != null) 'is_dismissed': isDismissed,
      if (notified != null) 'notified': notified,
      if (bodyCache != null) 'body_cache': bodyCache,
      if (applyLinks != null) 'apply_links': applyLinks,
    });
  }

  JobsCompanion copyWith({
    Value<int>? id,
    Value<String>? url,
    Value<String>? title,
    Value<String>? excerpt,
    Value<String>? categories,
    Value<int?>? sourceId,
    Value<DateTime?>? postedAt,
    Value<DateTime?>? deadline,
    Value<DateTime>? firstSeenAt,
    Value<String>? matchedTerms,
    Value<int>? score,
    Value<bool>? isMatch,
    Value<bool>? isRead,
    Value<bool>? isSaved,
    Value<bool>? isDismissed,
    Value<bool>? notified,
    Value<String?>? bodyCache,
    Value<String?>? applyLinks,
  }) {
    return JobsCompanion(
      id: id ?? this.id,
      url: url ?? this.url,
      title: title ?? this.title,
      excerpt: excerpt ?? this.excerpt,
      categories: categories ?? this.categories,
      sourceId: sourceId ?? this.sourceId,
      postedAt: postedAt ?? this.postedAt,
      deadline: deadline ?? this.deadline,
      firstSeenAt: firstSeenAt ?? this.firstSeenAt,
      matchedTerms: matchedTerms ?? this.matchedTerms,
      score: score ?? this.score,
      isMatch: isMatch ?? this.isMatch,
      isRead: isRead ?? this.isRead,
      isSaved: isSaved ?? this.isSaved,
      isDismissed: isDismissed ?? this.isDismissed,
      notified: notified ?? this.notified,
      bodyCache: bodyCache ?? this.bodyCache,
      applyLinks: applyLinks ?? this.applyLinks,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (excerpt.present) {
      map['excerpt'] = Variable<String>(excerpt.value);
    }
    if (categories.present) {
      map['categories'] = Variable<String>(categories.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<int>(sourceId.value);
    }
    if (postedAt.present) {
      map['posted_at'] = Variable<DateTime>(postedAt.value);
    }
    if (deadline.present) {
      map['deadline'] = Variable<DateTime>(deadline.value);
    }
    if (firstSeenAt.present) {
      map['first_seen_at'] = Variable<DateTime>(firstSeenAt.value);
    }
    if (matchedTerms.present) {
      map['matched_terms'] = Variable<String>(matchedTerms.value);
    }
    if (score.present) {
      map['score'] = Variable<int>(score.value);
    }
    if (isMatch.present) {
      map['is_match'] = Variable<bool>(isMatch.value);
    }
    if (isRead.present) {
      map['is_read'] = Variable<bool>(isRead.value);
    }
    if (isSaved.present) {
      map['is_saved'] = Variable<bool>(isSaved.value);
    }
    if (isDismissed.present) {
      map['is_dismissed'] = Variable<bool>(isDismissed.value);
    }
    if (notified.present) {
      map['notified'] = Variable<bool>(notified.value);
    }
    if (bodyCache.present) {
      map['body_cache'] = Variable<String>(bodyCache.value);
    }
    if (applyLinks.present) {
      map['apply_links'] = Variable<String>(applyLinks.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('JobsCompanion(')
          ..write('id: $id, ')
          ..write('url: $url, ')
          ..write('title: $title, ')
          ..write('excerpt: $excerpt, ')
          ..write('categories: $categories, ')
          ..write('sourceId: $sourceId, ')
          ..write('postedAt: $postedAt, ')
          ..write('deadline: $deadline, ')
          ..write('firstSeenAt: $firstSeenAt, ')
          ..write('matchedTerms: $matchedTerms, ')
          ..write('score: $score, ')
          ..write('isMatch: $isMatch, ')
          ..write('isRead: $isRead, ')
          ..write('isSaved: $isSaved, ')
          ..write('isDismissed: $isDismissed, ')
          ..write('notified: $notified, ')
          ..write('bodyCache: $bodyCache, ')
          ..write('applyLinks: $applyLinks')
          ..write(')'))
        .toString();
  }
}

class $SeenUrlsTable extends SeenUrls with TableInfo<$SeenUrlsTable, SeenUrl> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SeenUrlsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _firstSeenAtMeta = const VerificationMeta(
    'firstSeenAt',
  );
  @override
  late final GeneratedColumn<DateTime> firstSeenAt = GeneratedColumn<DateTime>(
    'first_seen_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [url, firstSeenAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'seen_urls';
  @override
  VerificationContext validateIntegrity(
    Insertable<SeenUrl> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    } else if (isInserting) {
      context.missing(_urlMeta);
    }
    if (data.containsKey('first_seen_at')) {
      context.handle(
        _firstSeenAtMeta,
        firstSeenAt.isAcceptableOrUnknown(
          data['first_seen_at']!,
          _firstSeenAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_firstSeenAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {url};
  @override
  SeenUrl map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SeenUrl(
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      )!,
      firstSeenAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}first_seen_at'],
      )!,
    );
  }

  @override
  $SeenUrlsTable createAlias(String alias) {
    return $SeenUrlsTable(attachedDatabase, alias);
  }
}

class SeenUrl extends DataClass implements Insertable<SeenUrl> {
  final String url;
  final DateTime firstSeenAt;
  const SeenUrl({required this.url, required this.firstSeenAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['url'] = Variable<String>(url);
    map['first_seen_at'] = Variable<DateTime>(firstSeenAt);
    return map;
  }

  SeenUrlsCompanion toCompanion(bool nullToAbsent) {
    return SeenUrlsCompanion(url: Value(url), firstSeenAt: Value(firstSeenAt));
  }

  factory SeenUrl.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SeenUrl(
      url: serializer.fromJson<String>(json['url']),
      firstSeenAt: serializer.fromJson<DateTime>(json['firstSeenAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'url': serializer.toJson<String>(url),
      'firstSeenAt': serializer.toJson<DateTime>(firstSeenAt),
    };
  }

  SeenUrl copyWith({String? url, DateTime? firstSeenAt}) => SeenUrl(
    url: url ?? this.url,
    firstSeenAt: firstSeenAt ?? this.firstSeenAt,
  );
  SeenUrl copyWithCompanion(SeenUrlsCompanion data) {
    return SeenUrl(
      url: data.url.present ? data.url.value : this.url,
      firstSeenAt: data.firstSeenAt.present
          ? data.firstSeenAt.value
          : this.firstSeenAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SeenUrl(')
          ..write('url: $url, ')
          ..write('firstSeenAt: $firstSeenAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(url, firstSeenAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SeenUrl &&
          other.url == this.url &&
          other.firstSeenAt == this.firstSeenAt);
}

class SeenUrlsCompanion extends UpdateCompanion<SeenUrl> {
  final Value<String> url;
  final Value<DateTime> firstSeenAt;
  final Value<int> rowid;
  const SeenUrlsCompanion({
    this.url = const Value.absent(),
    this.firstSeenAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SeenUrlsCompanion.insert({
    required String url,
    required DateTime firstSeenAt,
    this.rowid = const Value.absent(),
  }) : url = Value(url),
       firstSeenAt = Value(firstSeenAt);
  static Insertable<SeenUrl> custom({
    Expression<String>? url,
    Expression<DateTime>? firstSeenAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (url != null) 'url': url,
      if (firstSeenAt != null) 'first_seen_at': firstSeenAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SeenUrlsCompanion copyWith({
    Value<String>? url,
    Value<DateTime>? firstSeenAt,
    Value<int>? rowid,
  }) {
    return SeenUrlsCompanion(
      url: url ?? this.url,
      firstSeenAt: firstSeenAt ?? this.firstSeenAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (firstSeenAt.present) {
      map['first_seen_at'] = Variable<DateTime>(firstSeenAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SeenUrlsCompanion(')
          ..write('url: $url, ')
          ..write('firstSeenAt: $firstSeenAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RunLogsTable extends RunLogs with TableInfo<$RunLogsTable, RunLog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RunLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fetchedCountMeta = const VerificationMeta(
    'fetchedCount',
  );
  @override
  late final GeneratedColumn<int> fetchedCount = GeneratedColumn<int>(
    'fetched_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _newCountMeta = const VerificationMeta(
    'newCount',
  );
  @override
  late final GeneratedColumn<int> newCount = GeneratedColumn<int>(
    'new_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _matchCountMeta = const VerificationMeta(
    'matchCount',
  );
  @override
  late final GeneratedColumn<int> matchCount = GeneratedColumn<int>(
    'match_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _errorMeta = const VerificationMeta('error');
  @override
  late final GeneratedColumn<String> error = GeneratedColumn<String>(
    'error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    startedAt,
    durationMs,
    fetchedCount,
    newCount,
    matchCount,
    source,
    error,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'run_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<RunLog> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    } else if (isInserting) {
      context.missing(_durationMsMeta);
    }
    if (data.containsKey('fetched_count')) {
      context.handle(
        _fetchedCountMeta,
        fetchedCount.isAcceptableOrUnknown(
          data['fetched_count']!,
          _fetchedCountMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_fetchedCountMeta);
    }
    if (data.containsKey('new_count')) {
      context.handle(
        _newCountMeta,
        newCount.isAcceptableOrUnknown(data['new_count']!, _newCountMeta),
      );
    } else if (isInserting) {
      context.missing(_newCountMeta);
    }
    if (data.containsKey('match_count')) {
      context.handle(
        _matchCountMeta,
        matchCount.isAcceptableOrUnknown(data['match_count']!, _matchCountMeta),
      );
    } else if (isInserting) {
      context.missing(_matchCountMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('error')) {
      context.handle(
        _errorMeta,
        error.isAcceptableOrUnknown(data['error']!, _errorMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RunLog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RunLog(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      fetchedCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fetched_count'],
      )!,
      newCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}new_count'],
      )!,
      matchCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}match_count'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      error: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error'],
      ),
    );
  }

  @override
  $RunLogsTable createAlias(String alias) {
    return $RunLogsTable(attachedDatabase, alias);
  }
}

class RunLog extends DataClass implements Insertable<RunLog> {
  final int id;
  final DateTime startedAt;
  final int durationMs;
  final int fetchedCount;
  final int newCount;
  final int matchCount;
  final String source;
  final String? error;
  const RunLog({
    required this.id,
    required this.startedAt,
    required this.durationMs,
    required this.fetchedCount,
    required this.newCount,
    required this.matchCount,
    required this.source,
    this.error,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['started_at'] = Variable<DateTime>(startedAt);
    map['duration_ms'] = Variable<int>(durationMs);
    map['fetched_count'] = Variable<int>(fetchedCount);
    map['new_count'] = Variable<int>(newCount);
    map['match_count'] = Variable<int>(matchCount);
    map['source'] = Variable<String>(source);
    if (!nullToAbsent || error != null) {
      map['error'] = Variable<String>(error);
    }
    return map;
  }

  RunLogsCompanion toCompanion(bool nullToAbsent) {
    return RunLogsCompanion(
      id: Value(id),
      startedAt: Value(startedAt),
      durationMs: Value(durationMs),
      fetchedCount: Value(fetchedCount),
      newCount: Value(newCount),
      matchCount: Value(matchCount),
      source: Value(source),
      error: error == null && nullToAbsent
          ? const Value.absent()
          : Value(error),
    );
  }

  factory RunLog.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RunLog(
      id: serializer.fromJson<int>(json['id']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      fetchedCount: serializer.fromJson<int>(json['fetchedCount']),
      newCount: serializer.fromJson<int>(json['newCount']),
      matchCount: serializer.fromJson<int>(json['matchCount']),
      source: serializer.fromJson<String>(json['source']),
      error: serializer.fromJson<String?>(json['error']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'durationMs': serializer.toJson<int>(durationMs),
      'fetchedCount': serializer.toJson<int>(fetchedCount),
      'newCount': serializer.toJson<int>(newCount),
      'matchCount': serializer.toJson<int>(matchCount),
      'source': serializer.toJson<String>(source),
      'error': serializer.toJson<String?>(error),
    };
  }

  RunLog copyWith({
    int? id,
    DateTime? startedAt,
    int? durationMs,
    int? fetchedCount,
    int? newCount,
    int? matchCount,
    String? source,
    Value<String?> error = const Value.absent(),
  }) => RunLog(
    id: id ?? this.id,
    startedAt: startedAt ?? this.startedAt,
    durationMs: durationMs ?? this.durationMs,
    fetchedCount: fetchedCount ?? this.fetchedCount,
    newCount: newCount ?? this.newCount,
    matchCount: matchCount ?? this.matchCount,
    source: source ?? this.source,
    error: error.present ? error.value : this.error,
  );
  RunLog copyWithCompanion(RunLogsCompanion data) {
    return RunLog(
      id: data.id.present ? data.id.value : this.id,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      fetchedCount: data.fetchedCount.present
          ? data.fetchedCount.value
          : this.fetchedCount,
      newCount: data.newCount.present ? data.newCount.value : this.newCount,
      matchCount: data.matchCount.present
          ? data.matchCount.value
          : this.matchCount,
      source: data.source.present ? data.source.value : this.source,
      error: data.error.present ? data.error.value : this.error,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RunLog(')
          ..write('id: $id, ')
          ..write('startedAt: $startedAt, ')
          ..write('durationMs: $durationMs, ')
          ..write('fetchedCount: $fetchedCount, ')
          ..write('newCount: $newCount, ')
          ..write('matchCount: $matchCount, ')
          ..write('source: $source, ')
          ..write('error: $error')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    startedAt,
    durationMs,
    fetchedCount,
    newCount,
    matchCount,
    source,
    error,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RunLog &&
          other.id == this.id &&
          other.startedAt == this.startedAt &&
          other.durationMs == this.durationMs &&
          other.fetchedCount == this.fetchedCount &&
          other.newCount == this.newCount &&
          other.matchCount == this.matchCount &&
          other.source == this.source &&
          other.error == this.error);
}

class RunLogsCompanion extends UpdateCompanion<RunLog> {
  final Value<int> id;
  final Value<DateTime> startedAt;
  final Value<int> durationMs;
  final Value<int> fetchedCount;
  final Value<int> newCount;
  final Value<int> matchCount;
  final Value<String> source;
  final Value<String?> error;
  const RunLogsCompanion({
    this.id = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.fetchedCount = const Value.absent(),
    this.newCount = const Value.absent(),
    this.matchCount = const Value.absent(),
    this.source = const Value.absent(),
    this.error = const Value.absent(),
  });
  RunLogsCompanion.insert({
    this.id = const Value.absent(),
    required DateTime startedAt,
    required int durationMs,
    required int fetchedCount,
    required int newCount,
    required int matchCount,
    required String source,
    this.error = const Value.absent(),
  }) : startedAt = Value(startedAt),
       durationMs = Value(durationMs),
       fetchedCount = Value(fetchedCount),
       newCount = Value(newCount),
       matchCount = Value(matchCount),
       source = Value(source);
  static Insertable<RunLog> custom({
    Expression<int>? id,
    Expression<DateTime>? startedAt,
    Expression<int>? durationMs,
    Expression<int>? fetchedCount,
    Expression<int>? newCount,
    Expression<int>? matchCount,
    Expression<String>? source,
    Expression<String>? error,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (startedAt != null) 'started_at': startedAt,
      if (durationMs != null) 'duration_ms': durationMs,
      if (fetchedCount != null) 'fetched_count': fetchedCount,
      if (newCount != null) 'new_count': newCount,
      if (matchCount != null) 'match_count': matchCount,
      if (source != null) 'source': source,
      if (error != null) 'error': error,
    });
  }

  RunLogsCompanion copyWith({
    Value<int>? id,
    Value<DateTime>? startedAt,
    Value<int>? durationMs,
    Value<int>? fetchedCount,
    Value<int>? newCount,
    Value<int>? matchCount,
    Value<String>? source,
    Value<String?>? error,
  }) {
    return RunLogsCompanion(
      id: id ?? this.id,
      startedAt: startedAt ?? this.startedAt,
      durationMs: durationMs ?? this.durationMs,
      fetchedCount: fetchedCount ?? this.fetchedCount,
      newCount: newCount ?? this.newCount,
      matchCount: matchCount ?? this.matchCount,
      source: source ?? this.source,
      error: error ?? this.error,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (fetchedCount.present) {
      map['fetched_count'] = Variable<int>(fetchedCount.value);
    }
    if (newCount.present) {
      map['new_count'] = Variable<int>(newCount.value);
    }
    if (matchCount.present) {
      map['match_count'] = Variable<int>(matchCount.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (error.present) {
      map['error'] = Variable<String>(error.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RunLogsCompanion(')
          ..write('id: $id, ')
          ..write('startedAt: $startedAt, ')
          ..write('durationMs: $durationMs, ')
          ..write('fetchedCount: $fetchedCount, ')
          ..write('newCount: $newCount, ')
          ..write('matchCount: $matchCount, ')
          ..write('source: $source, ')
          ..write('error: $error')
          ..write(')'))
        .toString();
  }
}

class $RuntimeValuesTable extends RuntimeValues
    with TableInfo<$RuntimeValuesTable, RuntimeValue> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RuntimeValuesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'runtime_values';
  @override
  VerificationContext validateIntegrity(
    Insertable<RuntimeValue> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  RuntimeValue map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RuntimeValue(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $RuntimeValuesTable createAlias(String alias) {
    return $RuntimeValuesTable(attachedDatabase, alias);
  }
}

class RuntimeValue extends DataClass implements Insertable<RuntimeValue> {
  final String key;
  final String value;
  const RuntimeValue({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  RuntimeValuesCompanion toCompanion(bool nullToAbsent) {
    return RuntimeValuesCompanion(key: Value(key), value: Value(value));
  }

  factory RuntimeValue.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RuntimeValue(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  RuntimeValue copyWith({String? key, String? value}) =>
      RuntimeValue(key: key ?? this.key, value: value ?? this.value);
  RuntimeValue copyWithCompanion(RuntimeValuesCompanion data) {
    return RuntimeValue(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RuntimeValue(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RuntimeValue &&
          other.key == this.key &&
          other.value == this.value);
}

class RuntimeValuesCompanion extends UpdateCompanion<RuntimeValue> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const RuntimeValuesCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RuntimeValuesCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<RuntimeValue> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RuntimeValuesCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return RuntimeValuesCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RuntimeValuesCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $JobAlertsTable extends JobAlerts
    with TableInfo<$JobAlertsTable, StoredAlert> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $JobAlertsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _jobIdMeta = const VerificationMeta('jobId');
  @override
  late final GeneratedColumn<int> jobId = GeneratedColumn<int>(
    'job_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES jobs (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isReadMeta = const VerificationMeta('isRead');
  @override
  late final GeneratedColumn<bool> isRead = GeneratedColumn<bool>(
    'is_read',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_read" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [jobId, createdAt, isRead];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'job_alerts';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredAlert> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('job_id')) {
      context.handle(
        _jobIdMeta,
        jobId.isAcceptableOrUnknown(data['job_id']!, _jobIdMeta),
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
    if (data.containsKey('is_read')) {
      context.handle(
        _isReadMeta,
        isRead.isAcceptableOrUnknown(data['is_read']!, _isReadMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {jobId};
  @override
  StoredAlert map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredAlert(
      jobId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}job_id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      isRead: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_read'],
      )!,
    );
  }

  @override
  $JobAlertsTable createAlias(String alias) {
    return $JobAlertsTable(attachedDatabase, alias);
  }
}

class StoredAlert extends DataClass implements Insertable<StoredAlert> {
  final int jobId;
  final DateTime createdAt;
  final bool isRead;
  const StoredAlert({
    required this.jobId,
    required this.createdAt,
    required this.isRead,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['job_id'] = Variable<int>(jobId);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['is_read'] = Variable<bool>(isRead);
    return map;
  }

  JobAlertsCompanion toCompanion(bool nullToAbsent) {
    return JobAlertsCompanion(
      jobId: Value(jobId),
      createdAt: Value(createdAt),
      isRead: Value(isRead),
    );
  }

  factory StoredAlert.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredAlert(
      jobId: serializer.fromJson<int>(json['jobId']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      isRead: serializer.fromJson<bool>(json['isRead']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'jobId': serializer.toJson<int>(jobId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'isRead': serializer.toJson<bool>(isRead),
    };
  }

  StoredAlert copyWith({int? jobId, DateTime? createdAt, bool? isRead}) =>
      StoredAlert(
        jobId: jobId ?? this.jobId,
        createdAt: createdAt ?? this.createdAt,
        isRead: isRead ?? this.isRead,
      );
  StoredAlert copyWithCompanion(JobAlertsCompanion data) {
    return StoredAlert(
      jobId: data.jobId.present ? data.jobId.value : this.jobId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      isRead: data.isRead.present ? data.isRead.value : this.isRead,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredAlert(')
          ..write('jobId: $jobId, ')
          ..write('createdAt: $createdAt, ')
          ..write('isRead: $isRead')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(jobId, createdAt, isRead);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredAlert &&
          other.jobId == this.jobId &&
          other.createdAt == this.createdAt &&
          other.isRead == this.isRead);
}

class JobAlertsCompanion extends UpdateCompanion<StoredAlert> {
  final Value<int> jobId;
  final Value<DateTime> createdAt;
  final Value<bool> isRead;
  const JobAlertsCompanion({
    this.jobId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.isRead = const Value.absent(),
  });
  JobAlertsCompanion.insert({
    this.jobId = const Value.absent(),
    required DateTime createdAt,
    this.isRead = const Value.absent(),
  }) : createdAt = Value(createdAt);
  static Insertable<StoredAlert> custom({
    Expression<int>? jobId,
    Expression<DateTime>? createdAt,
    Expression<bool>? isRead,
  }) {
    return RawValuesInsertable({
      if (jobId != null) 'job_id': jobId,
      if (createdAt != null) 'created_at': createdAt,
      if (isRead != null) 'is_read': isRead,
    });
  }

  JobAlertsCompanion copyWith({
    Value<int>? jobId,
    Value<DateTime>? createdAt,
    Value<bool>? isRead,
  }) {
    return JobAlertsCompanion(
      jobId: jobId ?? this.jobId,
      createdAt: createdAt ?? this.createdAt,
      isRead: isRead ?? this.isRead,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (jobId.present) {
      map['job_id'] = Variable<int>(jobId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (isRead.present) {
      map['is_read'] = Variable<bool>(isRead.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('JobAlertsCompanion(')
          ..write('jobId: $jobId, ')
          ..write('createdAt: $createdAt, ')
          ..write('isRead: $isRead')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $JobsTable jobs = $JobsTable(this);
  late final $SeenUrlsTable seenUrls = $SeenUrlsTable(this);
  late final $RunLogsTable runLogs = $RunLogsTable(this);
  late final $RuntimeValuesTable runtimeValues = $RuntimeValuesTable(this);
  late final $JobAlertsTable jobAlerts = $JobAlertsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    jobs,
    seenUrls,
    runLogs,
    runtimeValues,
    jobAlerts,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'jobs',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('job_alerts', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$JobsTableCreateCompanionBuilder = JobsCompanion Function({
  Value<int> id,
  required String url,
  required String title,
  required String excerpt,
  required String categories,
  Value<int?> sourceId,
  Value<DateTime?> postedAt,
  Value<DateTime?> deadline,
  required DateTime firstSeenAt,
  required String matchedTerms,
  required int score,
  required bool isMatch,
  Value<bool> isRead,
  Value<bool> isSaved,
  Value<bool> isDismissed,
  Value<bool> notified,
  Value<String?> bodyCache,
  Value<String?> applyLinks,
});
typedef $$JobsTableUpdateCompanionBuilder = JobsCompanion Function({
  Value<int> id,
  Value<String> url,
  Value<String> title,
  Value<String> excerpt,
  Value<String> categories,
  Value<int?> sourceId,
  Value<DateTime?> postedAt,
  Value<DateTime?> deadline,
  Value<DateTime> firstSeenAt,
  Value<String> matchedTerms,
  Value<int> score,
  Value<bool> isMatch,
  Value<bool> isRead,
  Value<bool> isSaved,
  Value<bool> isDismissed,
  Value<bool> notified,
  Value<String?> bodyCache,
  Value<String?> applyLinks,
});

final class $$JobsTableReferences
    extends BaseReferences<_$AppDatabase, $JobsTable, StoredJob> {
  $$JobsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$JobAlertsTable, List<StoredAlert>>
  _jobAlertsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.jobAlerts,
    aliasName: 'jobs__id__job_alerts__job_id',
  );

  $$JobAlertsTableProcessedTableManager get jobAlertsRefs {
    final manager = $$JobAlertsTableTableManager(
      $_db,
      $_db.jobAlerts,
    ).filter((f) => f.jobId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_jobAlertsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$JobsTableFilterComposer extends Composer<_$AppDatabase, $JobsTable> {
  $$JobsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get excerpt => $composableBuilder(
    column: $table.excerpt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categories => $composableBuilder(
    column: $table.categories,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get postedAt => $composableBuilder(
    column: $table.postedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deadline => $composableBuilder(
    column: $table.deadline,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get firstSeenAt => $composableBuilder(
    column: $table.firstSeenAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get matchedTerms => $composableBuilder(
    column: $table.matchedTerms,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get score => $composableBuilder(
    column: $table.score,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isMatch => $composableBuilder(
    column: $table.isMatch,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isRead => $composableBuilder(
    column: $table.isRead,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isSaved => $composableBuilder(
    column: $table.isSaved,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDismissed => $composableBuilder(
    column: $table.isDismissed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get notified => $composableBuilder(
    column: $table.notified,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bodyCache => $composableBuilder(
    column: $table.bodyCache,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get applyLinks => $composableBuilder(
    column: $table.applyLinks,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> jobAlertsRefs(
    Expression<bool> Function($$JobAlertsTableFilterComposer f) f,
  ) {
    final $$JobAlertsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.jobAlerts,
      getReferencedColumn: (t) => t.jobId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$JobAlertsTableFilterComposer(
            $db: $db,
            $table: $db.jobAlerts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$JobsTableOrderingComposer extends Composer<_$AppDatabase, $JobsTable> {
  $$JobsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get excerpt => $composableBuilder(
    column: $table.excerpt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categories => $composableBuilder(
    column: $table.categories,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get postedAt => $composableBuilder(
    column: $table.postedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deadline => $composableBuilder(
    column: $table.deadline,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get firstSeenAt => $composableBuilder(
    column: $table.firstSeenAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get matchedTerms => $composableBuilder(
    column: $table.matchedTerms,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get score => $composableBuilder(
    column: $table.score,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isMatch => $composableBuilder(
    column: $table.isMatch,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isRead => $composableBuilder(
    column: $table.isRead,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isSaved => $composableBuilder(
    column: $table.isSaved,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDismissed => $composableBuilder(
    column: $table.isDismissed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get notified => $composableBuilder(
    column: $table.notified,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bodyCache => $composableBuilder(
    column: $table.bodyCache,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get applyLinks => $composableBuilder(
    column: $table.applyLinks,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$JobsTableAnnotationComposer
    extends Composer<_$AppDatabase, $JobsTable> {
  $$JobsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get excerpt =>
      $composableBuilder(column: $table.excerpt, builder: (column) => column);

  GeneratedColumn<String> get categories => $composableBuilder(
    column: $table.categories,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<DateTime> get postedAt =>
      $composableBuilder(column: $table.postedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deadline =>
      $composableBuilder(column: $table.deadline, builder: (column) => column);

  GeneratedColumn<DateTime> get firstSeenAt => $composableBuilder(
    column: $table.firstSeenAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get matchedTerms => $composableBuilder(
    column: $table.matchedTerms,
    builder: (column) => column,
  );

  GeneratedColumn<int> get score =>
      $composableBuilder(column: $table.score, builder: (column) => column);

  GeneratedColumn<bool> get isMatch =>
      $composableBuilder(column: $table.isMatch, builder: (column) => column);

  GeneratedColumn<bool> get isRead =>
      $composableBuilder(column: $table.isRead, builder: (column) => column);

  GeneratedColumn<bool> get isSaved =>
      $composableBuilder(column: $table.isSaved, builder: (column) => column);

  GeneratedColumn<bool> get isDismissed => $composableBuilder(
    column: $table.isDismissed,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get notified =>
      $composableBuilder(column: $table.notified, builder: (column) => column);

  GeneratedColumn<String> get bodyCache =>
      $composableBuilder(column: $table.bodyCache, builder: (column) => column);

  GeneratedColumn<String> get applyLinks => $composableBuilder(
    column: $table.applyLinks,
    builder: (column) => column,
  );

  Expression<T> jobAlertsRefs<T extends Object>(
    Expression<T> Function($$JobAlertsTableAnnotationComposer a) f,
  ) {
    final $$JobAlertsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.jobAlerts,
      getReferencedColumn: (t) => t.jobId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$JobAlertsTableAnnotationComposer(
            $db: $db,
            $table: $db.jobAlerts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$JobsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $JobsTable,
          StoredJob,
          $$JobsTableFilterComposer,
          $$JobsTableOrderingComposer,
          $$JobsTableAnnotationComposer,
          $$JobsTableCreateCompanionBuilder,
          $$JobsTableUpdateCompanionBuilder,
          (StoredJob, $$JobsTableReferences),
          StoredJob,
          PrefetchHooks Function({bool jobAlertsRefs})
        > {
  $$JobsTableTableManager(_$AppDatabase db, $JobsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$JobsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$JobsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$JobsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> url = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> excerpt = const Value.absent(),
                Value<String> categories = const Value.absent(),
                Value<int?> sourceId = const Value.absent(),
                Value<DateTime?> postedAt = const Value.absent(),
                Value<DateTime?> deadline = const Value.absent(),
                Value<DateTime> firstSeenAt = const Value.absent(),
                Value<String> matchedTerms = const Value.absent(),
                Value<int> score = const Value.absent(),
                Value<bool> isMatch = const Value.absent(),
                Value<bool> isRead = const Value.absent(),
                Value<bool> isSaved = const Value.absent(),
                Value<bool> isDismissed = const Value.absent(),
                Value<bool> notified = const Value.absent(),
                Value<String?> bodyCache = const Value.absent(),
                Value<String?> applyLinks = const Value.absent(),
              }) => JobsCompanion(
                id: id,
                url: url,
                title: title,
                excerpt: excerpt,
                categories: categories,
                sourceId: sourceId,
                postedAt: postedAt,
                deadline: deadline,
                firstSeenAt: firstSeenAt,
                matchedTerms: matchedTerms,
                score: score,
                isMatch: isMatch,
                isRead: isRead,
                isSaved: isSaved,
                isDismissed: isDismissed,
                notified: notified,
                bodyCache: bodyCache,
                applyLinks: applyLinks,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String url,
                required String title,
                required String excerpt,
                required String categories,
                Value<int?> sourceId = const Value.absent(),
                Value<DateTime?> postedAt = const Value.absent(),
                Value<DateTime?> deadline = const Value.absent(),
                required DateTime firstSeenAt,
                required String matchedTerms,
                required int score,
                required bool isMatch,
                Value<bool> isRead = const Value.absent(),
                Value<bool> isSaved = const Value.absent(),
                Value<bool> isDismissed = const Value.absent(),
                Value<bool> notified = const Value.absent(),
                Value<String?> bodyCache = const Value.absent(),
                Value<String?> applyLinks = const Value.absent(),
              }) => JobsCompanion.insert(
                id: id,
                url: url,
                title: title,
                excerpt: excerpt,
                categories: categories,
                sourceId: sourceId,
                postedAt: postedAt,
                deadline: deadline,
                firstSeenAt: firstSeenAt,
                matchedTerms: matchedTerms,
                score: score,
                isMatch: isMatch,
                isRead: isRead,
                isSaved: isSaved,
                isDismissed: isDismissed,
                notified: notified,
                bodyCache: bodyCache,
                applyLinks: applyLinks,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$JobsTable, StoredJob>(table),
                  $$JobsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({jobAlertsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (jobAlertsRefs) db.jobAlerts],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (jobAlertsRefs)
                    await $_getPrefetchedDataByColumns<
                      StoredJob,
                      $JobsTable,
                      StoredAlert,
                      $JobAlertsTable
                    >(
                      currentTable: table,
                      referencedTable: $$JobsTableReferences
                          ._jobAlertsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$JobsTableReferences(db, table, p0).jobAlertsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'job_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$JobsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $JobsTable,
      StoredJob,
      $$JobsTableFilterComposer,
      $$JobsTableOrderingComposer,
      $$JobsTableAnnotationComposer,
      $$JobsTableCreateCompanionBuilder,
      $$JobsTableUpdateCompanionBuilder,
      (StoredJob, $$JobsTableReferences),
      StoredJob,
      PrefetchHooks Function({bool jobAlertsRefs})
    >;
typedef $$SeenUrlsTableCreateCompanionBuilder = SeenUrlsCompanion Function({
  required String url,
  required DateTime firstSeenAt,
  Value<int> rowid,
});
typedef $$SeenUrlsTableUpdateCompanionBuilder = SeenUrlsCompanion Function({
  Value<String> url,
  Value<DateTime> firstSeenAt,
  Value<int> rowid,
});

class $$SeenUrlsTableFilterComposer
    extends Composer<_$AppDatabase, $SeenUrlsTable> {
  $$SeenUrlsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get firstSeenAt => $composableBuilder(
    column: $table.firstSeenAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SeenUrlsTableOrderingComposer
    extends Composer<_$AppDatabase, $SeenUrlsTable> {
  $$SeenUrlsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get firstSeenAt => $composableBuilder(
    column: $table.firstSeenAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SeenUrlsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SeenUrlsTable> {
  $$SeenUrlsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<DateTime> get firstSeenAt => $composableBuilder(
    column: $table.firstSeenAt,
    builder: (column) => column,
  );
}

class $$SeenUrlsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SeenUrlsTable,
          SeenUrl,
          $$SeenUrlsTableFilterComposer,
          $$SeenUrlsTableOrderingComposer,
          $$SeenUrlsTableAnnotationComposer,
          $$SeenUrlsTableCreateCompanionBuilder,
          $$SeenUrlsTableUpdateCompanionBuilder,
          (SeenUrl, BaseReferences<_$AppDatabase, $SeenUrlsTable, SeenUrl>),
          SeenUrl,
          PrefetchHooks Function()
        > {
  $$SeenUrlsTableTableManager(_$AppDatabase db, $SeenUrlsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SeenUrlsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SeenUrlsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SeenUrlsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> url = const Value.absent(),
                Value<DateTime> firstSeenAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SeenUrlsCompanion(
                url: url,
                firstSeenAt: firstSeenAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String url,
                required DateTime firstSeenAt,
                Value<int> rowid = const Value.absent(),
              }) => SeenUrlsCompanion.insert(
                url: url,
                firstSeenAt: firstSeenAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SeenUrlsTable, SeenUrl>(table),
                  BaseReferences<_$AppDatabase, $SeenUrlsTable, SeenUrl>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SeenUrlsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SeenUrlsTable,
      SeenUrl,
      $$SeenUrlsTableFilterComposer,
      $$SeenUrlsTableOrderingComposer,
      $$SeenUrlsTableAnnotationComposer,
      $$SeenUrlsTableCreateCompanionBuilder,
      $$SeenUrlsTableUpdateCompanionBuilder,
      (SeenUrl, BaseReferences<_$AppDatabase, $SeenUrlsTable, SeenUrl>),
      SeenUrl,
      PrefetchHooks Function()
    >;
typedef $$RunLogsTableCreateCompanionBuilder = RunLogsCompanion Function({
  Value<int> id,
  required DateTime startedAt,
  required int durationMs,
  required int fetchedCount,
  required int newCount,
  required int matchCount,
  required String source,
  Value<String?> error,
});
typedef $$RunLogsTableUpdateCompanionBuilder = RunLogsCompanion Function({
  Value<int> id,
  Value<DateTime> startedAt,
  Value<int> durationMs,
  Value<int> fetchedCount,
  Value<int> newCount,
  Value<int> matchCount,
  Value<String> source,
  Value<String?> error,
});

class $$RunLogsTableFilterComposer
    extends Composer<_$AppDatabase, $RunLogsTable> {
  $$RunLogsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fetchedCount => $composableBuilder(
    column: $table.fetchedCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get newCount => $composableBuilder(
    column: $table.newCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get matchCount => $composableBuilder(
    column: $table.matchCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get error => $composableBuilder(
    column: $table.error,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RunLogsTableOrderingComposer
    extends Composer<_$AppDatabase, $RunLogsTable> {
  $$RunLogsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fetchedCount => $composableBuilder(
    column: $table.fetchedCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get newCount => $composableBuilder(
    column: $table.newCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get matchCount => $composableBuilder(
    column: $table.matchCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get error => $composableBuilder(
    column: $table.error,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RunLogsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RunLogsTable> {
  $$RunLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get fetchedCount => $composableBuilder(
    column: $table.fetchedCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get newCount =>
      $composableBuilder(column: $table.newCount, builder: (column) => column);

  GeneratedColumn<int> get matchCount => $composableBuilder(
    column: $table.matchCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get error =>
      $composableBuilder(column: $table.error, builder: (column) => column);
}

class $$RunLogsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RunLogsTable,
          RunLog,
          $$RunLogsTableFilterComposer,
          $$RunLogsTableOrderingComposer,
          $$RunLogsTableAnnotationComposer,
          $$RunLogsTableCreateCompanionBuilder,
          $$RunLogsTableUpdateCompanionBuilder,
          (RunLog, BaseReferences<_$AppDatabase, $RunLogsTable, RunLog>),
          RunLog,
          PrefetchHooks Function()
        > {
  $$RunLogsTableTableManager(_$AppDatabase db, $RunLogsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RunLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RunLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RunLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int> fetchedCount = const Value.absent(),
                Value<int> newCount = const Value.absent(),
                Value<int> matchCount = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String?> error = const Value.absent(),
              }) => RunLogsCompanion(
                id: id,
                startedAt: startedAt,
                durationMs: durationMs,
                fetchedCount: fetchedCount,
                newCount: newCount,
                matchCount: matchCount,
                source: source,
                error: error,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required DateTime startedAt,
                required int durationMs,
                required int fetchedCount,
                required int newCount,
                required int matchCount,
                required String source,
                Value<String?> error = const Value.absent(),
              }) => RunLogsCompanion.insert(
                id: id,
                startedAt: startedAt,
                durationMs: durationMs,
                fetchedCount: fetchedCount,
                newCount: newCount,
                matchCount: matchCount,
                source: source,
                error: error,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RunLogsTable, RunLog>(table),
                  BaseReferences<_$AppDatabase, $RunLogsTable, RunLog>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RunLogsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RunLogsTable,
      RunLog,
      $$RunLogsTableFilterComposer,
      $$RunLogsTableOrderingComposer,
      $$RunLogsTableAnnotationComposer,
      $$RunLogsTableCreateCompanionBuilder,
      $$RunLogsTableUpdateCompanionBuilder,
      (RunLog, BaseReferences<_$AppDatabase, $RunLogsTable, RunLog>),
      RunLog,
      PrefetchHooks Function()
    >;
typedef $$RuntimeValuesTableCreateCompanionBuilder =
    RuntimeValuesCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$RuntimeValuesTableUpdateCompanionBuilder =
    RuntimeValuesCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$RuntimeValuesTableFilterComposer
    extends Composer<_$AppDatabase, $RuntimeValuesTable> {
  $$RuntimeValuesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RuntimeValuesTableOrderingComposer
    extends Composer<_$AppDatabase, $RuntimeValuesTable> {
  $$RuntimeValuesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RuntimeValuesTableAnnotationComposer
    extends Composer<_$AppDatabase, $RuntimeValuesTable> {
  $$RuntimeValuesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$RuntimeValuesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RuntimeValuesTable,
          RuntimeValue,
          $$RuntimeValuesTableFilterComposer,
          $$RuntimeValuesTableOrderingComposer,
          $$RuntimeValuesTableAnnotationComposer,
          $$RuntimeValuesTableCreateCompanionBuilder,
          $$RuntimeValuesTableUpdateCompanionBuilder,
          (
            RuntimeValue,
            BaseReferences<_$AppDatabase, $RuntimeValuesTable, RuntimeValue>,
          ),
          RuntimeValue,
          PrefetchHooks Function()
        > {
  $$RuntimeValuesTableTableManager(_$AppDatabase db, $RuntimeValuesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RuntimeValuesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RuntimeValuesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RuntimeValuesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => RuntimeValuesCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => RuntimeValuesCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RuntimeValuesTable, RuntimeValue>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $RuntimeValuesTable,
                    RuntimeValue
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RuntimeValuesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RuntimeValuesTable,
      RuntimeValue,
      $$RuntimeValuesTableFilterComposer,
      $$RuntimeValuesTableOrderingComposer,
      $$RuntimeValuesTableAnnotationComposer,
      $$RuntimeValuesTableCreateCompanionBuilder,
      $$RuntimeValuesTableUpdateCompanionBuilder,
      (
        RuntimeValue,
        BaseReferences<_$AppDatabase, $RuntimeValuesTable, RuntimeValue>,
      ),
      RuntimeValue,
      PrefetchHooks Function()
    >;
typedef $$JobAlertsTableCreateCompanionBuilder = JobAlertsCompanion Function({
  Value<int> jobId,
  required DateTime createdAt,
  Value<bool> isRead,
});
typedef $$JobAlertsTableUpdateCompanionBuilder = JobAlertsCompanion Function({
  Value<int> jobId,
  Value<DateTime> createdAt,
  Value<bool> isRead,
});

final class $$JobAlertsTableReferences
    extends BaseReferences<_$AppDatabase, $JobAlertsTable, StoredAlert> {
  $$JobAlertsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $JobsTable _jobIdTable(_$AppDatabase db) =>
      db.jobs.createAlias('job_alerts__job_id__jobs__id');

  $$JobsTableProcessedTableManager get jobId {
    final $_column = $_itemColumn<int>('job_id')!;

    final manager = $$JobsTableTableManager(
      $_db,
      $_db.jobs,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_jobIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$JobAlertsTableFilterComposer
    extends Composer<_$AppDatabase, $JobAlertsTable> {
  $$JobAlertsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isRead => $composableBuilder(
    column: $table.isRead,
    builder: (column) => ColumnFilters(column),
  );

  $$JobsTableFilterComposer get jobId {
    final $$JobsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.jobId,
      referencedTable: $db.jobs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$JobsTableFilterComposer(
            $db: $db,
            $table: $db.jobs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$JobAlertsTableOrderingComposer
    extends Composer<_$AppDatabase, $JobAlertsTable> {
  $$JobAlertsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isRead => $composableBuilder(
    column: $table.isRead,
    builder: (column) => ColumnOrderings(column),
  );

  $$JobsTableOrderingComposer get jobId {
    final $$JobsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.jobId,
      referencedTable: $db.jobs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$JobsTableOrderingComposer(
            $db: $db,
            $table: $db.jobs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$JobAlertsTableAnnotationComposer
    extends Composer<_$AppDatabase, $JobAlertsTable> {
  $$JobAlertsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<bool> get isRead =>
      $composableBuilder(column: $table.isRead, builder: (column) => column);

  $$JobsTableAnnotationComposer get jobId {
    final $$JobsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.jobId,
      referencedTable: $db.jobs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$JobsTableAnnotationComposer(
            $db: $db,
            $table: $db.jobs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$JobAlertsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $JobAlertsTable,
          StoredAlert,
          $$JobAlertsTableFilterComposer,
          $$JobAlertsTableOrderingComposer,
          $$JobAlertsTableAnnotationComposer,
          $$JobAlertsTableCreateCompanionBuilder,
          $$JobAlertsTableUpdateCompanionBuilder,
          (StoredAlert, $$JobAlertsTableReferences),
          StoredAlert,
          PrefetchHooks Function({bool jobId})
        > {
  $$JobAlertsTableTableManager(_$AppDatabase db, $JobAlertsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$JobAlertsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$JobAlertsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$JobAlertsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> jobId = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<bool> isRead = const Value.absent(),
              }) => JobAlertsCompanion(
                jobId: jobId,
                createdAt: createdAt,
                isRead: isRead,
              ),
          createCompanionCallback:
              ({
                Value<int> jobId = const Value.absent(),
                required DateTime createdAt,
                Value<bool> isRead = const Value.absent(),
              }) => JobAlertsCompanion.insert(
                jobId: jobId,
                createdAt: createdAt,
                isRead: isRead,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$JobAlertsTable, StoredAlert>(table),
                  $$JobAlertsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({jobId = false}) {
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
                    if (jobId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.jobId,
                        referencedTable: $$JobAlertsTableReferences._jobIdTable(
                          db,
                        ),
                        referencedColumn: $$JobAlertsTableReferences
                            ._jobIdTable(db)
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

typedef $$JobAlertsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $JobAlertsTable,
      StoredAlert,
      $$JobAlertsTableFilterComposer,
      $$JobAlertsTableOrderingComposer,
      $$JobAlertsTableAnnotationComposer,
      $$JobAlertsTableCreateCompanionBuilder,
      $$JobAlertsTableUpdateCompanionBuilder,
      (StoredAlert, $$JobAlertsTableReferences),
      StoredAlert,
      PrefetchHooks Function({bool jobId})
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$JobsTableTableManager get jobs => $$JobsTableTableManager(_db, _db.jobs);
  $$SeenUrlsTableTableManager get seenUrls =>
      $$SeenUrlsTableTableManager(_db, _db.seenUrls);
  $$RunLogsTableTableManager get runLogs =>
      $$RunLogsTableTableManager(_db, _db.runLogs);
  $$RuntimeValuesTableTableManager get runtimeValues =>
      $$RuntimeValuesTableTableManager(_db, _db.runtimeValues);
  $$JobAlertsTableTableManager get jobAlerts =>
      $$JobAlertsTableTableManager(_db, _db.jobAlerts);
}
